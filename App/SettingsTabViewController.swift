import AppKit
import FichaCore
import FichaData
import Observation
import SwiftUI

extension SettingsTab {
    /// The tab `item` shows, if it's one of these.
    init?(of item: NSTabViewItem?) {
        guard let identifier = item?.identifier as? String else { return nil }
        self.init(rawValue: identifier)
    }

    /// The tab's name, under its icon and in the window's title.
    var name: String {
        switch self {
        case .general: String(localized: "General", comment: "A tab of the Settings window.")
        case .pace:
            String(
                localized: "Pace",
                comment: """
                    A tab of the Settings window: how fast new cards come, and the queue of decks they come from.
                    """)
        case .interruptions:
            String(
                localized: "Interruptions",
                comment: """
                    A tab of the Settings window: when the review panel shows up on its own, and what holds it back.
                    """)
        case .panel:
            String(
                localized: "Panel",
                comment: """
                    A tab of the Settings window: how the review panel behaves once it shows up on its own, whether \
                    it takes the keyboard and when it closes.
                    """)
        case .sync: String(localized: "Sync", comment: "A tab of the Settings window: sync through iCloud.")
        case .advanced:
            String(
                localized: "Advanced",
                comment: """
                    A tab of the Settings window: when cards come back, as Anki's deck options set it, the backups and \
                    Diagnostics.
                    """)
        }
    }

    /// The tab's icon.
    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .pace: "speedometer"
        case .interruptions: "clock"
        // One of SF Symbols' small windows, as the review panel is one
        // (ADR 0056).
        case .panel: "macwindow"
        case .sync: "icloud"
        case .advanced: "slider.horizontal.3"
        }
    }
}

/// Where a tab of Settings scrolls to, as Settings is asked to show one of
/// its sections, such as Advanced's Backups, which "Last backup failed" in
/// the menu opens, at Advanced's foot (`SettingsTabContent`): each request
/// scrolls once, even for the section asked for before.
@Observable
final class SettingsScroll {
    /// The section asked for last, or nil while none was.
    private(set) var section: SettingsSection?
    /// How many times a section was asked for, so a tab scrolls each time.
    private(set) var requests = 0

    /// Asks the tab that holds `section` to scroll to its foot, which shows
    /// it when it's one of Advanced's last: Backups, the copies or
    /// Diagnostics.
    func scroll(to section: SettingsSection) {
        self.section = section
        requests += 1
    }
}

/// How wide Settings' tabs are, and so the window, at the app's size
/// (`SettingsWidth`), which each tab's content follows as the size changes
/// while Settings is open.
@Observable
final class SettingsTabsWidth {
    /// The width, in points.
    var points: CGFloat = 500
}

/// The Settings window's content, as a Mac's usual settings window: its six
/// tabs in the toolbar (#492, #663), each as tall as its settings up to a cap,
/// past which it scrolls, three quarters of the screen until Lucas drags
/// the window's corner, and then the height he dragged it to, for every tab,
/// as `SettingsHeight` decides (#603); and the window as tall as the
/// selected tab and as wide as its toolbar's tabs need, 500 points at least,
/// grown with the app's one size (ADR 0056), within its screen. Each tab
/// draws at that size, and follows it at once as it changes while Settings
/// is open, from the keys or from General's Size row. It opens on the tab
/// Lucas left it on last, unless it's asked to open on another.
final class SettingsTabViewController: NSTabViewController {
    /// The app's model, whose size the tabs draw at.
    private var model: AppModel?
    /// How wide the toolbar needs to be to show every tab's name, which keeps
    /// macOS's size (ADR 0056), so it's the least the tabs are at any size.
    private var toolbarWidth: CGFloat = 500
    /// How wide every tab is at the app's size, and so the window.
    private let width = SettingsTabsWidth()
    /// Whether the window has shown, and so been centered once.
    private var hasShown = false
    /// Where a tab scrolls to, as Settings is asked to show a section.
    private let scroll = SettingsScroll()

    /// The tabs of every default Lucas can change in `model`, with the Sync
    /// tab in an app that syncs: Advanced closes the review panel with
    /// `closeReviewPanel` before a restore, and opens the Diagnostics window
    /// with `openDiagnostics`.
    /// It opens on `tab`, scrolled to its foot when `section` is one of the
    /// tab's (`SettingsScroll`), or on the tab Lucas left it on last, when
    /// the window has it.
    convenience init(
        model: AppModel, closeReviewPanel: @escaping () -> Void, openDiagnostics: @escaping () -> Void,
        openingOn tab: SettingsTab? = nil, at section: SettingsSection? = nil
    ) {
        self.init(nibName: nil, bundle: nil)
        // Read before adding the tabs, since adding the first one selects it.
        let firstTab = tab ?? Preferences.settingsTab
        tabStyle = .toolbar
        self.model = model
        let tabs = SettingsTab.shown(syncing: model.sync != nil)
        toolbarWidth = Self.toolbarWidth(showing: tabs)
        followTheSize()
        for shown in tabs {
            add(
                shown,
                content: SettingsTabContent(
                    tab: shown, model: model, width: width, closeReviewPanel: closeReviewPanel,
                    openDiagnostics: openDiagnostics, scroll: scroll))
        }
        select(firstTab, at: section)
    }

