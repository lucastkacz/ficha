import AppKit
import FichaData
import SwiftUI

/// The Cards window: Lucas's decks and their cards in three panes, as Mail lays
/// out its own. There's one, which he can resize down to what fits the three
/// panes, and which opens where he left it. While it's open, the app shows in
/// the Dock and in ⌘Tab, so he can switch back to it as to any app; once it
/// closes, the app lives in the menu bar only again.
final class CardsWindow: NSWindow {
    /// The least the window's content can be below its toolbar: enough for
    /// the sidebar, the grid and the detail side by side.
    static let minimumSize = NSSize(width: 880, height: 440)
    /// The window's content the first time it opens.
    private static let firstSize = NSSize(width: 1120, height: 640)

    private let model: AppModel
    /// Whether the window is open: on screen, minimized, or hidden with the
    /// app.
    private var isOpen = false

    /// The window, closed, for Lucas's cards in `model`, which opens where he
    /// left it, as the app's preferences keep it under `frameName`: Ficha
    /// Dev's second device keeps its own, and a scratch run none.
    init(model: AppModel, frameName: String = "Cards") {
        self.model = model
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.firstSize),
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
        let content = NSHostingView(
            rootView: CardsView(model: model, state: state)
                .frame(minWidth: Self.minimumSize.width, minHeight: Self.minimumSize.height))
        // The toolbar, and the title, as the content names it.
        content.sceneBridgingOptions = [.toolbars, .title]
        content.sizingOptions = [.minSize]
        contentView = content
    }

    // The card size's shortcuts take what a key types, and the Mac's layout can
    // type something else with their keys (`CardSizeKey`): a press of one
    // reaches them as the key it stands for, and then as it came.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let asShortcut = event.asCardSizeShortcut, super.performKeyEquivalent(with: asShortcut) {
            return true
        }
        return super.performKeyEquivalent(with: event)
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
