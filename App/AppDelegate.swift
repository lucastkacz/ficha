import AppKit
import CoreServices
import FichaCore
import FichaData
import FichaICloud
import FichaSVG
import os

private let logger = Logger(subsystem: "com.lucastkacz.ficha", category: "icloud")
/// The log of how a launch came.
private let launchLogger = Logger(subsystem: "com.lucastkacz.ficha", category: "launch")

/// Opens the database in this app's own data folder when the app launches,
/// and starts the appearances, the widget's reloads and sync through iCloud.
/// When it can't open the database, the app says why and
/// quits: Ficha doesn't run without its cards. It also opens the links a
/// click on the widget opens the app with. It and `SecondDevice` are the only
/// files of the app that load CloudKit, so `make render` leaves them out.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The app, once it launched with its cards, for its App Intents, which
    /// macOS runs in the app's process.
    private(set) static weak var launched: AppDelegate?

    /// The open database, or why it couldn't be opened, which includes not
    /// reading the settings that decide a card's progress, and in Ficha Dev
    /// not knowing how far its debug menu moved its time.
    let opening = Result { () throws -> AppModel in
        let variant = AppVariant.current
        guard variant.hasDebugMenu else {
            // The real Ficha moves into its App Group's folder first, its
            // preferences included, which the model reads. It always runs on
            // the system's time. Its imports draw SVGs through its SVG
            // drawer, as Ficha Dev's do.
            let dataFolder = try MoveIntoGroup.dataFolderAtLaunch()
            let svgDrawer = variant.svgDrawerIdentifier
            let model = try AppModel(
                engine: try Engine(
                    location: .folder(dataFolder), time: SystemTimeSource(),
                    drawingSVGsWith: { ServiceSVGDrawer(serviceName: svgDrawer) }))
            MoveIntoGroup.keepPreferencesFile(in: dataFolder)
            return model
        }
        // Ficha Dev's engine runs on the time its debug menu moves forward.
        return try AppModel(debugTools: try DebugTools(dataFolder: try variant.dataFolder))
    }

    /// The app's way into Lucas's cards, for the menu, the Cards window and
    /// the review panel, when the database is open.
    var model: AppModel? {
        try? opening.get()
    }

    /// The Cards window, once Lucas opened it.
    private var cardsWindow: CardsWindow?
    /// The Diagnostics window, from the last time it showed.
    private var diagnosticsWindow: AppWindow?
    /// The Settings window, from the last time it showed.
    private var settingsWindow: AppWindow?
    /// The Statistics window, from the last time it showed.
    private var statisticsWindow: AppWindow?
    /// The Welcome page, from the last time it showed.
    private var welcomeWindow: WelcomeWindow?
    /// The Welcome page while it's open.
    private var openWelcomeWindow: WelcomeWindow? {
        welcomeWindow?.isOpen == true ? welcomeWindow : nil
    }
    /// The review panel, once the app launched with its cards.
    private var panel: ReviewPanel?
    /// What shows the review panel on its own, once the app launched with its
    /// cards.
    private var appearances: AppearanceLoop?
    /// What the Mac tells Ficha, once the app launched with its cards.
    private var mac: SystemMacSignals?
    /// This Mac's sync through iCloud, once the app launched with its cards,
    /// when it's signed for iCloud (`AppVariant.isSignedForICloud`).
    private var iCloud: CloudKitSync?
    /// Ficha Dev's second device, once its debug menu opened it.
    private var secondDevice: SecondDevice?
    /// What reloads the widget, once the app launched with its cards.
    private var widgetReloads: WidgetReloads?
    /// The monitor of the keys that change the app's size from any of its
    /// windows (`SizeKeys`), once the app launched with its cards.
    private var sizeKeys: Any?
    /// The widget's link that waits: one that launched the app, which macOS
    /// hands over before the app finished launching, until the review panel
    /// can open it, or one that came while the Welcome page was open, until a
    /// button closes the page.
    private var pendingLink: WidgetLink?
    /// The deck's `.ficha` Finder opened Ficha with, while it waits as the
    /// widget's link does: one that launched the app, until it finished
    /// launching, or one that came while the Welcome page was open, until a
    /// button closes the page.
    private var pendingDeckFile: URL?

    /// Opens the Cards window, or brings it forward when it's open: there's
    /// only one.
    func openCards() {
        cardsWindowMadeIfNeeded()?.open()
    }

    /// Opens the Cards window on `deck`, one of Ficha's decks, with How
    /// fast? for it, as its Add Deck… does: what the review panel's "You've
    /// met them all" asks for.
    private func openCards(addingFichaDeck deck: FichaDeck) {
        model?.fichaDeckToAdd = deck
        openCards()
    }

    /// The Cards window, made the first time it's asked for, or nil without
    /// a model.
    private func cardsWindowMadeIfNeeded() -> CardsWindow? {
        guard let model else { return nil }
        let statistics: @MainActor @Sendable (String) -> Void = { [weak self] deck in
            self?.openStatistics(onDeck: deck)
        }
        let window = cardsWindow ?? CardsWindow(model: model, openStatistics: statistics)
        cardsWindow = window
        return window
    }

    /// Opens the Diagnostics window: what each detector sees right now,
    /// whether a Focus holds appearances back, and the latest appearances.
    /// When it's open, it comes forward.
    func openDiagnostics() {
        guard let model, let mac else { return }
        open(&diagnosticsWindow) {
            AppWindow(title: DiagnosticsView.windowTitle, content: DiagnosticsView(model: model, mac: mac))
        }
    }

    /// Opens the Statistics window on All decks, as the menu's Statistics…
    /// does (ADR 0058). When it's open, it comes forward as it is.
    func openStatistics() {
        openStatistics(onDeck: nil)
    }

    /// Opens the Statistics window on `deck`, by its whole name, as a deck's
    /// Statistics… in the Cards window does, or on All decks when it's nil.
    /// When it's open, it comes forward, and picks `deck` if there's one:
    /// there's only one.
    private func openStatistics(onDeck deck: String?) {
        guard let model else { return }
        if let deck, statisticsWindow?.isVisible == true {
            model.deckToOpenStatisticsOn = deck
        }
        open(&statisticsWindow) {
            AppWindow.statistics(model: model, onDeck: deck) { [weak self] in
                self?.openCards()
            }
        }
    }

    /// Opens the Settings window: every default Lucas can change, in tabs.
    /// When it's open, it comes forward.
    func openSettings() {
        openSettings(on: nil)
    }

    /// Opens the Settings window on its Advanced tab, scrolled to its foot,
    /// where Backups shows, as "Last backup failed" in the menu does. When
    /// it's open, it comes forward there.
    func openBackupSettings() {
        openSettings(on: .advanced, at: .backups)
    }

    /// Opens the Settings window on its Sync tab, as "iCloud is full" in the
    /// menu does. When it's open, it comes forward on that tab.
    func openSyncSettings() {
        openSettings(on: .sync)
    }

    /// Opens the Settings window on `tab`, scrolled to its foot when
    /// `section` is one of the tab's (`SettingsScroll`), or on the tab Lucas
    /// left it on last. When it's open, it comes forward, on `tab` if there's
    /// one.
    private func openSettings(on tab: SettingsTab?, at section: SettingsSection? = nil) {
        guard let model else { return }
        if let tab, let tabs = settingsWindow?.contentViewController as? SettingsTabViewController {
            tabs.select(tab, at: section)
        }
        open(&settingsWindow) {
            AppWindow(
                tabs: SettingsTabViewController(
                    model: model, closeReviewPanel: { [weak self] in self?.panel?.close(.byLucas) },
                    openDiagnostics: { [weak self] in self?.openDiagnostics() }, openingOn: tab, at: section))
        }
    }

    /// Brings `window` forward when it's open, and otherwise shows the one
    /// `make` makes, in its place.
    private func open(_ window: inout AppWindow?, making make: () -> AppWindow) {
        if let window, window.isVisible {
            window.bringForward()
            return
        }
        let made = make()
        made.show()
        window = made
    }

    /// Opens the review panel with the cards a review now brings, or brings
    /// it forward when it's open.
    func openReviewPanel() {
        panel?.openReviewNow()
    }

    /// Opens the links of the app's scheme, which a click on its widget opens:
    /// a review now that starts with the card the widget showed; and the
    /// files Finder opens Ficha with, as a double-click on a deck's `.ficha`
    /// does (ADR 0044): the Cards window, which asks How fast? for the deck,
    /// as its Open Deck… does, and refuses any other file. It opens one file
    /// at a time, the first, and says in the log it left the others. One
    /// that launches the app comes before it finished launching, and opens
    /// once it has; one that comes while the Welcome page is open opens once
    /// a button closes the page.
    func application(_ application: NSApplication, open urls: [URL]) {
        let files = urls.filter(\.isFileURL)
        if let file = files.first {
            openDeck(file)
        }
        if files.count > 1 {
            launchLogger.info("Opened the first of \(files.count) files and left the others: Ficha opens one at a time")
        }
        for url in urls where !url.isFileURL {
            guard let scheme = WidgetHandover.linkScheme, let link = WidgetLink(url, scheme: scheme) else {
                widgetLogger.error("Ignored a link the app doesn't open: \(url, privacy: .public)")
                continue
            }
            widgetLogger.info("Opening the widget's link \(url, privacy: .public)")
            open(link)
        }
    }

    /// Opens a review now that starts with the card `link` names, or keeps
    /// it until the review panel can open it, and until the user answers the
    /// Welcome page, which comes forward.
    private func open(_ link: WidgetLink) {
        if let openWelcomeWindow {
            pendingLink = link
            openWelcomeWindow.bringForwardWithTheApp()
            return
        }
        guard let panel else {
            pendingLink = link
            return
        }
        panel.openReviewNow(startingWith: link.startingWith)
    }

    /// Opens the Cards window on `file`, which Finder opened Ficha with, for
    /// its state to read it and ask How fast? for its deck, or to refuse it,
    /// or keeps it until the app finished launching, and until the user
    /// answers the Welcome page, which comes forward.
    private func openDeck(_ file: URL) {
        if let openWelcomeWindow {
            pendingDeckFile = file
            openWelcomeWindow.bringForwardWithTheApp()
            return
        }
        guard panel != nil, let model else {
            pendingDeckFile = file
            return
        }
        model.deckFileToOpen = file
        openCards()
    }

    /// Opening the app while it runs, as a double click and Spotlight do:
    /// opens the Cards window, through the same call as the menu's Cards…,
    /// whether any window is on screen or not, and brings it forward, out of
    /// the Dock too, when it's open. While the Welcome page is open, the page
    /// comes forward instead, for the user to answer it first.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let openWelcomeWindow {
            openWelcomeWindow.bringForwardWithTheApp()
        } else {
            openCards()
        }
        return false
    }

    /// What to do once Ficha Dev's debug menu moved its time forward: count
    /// the menu's progress again, since cards may have come due, and reload
    /// the widget.
    func timeMoved() {
        model?.countProgress()
        widgetReloads?.timeMoved()
    }

    /// Asks the engine right away whether the review panel shows up on its
    /// own, for Ficha Dev's debug menu, and shows it if so, as every check
    /// does, noting an appearance a suppression holds back: what the check
    /// came to, or nil before the app launched with its cards.
    func checkAppearanceNow() -> AppearanceCheck? {
        appearances?.check()
    }

    /// Holds appearances back, or stops, as Ficha's filter in a Focus says
    /// when macOS runs it as the Focus turns on or off.
    func focusChanged(holdsBack: Bool) {
        mac?.focusChanged(holdsBack: holdsBack)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // First, while the event is the launch's: an alert below handles others.
        let launch = AppOpening.Launch.fromCurrentAppleEvent
        switch opening {
        case .success(let model):
            let mac = SystemMacSignals { model.now }
            let panel = ReviewPanel(model: model, mac: mac)
            let appearances = AppearanceLoop(model: model, mac: mac, panel: panel)
            appearances.welcomePageIsOpen = { [weak self] in self?.openWelcomeWindow != nil }
            // Before any panel opens, since an open panel holds the widget's
            // reloads back.
            let widgetReloads = WidgetReloads(model: model)
            panel.whenOpened = { widgetReloads.panelOpened() }
            panel.whenClosed = { widgetReloads.panelClosed() }
            panel.whenAddingFichaDeck = { [weak self] in self?.openCards(addingFichaDeck: $0) }
            self.mac = mac
            self.panel = panel
            self.appearances = appearances
            self.widgetReloads = widgetReloads
            // Before the Welcome page, which an App Intent can run during.
            Self.launched = self
            sizeKeys = SizeKeys.start(model: model)
            appearances.start()
            model.startBackups()
            startSyncing(model)
            widgetReloads.start()
            showWhatOpeningShows(launch)
        case .failure(let error):
            showAlert(
                String(localized: "\(AppVariant.current.name) can't open your cards"), explaining: error,
                style: .critical, button: String(localized: "Quit")
            )
            NSApplication.shared.terminate(nil)
        }
    }

    /// Shows what opening the app shows as `launch` came, as `AppOpening`
    /// says, also once `make try` started Ficha Dev's scratch run over: the
    /// Welcome page, which adds or makes the deck the user picked,
    /// keeps the answer and turns start at login on for Open at Login as
    /// soon as it's answered, a step before Shall we begin? when that
    /// follows, so quitting there loses neither, and goes on once it ended;
    /// or else goes on at once.
    private func showWhatOpeningShows(_ launch: AppOpening.Launch) {
        let appOpening = AppOpening(
            appMayStartAtLogin: StartAtLogin.isAvailable, isSetUp: Preferences.startsAtLoginIsSetUp,
            startsAtLogin: StartAtLogin.status.startsAtLogin, launch: launch, startedOver: ScratchStartOver.happened)
        guard appOpening.showsWelcomePage else {
            finishOpening(opensCardsWindow: appOpening.opensCardsWindow)
            return
        }
        openWelcomePage(appOpening) { opening in
            Preferences.startsAtLoginIsSetUp = opening.isSetUp
            if opening.turnsOnStartAtLogin {
                StartAtLogin.turn(on: true)
            }
        } ended: { [weak self] page in
            self?.finishOpening(
                reviewingNow: page.startsReviewNow, startingWith: page.firstCard,
                opensCardsWindow: page.opensCardsWindow, onDeck: page.deckToOpenOn)
        }
    }

    /// What follows the Welcome page, or a launch with none: the review
    /// panel on a review now when `reviewingNow`, as the page's Show Me a
    /// Card asks, as the menu's Review Now opens it, starting with `first`,
    /// the deck's first new card the page offered, also while other cards
    /// are due, as a click on the widget starts one; or the Cards window when
    /// it opens, on `deck`, by its whole name, when the page made one; then
    /// what couldn't be read, and the link and the deck's file that wait,
    /// which launched the app or came while the page was open.
    private func finishOpening(
        reviewingNow: Bool = false, startingWith first: CardWay? = nil, opensCardsWindow: Bool,
        onDeck deck: String? = nil
    ) {
        if reviewingNow {
            panel?.openReviewNow(startingWith: first)
        }
        if opensCardsWindow {
            openCards(onDeck: deck)
        }
        sayIfSettingsAreUnreadable()
        openPendingLink()
    }

    /// Opens the Cards window, on `deck`, by its whole name, when there's
    /// one, which its sidebar chooses: the deck the Welcome page made.
    private func openCards(onDeck deck: String?) {
        if let deck {
            model?.deckToOpenCardsOn = deck
        }
        openCards()
    }

    /// Opens the link that waits, and the deck's file, if one does.
    private func openPendingLink() {
        if let pendingLink {
            self.pendingLink = nil
            open(pendingLink)
        }
        if let pendingDeckFile {
            self.pendingDeckFile = nil
            openDeck(pendingDeckFile)
        }
    }

    /// Shows the Welcome page as `opening` shows it, on the model's engine,
    /// with the app's settings and Ficha's decks, which it reads from the
    /// app's resources as it opens, and offers again as the cards change,
    /// as when iCloud brings them, or brings it forward when it's open:
    /// `answered` takes the page's opening as soon as the page answered
    /// whether the app opens at login, and `ended` takes the page once it
    /// ended, which closes it.
    private func openWelcomePage(
        _ opening: AppOpening, answered: @escaping (AppOpening) -> Void,
        ended: @escaping (WelcomePageState) -> Void
    ) {
        guard let model else { return }
        if let openWelcomeWindow {
            openWelcomeWindow.bringForwardWithTheApp()
            return
        }
        let page = model.engine.openWelcomePage(opening, fichaDecks: [:], settings: model.settings)
        let window = WelcomeWindow(app: .current, model: model, page: page) {
            model.changes()
        } readFichaDecks: {
            await model.readFichaDecks()
        } answered: {
            answered($0)
        } ended: { [weak self] page in
            self?.welcomeWindow?.close()
            ended(page)
        }
        welcomeWindow = window
        window.show()
    }

    /// Shows the Welcome page as the real Ficha asks it, for Ficha Dev's debug
    /// menu, which adds or makes the deck picked on Ficha Dev's cards. Its
    /// answer to whether it opens at login changes nothing, since Ficha Dev
    /// never starts at login, and its end opens the review panel on a review
    /// now that starts with the deck's first new card after Show Me a Card,
    /// as the launch's page does, or else the Cards window, on the deck it
    /// made when it made one.
    func showWelcomePage() {
        let opening = AppOpening(appMayStartAtLogin: true, isSetUp: false, startsAtLogin: false, launch: .byHand)
        openWelcomePage(opening) { _ in
            // Ficha Dev never starts at login, so the answer changes nothing.
        } ended: { [weak self] page in
            if page.startsReviewNow {
                self?.panel?.openReviewNow(startingWith: page.firstCard)
            }
            if page.opensCardsWindow {
                self?.openCards(onDeck: page.deckToOpenOn)
            }
            self?.openPendingLink()
        }
    }

    /// Starts syncing `model`'s cards through iCloud, in the environment the
    /// app's entitlements name (ADR 0017), while Settings' switch is on: what
    /// waits now, those changes made while the app didn't run included, and
    /// then each change to the database, whichever process made it. The sync
    /// follows the switch as it's turned on and off (`CloudKitSync`). Only
    /// then does the app show Settings' Sync tab and the menu's line while
    /// iCloud is full. A scratch run syncs in zones of its own
    /// (`AppVariant.scratchName`).
    private func startSyncing(_ model: AppModel) {
        // A build signed without iCloud's entitlements leaves sync off
        // instead, and shows no Sync tab, which would wait forever for the
        // account.
        guard AppVariant.isSignedForICloud else {
            logger.fault("Sync through iCloud stays off: this build isn't signed for iCloud")
            return
        }
        let zones: ICloudZones
        do {
            zones = try AppVariant.current.scratchName.map(ICloudZones.scratch) ?? .ficha
        } catch {
            // The data folder opened, named after the same scratch run, so
            // this never happens.
            logger.fault("Sync through iCloud stays off: \(error.localizedDescription, privacy: .public)")
            return
        }
        let iCloud = CloudKitSync(engine: model.engine, zones: zones, device: "This Mac")
        self.iCloud = iCloud
        model.sync = model.engine.openSyncTab()
        Task { await iCloud.run() }
    }

    /// Opens the second device's Cards window, for Ficha Dev's debug menu,
    /// opening the second device first if it isn't open.
    func openSecondDeviceCards() {
        openedSecondDevice()?.openCards()
    }

    /// Opens the second device's review panel with the cards a review now
    /// brings there, for Ficha Dev's debug menu.
    func reviewNowOnSecondDevice() {
        openedSecondDevice()?.reviewNow()
    }

    /// Sends what waits and fetches what changed now, on this Mac and on the
    /// second device once it's open, for Ficha Dev's debug menu, instead of
    /// waiting for iCloud's engine.
    func syncNow() {
        let thisMac = iCloud
        let secondDevice = secondDevice
        Task {
            await thisMac?.syncNow()
            await secondDevice?.syncNow()
        }
    }

    /// Ficha Dev's second device, opened if it isn't yet, or nil when it
    /// can't be, which an alert says why.
    private func openedSecondDevice() -> SecondDevice? {
        if let secondDevice {
            return secondDevice
        }
        guard let debugTools = model?.debugTools else { return nil }
        guard let iCloud else {
            showAlert(
                "Ficha Dev doesn't sync, so it has no second device",
                details: """
                    It doesn't sync through iCloud when it isn't signed for iCloud. Build it with make run, with \
                    your team's ID in iPhone/Local.xcconfig, as docs/development.md says.
                    """,
                style: .warning, button: "OK")
            return nil
        }
        do {
            let device = try SecondDevice(debugTools: debugTools, beside: iCloud)
            secondDevice = device
            return device
        } catch {
            showAlert("Couldn't open the second device", explaining: error, style: .warning, button: "OK")
            return nil
        }
    }

    /// Says which stored settings couldn't be read, as when they were edited
    /// by hand, if any: they're at their defaults until Lucas sets them
    /// again.
    private func sayIfSettingsAreUnreadable() {
        guard !Preferences.unreadable.isEmpty else { return }
        let names = Preferences.unreadable.sorted().formatted(.list(type: .and))
        showAlert(
            String(localized: "Some settings couldn't be read"),
            details: String(
                localized: """
                    \(AppVariant.current.name) couldn't read these settings, as when they're edited by hand: \
                    \(names). They're at their defaults until you set them again in Settings.
                    """,
                comment: "An alert at launch. The names are the settings' names in the app's preferences."),
            style: .warning, button: String(localized: "OK"))
    }

    /// An open panel closes as Esc closes it, so it goes into the appearance
    /// log, and its cards stay as they were.
    func applicationWillTerminate(_ notification: Notification) {
        panel?.close(.byLucas)
    }
}