    /// How wide the toolbar needs to be with `tabs` in it to show every
    /// tab's name, since a name can't wrap and AppKit hides the tabs that
    /// don't fit behind ». Settings is 500 points wide at 100%, or as wide as
    /// this. The forms inside keep wrapping their texts, and Advanced's table
    /// of copies fits by narrowing its Kind column, whose texts wrap too
    /// (`CopyTableColumns`). Our own sum of AppKit's toolbar, as `make
    /// render`'s pictures measure it: each name in the toolbar's font, at
    /// least as wide as an icon, the room between two tabs and at the
    /// window's edges.
    private static func toolbarWidth(showing tabs: [SettingsTab]) -> CGFloat {
        let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let names = tabs.map { max($0.name.width(in: font), 32) }
        let toolbar = names.reduce(0, +) + 14 * CGFloat(tabs.count - 1) + 2 * 24
        return toolbar.rounded(.up)
    }

    /// How wide the tabs are at `size`, within `visible`, the width the
    /// window's screen shows, when there's one, as FichaKit decides
    /// (`SettingsWidth`).
    private func scaledWidth(at size: CardSize, within visible: CGFloat?) -> CGFloat {
        CGFloat(SettingsWidth.width(toolbar: Double(toolbarWidth), at: size, within: visible.map { Double($0) }))
    }

