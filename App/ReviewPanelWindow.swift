import AppKit
import FichaCore
import FichaData
import SwiftUI
import os

/// The review panel's log, which says when the panel gets the keyboard.
private let logger = Logger(subsystem: "com.lucastkacz.ficha", category: "review panel")

/// The review panel's window: a small floating panel without a title bar,
/// which its Liquid Glass draws, near the top of the screen and on the Space
/// Lucas is in. It fits its content up to two thirds of its screen's height,
/// and a card taller than that scrolls in it. As the card size widens it, it
/// keeps its center and its top edge. It's an AppKit panel because a
/// SwiftUI window without a title bar can't take the keyboard. It takes the
/// keyboard without activating Ficha, so once it closes, the keyboard goes
/// back to the app Lucas was in. When it shows up on its own, it can't have
/// the keyboard until the focus mode says so or Lucas clicks it, so it
/// doesn't catch what he's typing (#10's findings).
final class ReviewPanelWindow: NSPanel {
    /// How much of its screen's visible height, without the menu bar and the
    /// Dock, the panel takes at most: a long card scrolls in it instead of
    /// running off the screen (#215).
    private static let maximumShareOfScreen = 2.0 / 3.0

    /// The panel's cards, or why they couldn't be brought.
    private let model: Result<ReviewPanelModel, EngineError>
    /// What keeps the card size, which the panel shows at and its keys change.
    private let appModel: AppModel
    /// Plays the sound the panel says plays, until the panel closes.
    private let player = SoundPlayer()
    /// What the panel shows, which sizes the panel as it changes.
    private lazy var content = NSHostingView(
        rootView: SizedReviewPanel(
            panel: ReviewPanelView(
                model: model, player: player,
                closeWindow: { [weak self] in
                    self?.close()
                },
                readFichaDecks: { [appModel] in
                    await appModel.readFichaDecks()
                },
                addFichaDeck: { [weak self] deck in
                    self?.whenAddingFichaDeck(deck)
                }),
            appModel: appModel
        ) { [weak self] in
            self?.cardSizeKeyPressed()
        }
    )
    /// How wide the panel was the last time its width changed.
    private var shownWidth: CGFloat = 0
    /// Whether a panel that says why it couldn't bring its cards may have the
    /// keyboard: when Lucas opened it, or once he clicks it.
    private var failureMayHaveKeyboard = false
    /// What tells the panel how long Lucas has been idle, while it waits to
    /// take the keyboard on its own.
    private var mac: SystemMacSignals?
    /// Watches the panel while it's open.
    private var watching: Task<Void, Never>?
    /// What to do once the panel closed, however it closes.
    var whenClosed: () -> Void = {}
    /// What to do when "You've met them all"'s button asks to add one of
    /// Ficha's decks: open the Cards window on it, with How fast?.
    var whenAddingFichaDeck: (FichaDeck) -> Void = { _ in }

    /// A panel for the cards a review now or an appearance brought, which
    /// closes itself when Lucas closes it or it closes on its own, or for why
    /// they couldn't be brought, at the card size `appModel` keeps.
    init(model: Result<ReviewPanelModel, EngineError>, appModel: AppModel) {
        self.model = model
        self.appModel = appModel
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        delegate = self
        title = String(
            localized: "Review",
            comment: "The review panel's window title, which doesn't show: the panel has no title bar.")
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        // AppKit shows tooltips only in the active app's windows, and Ficha
        // is never activated: the panel's tooltips name its ⋯ menu and its
        // close button, and say what a review ahead does (#66).
        allowsToolTipsWhenApplicationIsInactive = true
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        // The panel is the glass's rounded rectangle, not the window's whole
        // frame: while the panel has the keyboard, the glass's backdrop
        // covers the whole frame, and the window's shadow follows it, unless
        // the content is clipped to the glass's shape. Dropping the shadow or
        // invalidating it didn't help (#64).
        content.wantsLayer = true
        content.layer?.cornerRadius = ReviewPanelView.cornerRadius
        content.layer?.cornerCurve = .continuous
        content.layer?.masksToBounds = true
        contentView = content
    }