extension AppOpening.Launch {
    /// How this launch came, from the Apple event AppKit is handling, which
    /// `applicationDidFinishLaunching` alone can ask: a probe on macOS 26.3.1
    /// found no event yet in `applicationWillFinishLaunching`, and none in the
    /// main queue's next turn. A launch with nothing to open has
    /// `kAEOpenApplication` there, which AppKit sends itself when nobody did,
    /// so running the executable has it too. A link's launch has no event by
    /// then, since `application(_:open:)` took its own before, and neither has
    /// AppleScript's `launch`, so silence wins for what doesn't say it's by
    /// hand. That event says how the app was launched in its `keyAEPropData`:
    /// nothing by hand, `keyAELaunchedAsLogInItem` at login, and anything else,
    /// such as `keyAELaunchedAsServiceItem`, is for something else. Reading
    /// that property is our own, from community code: Apple doesn't say where
    /// to read it, nor connect it to `SMAppService.mainApp`, so a real login is
    /// a hand check, which reads the log's line.
    fileprivate static var fromCurrentAppleEvent: AppOpening.Launch {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let launchedAs = event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))
        let launch: AppOpening.Launch =
            if event?.eventClass != AEEventClass(kCoreEventClass) || event?.eventID != AEEventID(kAEOpenApplication) {
                .forSomethingElse
            } else if let launchedAs {
                launchedAs.enumCodeValue == OSType(keyAELaunchedAsLogInItem) ? .atLogin : .forSomethingElse
            } else {
                .byHand
            }
        // At the notice level, which macOS keeps on disk, unlike the info
        // level's, so a hand check can still read it long after a login.
        launchLogger.notice(
            """
            This launch reads as \(String(describing: launch), privacy: .public): its Apple event's class is \
            \(event?.eventClass.fourCharacters ?? "none", privacy: .public), its ID \
            \(event?.eventID.fourCharacters ?? "none", privacy: .public), and its keyAEPropData \
            \(launchedAs?.description ?? "none", privacy: .public)
            """)
        return launch
    }
}

extension FourCharCode {
    /// The code as Apple's headers write it, such as `aevt`, for the log.
    fileprivate var fourCharacters: String {
        String(decoding: withUnsafeBytes(of: bigEndian) { Array($0) }, as: UTF8.self)
    }
}