    /// Follows the app's size, as the keys or General's Size row change it
    /// while Settings is open: the tabs' width, the window's, and each tab's
    /// height, at once. Observation calls back before the size changes, so
    /// it follows a turn later, as `WidgetReloads` does.
    private func followTheSize() {
        guard let model else { return }
        let size = withObservationTracking {
            model.size
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.followTheSize() }
        }
        // Before the tabs' view loads, as Settings is made, or while it's
        // closed, there's no window to follow: it follows as it shows.
        if let window = viewIfLoaded?.window, window.isVisible {
            follow(window)
        } else {
            width.points = scaledWidth(at: size, within: NSScreen.main.map { $0.visibleFrame.width })
        }
    }

    /// Shows `tab`, scrolled to its foot when `section` is one of the tab's
    /// (`SettingsScroll`).
    func select(_ tab: SettingsTab, at section: SettingsSection? = nil) {
        if let index = tabViewItems.firstIndex(where: { SettingsTab(of: $0) == tab }) {
            selectedTabViewItemIndex = index
        }
        if let section, tab.sections.contains(section) {
            scroll.scroll(to: section)
        }
    }

    /// Adds `tab`, which shows `content`, as tall as its content up to the
    /// cap: the content is as wide as every tab (`SettingsTabContent`). It
    /// follows its content's height as it changes, as Sync does when Lucas
    /// picks to sync only the cards in chosen decks, or as the app's size
    /// changes.
    private func add(_ tab: SettingsTab, content: some View) {
        let controller = CappedHostingController(rootView: content)
        controller.sizingOptions = .preferredContentSize
        controller.title = tab.name
        let item = NSTabViewItem(viewController: controller)
        item.identifier = tab.rawValue
        item.label = tab.name
        item.image = NSImage(systemSymbolName: tab.symbol, accessibilityDescription: nil)
        addTabViewItem(item)
    }

    /// Keeps the tab Lucas picks, for the next time Settings opens.
    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        if let tab = SettingsTab(of: tabViewItem) {
            Preferences.settingsTab = tab
        }
        keepTheKeyboardOutOfTheAdvancedTab()
    }

    /// Sizes the tabs for the screen the window is on before it shows, in the
    /// middle of it the first time, and follows the window's resizes and
    /// moves to another screen while it shows.
    override func viewWillAppear() {
        super.viewWillAppear()
        guard let window = view.window else { return }
        follow(window)
        if !hasShown {
            hasShown = true
            window.center()
        }
        let center = NotificationCenter.default
        let resizes = center.addObserver(
            forName: NSWindow.didEndLiveResizeNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepTheDraggedHeight() }
        }
        let moves = center.addObserver(
            forName: NSWindow.didChangeScreenNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.followTheWindow() }
        }
        observers = [resizes, moves]
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        keepTheKeyboardOutOfTheAdvancedTab()
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        // An ⓘ's popover left open doesn't come back as Settings opens again.
        model?.settingsInfo.close()
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
    }

    /// What tells the window's resizes to end and its moves to another
    /// screen, while it shows.
    private var observers: [any NSObjectProtocol] = []

    /// Sizes the tabs for the screen the window is on now, while it shows.
    private func followTheWindow() {
        if let window = view.window {
            follow(window)
        }
    }

    /// Sizes the tabs for the screen `window` is on, as wide as the app's
    /// size makes them within it, and lets Lucas drag it taller or shorter
    /// alone, within what `SettingsHeight` lets him.
    private func follow(_ window: NSWindow) {
        let screen = screenHeight(of: window)
        if let model {
            width.points = scaledWidth(at: model.size, within: screenWidth(of: window))
        }
        window.contentMinSize = NSSize(width: width.points, height: SettingsHeight.floor)
        window.contentMaxSize = NSSize(width: width.points, height: SettingsHeight.tallest(screen: screen))
        show(SettingsHeight(stored: Preferences.settingsHeight, screen: screen))
    }

    /// Keeps the height Lucas dragged Settings to as the cap of every tab,
    /// on this Mac: a tab shorter than it goes back to its own height.
    private func keepTheDraggedHeight() {
        guard let window = view.window else { return }
        let screen = screenHeight(of: window)
        let kept = SettingsHeight.kept(dragged: Double(view.frame.height), screen: screen)
        Preferences.settingsHeight = kept
        show(SettingsHeight(stored: kept, screen: screen))
    }

    /// Shows each tab as `height` decides, and the window as tall as the
    /// selected one and as wide as every tab, its top where it was.
    private func show(_ height: SettingsHeight) {
        for tab in tabViewItems.compactMap({ $0.viewController as? any CappedHosting }) {
            tab.show(height)
        }
        guard let window = view.window, let selected = tabView.selectedTabViewItem?.viewController else { return }
        let content = NSSize(width: width.points, height: selected.preferredContentSize.height)
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: content))
        frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        window.setFrame(frame, display: true)
    }

    /// How wide a tab can be on the screen `window` is on, its visible
    /// width, or nil on no screen, where it grows with the size alone.
    private func screenWidth(of window: NSWindow) -> CGFloat? {
        guard let screen = window.screen ?? NSScreen.main else { return nil }
        return window.contentRect(forFrameRect: screen.visibleFrame).width
    }

    /// How tall a tab can be on the screen `window` is on: its visible
    /// height, less the window's title bar and toolbar; or, on no screen, as
    /// tall as the tab is now.
    private func screenHeight(of window: NSWindow) -> Double {
        guard let screen = window.screen ?? NSScreen.main else { return Double(view.frame.height) }
        return Double(window.contentRect(forFrameRect: screen.visibleFrame).height)
    }

    /// Leaves the keyboard with the window when the Advanced tab shows, as
    /// Settings opens on it or Lucas picks it: AppKit gives it to the tab's
    /// Longest interval field, Settings' only text field, with its number
    /// selected, where a stray keystroke would change a setting that syncs.
    /// A click or Tab puts it there.
    private func keepTheKeyboardOutOfTheAdvancedTab() {
        guard SettingsTab(of: tabView.selectedTabViewItem) == .advanced else { return }
        view.window?.makeFirstResponder(nil)
    }
}

/// A tab of Settings that shows as tall as `SettingsHeight` says.
@MainActor
private protocol CappedHosting {
    /// Shows the tab as tall as `height` says.
    func show(_ height: SettingsHeight)
}

/// A tab's hosting controller, whose preferred size, which the tabs' window
/// takes as the tab shows, is its content's, but no taller than the cap,
/// past which the tab's form scrolls (#603), once the window has measured
/// its screen.
private final class CappedHostingController<Content: View>: NSHostingController<Content>, CappedHosting {
    /// How tall the tab shows: as tall as its content until the window
    /// measures its screen.
    private var height: SettingsHeight?

    /// A tab that shows `rootView`, as tall as its content until the window
    /// measures its screen.
    override init(rootView: Content) {
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override var preferredContentSize: NSSize {
        get {
            let content = super.preferredContentSize
            guard let height else { return content }
            return NSSize(width: content.width, height: height.height(ofContent: Double(content.height)))
        }
        set { super.preferredContentSize = newValue }
    }

    func show(_ height: SettingsHeight) {
        self.height = height
        // Sets its content's size again, so the tabs' window takes the
        // tab's new height.
        preferredContentSize = super.preferredContentSize
    }
}
