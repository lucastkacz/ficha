import AppKit
import FichaCore
import FichaData
import SwiftUI

/// The Cards window: Lucas's decks and their cards in three panes, as Mail lays
/// out its own. There's one, which he can resize down to what fits the three
/// panes, and which opens where he left it. It draws at the app's size (ADR
/// 0056), and its first and least sizes grow with it, within its screen
/// (`SizedWindow`). While it's open, the app shows in the Dock and in ⌘Tab,
/// so he can switch back to it as to any app; once it closes, the app lives
/// in the menu bar only again.
final class CardsWindow: NSWindow {
    private let model: AppModel
    /// Opens the Statistics window on a deck, by its whole name, as the
    /// deck's Statistics… does.
    private let openStatistics: @MainActor @Sendable (String) -> Void
    /// Whether the window is open: on screen, minimized, or hidden with the
    /// app.
    private var isOpen = false

    /// The window, closed, for Lucas's cards in `model`, which opens where he
    /// left it, as the app's preferences keep it under `frameName`: Ficha
    /// Dev's second device keeps its own, and a scratch run none. A deck's
    /// Statistics… calls `openStatistics` with the deck's whole name, and
    /// does nothing where none is given, as on Ficha Dev's second device and
    /// in `make render`.
    init(
        model: AppModel, frameName: String = "Cards",
        openStatistics: @escaping @MainActor @Sendable (String) -> Void = { _ in }
    ) {
        self.model = model
        self.openStatistics = openStatistics
        super.init(
            contentRect: NSRect(origin: .zero, size: SizedWindow.cardsWindow.size(at: model.size, on: NSScreen.main)),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: true)
        title = String(localized: "Cards", comment: "The Cards window's title.")
        isReleasedWhenClosed = false
        isRestorable = false
        // The toolbar, where the split view puts its sidebar button.
        toolbar = NSToolbar()
        toolbarStyle = .unified
        // A scratch run of Ficha Dev keeps no place of its own, as a new
        // install has none, and AppKit keeps one in the app's own
        // preferences, where it would move Ficha Dev's window (#646).
        guard (try? AppVariant.current.scratchName) == nil else {
            center()
            return
        }
        if !setFrameUsingName(frameName) {
            center()
        }
        setFrameAutosaveName(frameName)
    }

    /// Opens the window where Lucas left it, with his cards as they are now,
    /// and shows the app in the Dock and in ⌘Tab. When it's open, it comes
    /// forward.
    func open() {
        guard !isOpen else {
            bringForwardWithTheApp()
            return
        }
        isOpen = true
        makeContent()
        NSApplication.shared.setActivationPolicy(.regular)
        bringForwardWithTheApp()
    }

    /// Gives the window its content, with Lucas's cards as they are now, as
    /// it opens: the app opens it on screen, and `make render` offscreen. The
    /// content is made each time the window opens, so it starts on the first
    /// deck of the queue new cards come from, with nothing selected or
    /// searched, and stops reading the cards once it closes. `make render`
    /// may give it a state to open with instead, partway through an import.
    func makeContent(opening state: CardsWindowState? = nil) {
        // Once SwiftUI lays it out, a window's hosting view sets the window's
        // minimum whatever contentMinSize says: from its content's least size
        // with .minSize, and to none without it. So the content says how
        // small it can be, and the hosting view sets nothing else.
        let root = SizedCardsView(
            cards: CardsView(model: model, state: state), model: model,
            screen: { [weak self] in self?.screen ?? NSScreen.main },
            grow: { [weak self] least in self?.grow(toAtLeast: least) })
        // A deck's Statistics… opens the Statistics window on the deck.
        let content = NSHostingView(rootView: root.environment(\.openStatistics, openStatistics))
        // The toolbar, and the title, as the content names it.
        content.sceneBridgingOptions = [.toolbars, .title]
        content.sizingOptions = [.minSize]
        contentView = content
    }

    /// Grows the window's content to `least`, the least it can be at the
    /// app's size, as the size grows while it's open, keeping its top left
    /// corner, within its screen; a window Lucas made larger stays as it is.
    private func grow(toAtLeast least: CGSize) {
        let content = contentRect(forFrameRect: frame).size
        guard content.width < least.width || content.height < least.height else { return }
        let grown = CGSize(width: max(content.width, least.width), height: max(content.height, least.height))
        var newFrame = frameRect(forContentRect: NSRect(origin: .zero, size: grown))
        newFrame.origin = NSPoint(x: frame.minX, y: frame.maxY - newFrame.height)
        if let visible = (screen ?? NSScreen.main)?.visibleFrame {
            newFrame.origin.x = max(visible.minX, min(newFrame.minX, visible.maxX - newFrame.width))
            newFrame.origin.y = max(visible.minY, min(newFrame.minY, visible.maxY - newFrame.height))
        }
        setFrame(newFrame, display: true)
    }

    /// Closes the window and its content, and takes the app out of the Dock
    /// and ⌘Tab, unless another Cards window is open, as Ficha Dev's second
    /// device's may be.
    override func close() {
        super.close()
        isOpen = false
        contentView = nil
        guard !NSApplication.shared.windows.contains(where: { $0 !== self && ($0 as? CardsWindow)?.isOpen == true })
        else { return }
        NSApplication.shared.setActivationPolicy(.accessory)
    }
}

/// The Cards window's content at the app's one size (ADR 0056), which
/// `model` keeps and the open window follows at once: no smaller than the
/// window's least at that size, within its screen, enough for the sidebar,
/// the grid and the detail side by side, which it grows the window to as the
/// size grows. The view is made once, as the window opens, so a change of
/// size doesn't open the window's state again.
private struct SizedCardsView: View {
    let cards: CardsView
    let model: AppModel
    /// The window's screen, or the one in front before it shows.
    let screen: () -> NSScreen?
    /// Grows the window to the least it can be.
    let grow: (CGSize) -> Void

    var body: some View {
        let least = SizedWindow.cardsWindowLeast.size(at: model.size, on: screen())
        cards
            .frame(minWidth: least.width, minHeight: least.height)
            .sizedAsTheApp(model.size)
            .onChange(of: least) { _, least in
                grow(least)
            }
    }
}