    // A window without a title bar takes the keyboard only when it says so,
    // and this one says so only when it may have it: AppKit once gave it the
    // keyboard as it showed, while Lucas typed, before the focus mode allowed
    // it.
    override var canBecomeKey: Bool {
        switch model {
        case .success(let panel): panel.state.mayHaveKeyboard
        case .failure: failureMayHaveKeyboard
        }
    }

    // A click gives the panel the keyboard, before AppKit decides whether it
    // may have it.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow {
            giveKeyboard()
            logger.info("Lucas clicked the review panel, which gives it the keyboard")
        }
        super.sendEvent(event)
    }

    // The panel's shortcuts take what a key types, and the Mac's layout can
    // type something else with their keys. The rating keys rate by their place
    // on the keyboard (`RatingKey`): ١ in Arabic, & in French. The letter keys
    // act by what the layout types with ⌘ (`LetterKey`): к in Russian, ق in
    // Arabic. A press of one without modifiers reaches the shortcuts as its
    // digit or its letter, and then as it came, unless a text field has the
    // keyboard, where it types what the layout says. A press of a card size
    // key, with ⌘, does too (`CardSizeKey`), in a text field as well, where it
    // types nothing.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let asShortcut = shortcutPress(event) ?? event.asCardSizeShortcut,
            super.performKeyEquivalent(with: asShortcut)
        {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// `event` as the press of the digit or the letter its key stands for,
    /// when it's a press of a rating key or a letter key, without modifiers,
    /// that types something else, while no text field has the keyboard.
    private func shortcutPress(_ event: NSEvent) -> NSEvent? {
        let modifiers = event.modifierFlags.intersection([.shift, .control, .option, .command])
        guard event.type == .keyDown, modifiers.isEmpty, !(firstResponder is NSText),
            let key = shortcutKey(of: event).map(String.init), event.charactersIgnoringModifiers != key
        else {
            return nil
        }
        return event.asPress(of: key, modifierFlags: event.modifierFlags)
    }

    /// The digit or the letter the key of `event`, a key press, stands for in
    /// the panel's shortcuts, if any.
    private func shortcutKey(of event: NSEvent) -> Character? {
        if let digit = RatingKey.digit(forKeyCode: event.keyCode) {
            return digit
        }
        guard let typed = event.charactersIgnoringModifiers,
            let typedWithCommand = event.characters(byApplyingModifiers: .command)
        else {
            return nil
        }
        return LetterKey.letter(typed: typed, typedWithCommand: typedWithCommand)
    }

    /// Shows the panel and gives it the keyboard, since Lucas asked for it:
    /// a review now.
    func show() {
        failureMayHaveKeyboard = true
        place()
        makeKeyAndOrderFront(nil)
        dropInitialFocus()
        watch()
    }

    /// Shows the panel on its own, over whatever Lucas is doing, without the
    /// keyboard: an appearance, or why one couldn't come. It takes the
    /// keyboard once, as the focus mode says, by how long `mac` says Lucas has
    /// been idle. Ficha is never activated, so the app Lucas is in stays in
    /// front.
    func showOnItsOwn(mac: SystemMacSignals) {
        self.mac = mac
        place()
        orderFrontRegardless()
        dropInitialFocus()
        takeKeyboardIfItsTime()
        watch()
    }

    /// Brings the open panel to the front with the keyboard, since Lucas
    /// asked for it with review now.
    func bringForward() {
        giveKeyboard()
        orderFrontRegardless()
        makeKey()
    }

    /// Closes the panel: Lucas closes it, or it closes on its own.
    func close(_ closing: ReviewPanelState.Closing) {
        if case .success(let panel) = model {
            panel.state.close(closing)
        }
        close()
    }

    override func close() {
        watching?.cancel()
        watching = nil
        // However the panel closes, as Ficha quits or the Mac goes to sleep
        // too, before its view could stop the sound.
        player.stop()
        super.close()
        // Once.
        let closed = whenClosed
        whenClosed = {}
        closed()
    }

    /// Whether a click on the widget, on `first`, the card it showed, starts
    /// a review now in the panel's place, as its state decides. A panel that
    /// says why it couldn't bring its cards comes forward instead.
    func givesWay(toAReviewNowStartingWith first: CardWay?) -> Bool {
        guard case .success(let panel) = model else { return false }
        return panel.state.givesWay(toAReviewNowStartingWith: first)
    }

    /// Takes the focus from the button AppKit gave it as the panel showed, so
    /// no button holds it. With Keyboard navigation on, in System Settings,
    /// the first time a window shows, AppKit gives the focus to its first view
    /// that takes it, such as the ⋯ menu. A button with the focus looked
    /// pressed, and Space, on a card it doesn't flip, pressed it (#231). Every
    /// action in the panel has its key, so no button needs the focus until
    /// Lucas moves it there with Tab.
    private func dropInitialFocus() {
        makeFirstResponder(nil)
    }

    /// Lets the panel have the keyboard, since Lucas asked for it.
    private func giveKeyboard() {
        switch model {
        case .success(let panel): panel.state.clicked()
        case .failure: failureMayHaveKeyboard = true
        }
    }

    /// Notes in the panel's state that Lucas pressed a card size key.
    private func cardSizeKeyPressed() {
        if case .success(let panel) = model {
            panel.state.cardSizeKeyPressed()
        }
    }

    /// Places the panel at the top of the screen Lucas is pointing at,
    /// centered just below the menu bar, no taller than its share of that
    /// screen. As its content changes size, it keeps its top edge where it is.
    private func place() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        else {
            return
        }
        let visible = screen.visibleFrame
        content.rootView.panel.maximumHeight = (visible.height * Self.maximumShareOfScreen).rounded(.down)
        let size = content.fittingSize
        setContentSize(size)
        setFrameTopLeftPoint(NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - 40))
    }

    /// Every quarter of a second while the panel is open, as #10's prototype
    /// did: gives it the keyboard when it's time, and closes it once it's
    /// been untouched for long enough.
    private func watch() {
        guard case .success(let panel) = model else { return }
        watching = Task { [weak self] in
            while true {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    return
                }
                self?.takeKeyboardIfItsTime()
                panel.state.closeIfUntouched()
            }
        }
    }

    /// Gives the panel the keyboard when the focus mode says so.
    private func takeKeyboardIfItsTime() {
        guard let mac, case .success(let panel) = model, panel.state.takesKeyboard(on: mac) else { return }
        makeKey()
        logger.info("The review panel took the keyboard")
    }
}

extension ReviewPanelWindow: NSWindowDelegate {
    // AppKit keeps the panel's top left corner as its content changes size, and
    // only the card size changes its width: moving by half the change keeps the
    // panel's center where it is, so a panel at the top of its screen stays
    // centered there, and one Lucas dragged away stays where he left it.
    func windowDidResize(_ notification: Notification) {
        let change = frame.width - shownWidth
        shownWidth = frame.width
        if change != 0 {
            setFrameOrigin(NSPoint(x: frame.minX - change / 2, y: frame.minY))
        }
    }
}

/// The review panel's view at the review panel's card size, which `appModel`
/// keeps and an open panel follows at once, with the keys that change it, which also do
/// `pressed`. The view stays apart from these, so `make render` draws it alone.
private struct SizedReviewPanel: View {
    var panel: ReviewPanelView
    let appModel: AppModel
    let pressed: () -> Void

    var body: some View {
        panel
            .environment(\.cardSize, appModel.cardSizes.reviewPanel)
            .background {
                CardSizeKeys(model: appModel, window: .reviewPanel, pressed: pressed)
            }
    }
}
