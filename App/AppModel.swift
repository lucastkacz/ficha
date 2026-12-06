import FichaCore
import FichaData
import Foundation
import Observation
import os

private let logger = Logger(subsystem: "com.lucastkacz.ficha", category: "menu")

/// The app's way into Lucas's cards: it goes through the engine and keeps what
/// the menu shows up to date, whether the app or the `ficha` CLI changed it.
@Observable
final class AppModel {
    /// The engine on Lucas's cards, which sync through iCloud works on too.
    let engine: Engine
    /// What Ficha Dev's debug menu does, or nil in the real Ficha, which has no
    /// debug menu.
    let debugTools: DebugTools?
    /// The settings the engine decides with, as Lucas left them in Settings:
    /// this device's own, which the app keeps in its preferences, and the
    /// settings that decide a card's progress, which the engine keeps in the
    /// database, since they sync, and which another device may change. A
    /// change applies from the next decision on, and the menu counts again at
    /// once; an open review panel keeps the settings it opened with.
    var settings: ReviewSettings {
        didSet {
            Preferences.save(settings)
            if settings.progress != oldValue.progress {
                keepProgressSettings(changedFrom: oldValue.progress)
            }
            countProgress()
            pace.read(settings)
        }
    }
    /// Why the engine couldn't keep the last change to the settings that
    /// decide a card's progress, for Settings to say, until Lucas closes its
    /// alert. Settings shows the change meanwhile, until the database changes
    /// again or the app quits.
    var progressSettingsFailure: EngineError?
    /// Whether the menu-bar icon shows how many cards are due: off by
    /// default, so Ficha doesn't pressure Lucas.
    var showsDueCount = Preferences.showsDueCount {
        didSet {
            Preferences.showsDueCount = showsDueCount
        }
    }
    /// The app's one size, its text, rows, symbols and cards in every window
    /// (ADR 0056), as Lucas left it with ⌘+, ⌘− and ⌘0 or in Settings, this
    /// Mac's own, since it decides no progress (ADR 0017): the one value
    /// every window reads its size from, through `\.appSize`, so no two
    /// disagree. A change applies at once, in every open window too. Each
    /// size chosen or stepped to is kept, the one it already was too, so a
    /// kept size that couldn't be read goes once a size is chosen, or ⌘0
    /// pressed.
    var appSize = Preferences.appSize() {
        didSet {
            Preferences.save(appSize.size)
        }
    }
    /// The size every window shows at, `appSize`'s.
    var size: CardSize { appSize.size }
    /// How often Ficha backs up on its own, and how many backups it keeps, as
    /// Lucas left them in Settings, which keeps them in the app's
    /// preferences. A change applies from the next backup on.
    var backupSettings = Preferences.backupSettings() {
        didSet {
            Preferences.save(backupSettings)
        }
    }
    /// The backups the app saves on its own, once they started, and Settings'
    /// Backups, in its Advanced tab, which lists the copies and acts on them:
    /// the menu says when the last backup failed.
    var backups: BackupsState
    /// Settings' Pace tab: How fast?, at the pace of `settings`' new cards a
    /// day, and the queue new cards come from, which the model reads again as
    /// the settings or the database change.
    var pace: PaceTabState
    /// Settings' Sync tab, and the menu's line while iCloud is full, which
    /// the app's delegate opens as it starts syncing, or nil in a build not
    /// signed for iCloud, which doesn't sync and shows neither.
    var sync: SyncTabState?
    /// What the menu shows of Lucas's progress, or nil when it couldn't be
    /// counted (the engine logs why).
    private(set) var progress: ProgressCounts?
    /// When the next card comes, which the menu's line at its top says while
    /// no card waits (ADR 0052, #601), read with the database's last closing
    /// as the progress is counted, or nil when it couldn't be read (the
    /// engine logs why).
    private(set) var nextCard: NextCard?
    /// The menu's deck line: the deck in progress, the queue's first deck
    /// with new cards left, with how far it is, as the engine reads it with
    /// the app's active hours (#541), or nil while no deck has new cards
    /// left, or when it couldn't be read (the engine logs why).
    private(set) var deckInProgress: DeckInProgress?
    /// The one of Ficha's decks the review panel's "You've met them all"
    /// asked to add, until the Cards window, which it opens, takes it, at
    /// once, for its state to ask How fast? for it as soon as nothing's open
    /// there (`CardsWindowState.askToAddFichaDeck(_:)`, #458): nil while
    /// none waits.
    var fichaDeckToAdd: FichaDeck?
    /// The deck's `.ficha` Finder opened Ficha with, which opens the Cards
    /// window, until the window takes it, at once, for its state to read it
    /// and ask How fast? for its deck as soon as nothing's open there
    /// (`CardsWindowState.openDeck(_:)`, #554): nil while none waits.
    var deckFileToOpen: URL?
    /// The deck, by its whole name, the Welcome page made for the Cards
    /// window to open on (`WelcomePageState.deckToOpenOn`, #467), until the
    /// window, which it opens, takes it, at once, and has its sidebar choose
    /// it: nil while none waits.
    var deckToOpenCardsOn: String?
    /// The deck, by its whole name, a deck's Statistics… in the Cards window
    /// asked the open Statistics window to pick, until the window takes it,
    /// at once: nil while none waits. A Statistics window that isn't open
    /// opens on the deck instead (`openStatistics(on:)`).
    var deckToOpenStatisticsOn: String?
    /// The card, in a deck, by its whole name, the Statistics window's Open
    /// in Cards asked the Cards window, which it opens, to show (#683),
    /// until the window takes it, at once, and chooses the deck, selects the
    /// card and scrolls to it (`CardsWindowState.showCard(_:inDeck:)`): nil
    /// while none waits.
    var cardToShowInCards: StatisticsState.CardToOpen?
    /// Whether `readFichaDecks()` reads Ficha's decks from the app's
    /// resources: always in the app. `make render`, whose app has no bundle
    /// of its own, turns it off, and gives a picture's windows the decks
    /// itself, read from the repo, so each picture shows the same.
    var readsFichaDecks = true

    /// The real Ficha's way into Lucas's cards, through `engine`, or why the
    /// settings that decide a card's progress couldn't be read.
    convenience init(engine: Engine) throws(EngineError) {
        try self.init(engine: engine, debugTools: nil)
    }

    /// Ficha Dev's, through the engine its debug tools run on their time.
    convenience init(debugTools: DebugTools) throws(EngineError) {
        try self.init(engine: debugTools.engine, debugTools: debugTools)
    }

    private init(engine: Engine, debugTools: DebugTools?) throws(EngineError) {
        self.engine = engine
        self.debugTools = debugTools
        let opened = Preferences.reviewSettings(with: try Self.movedInProgressSettings(of: engine))
        settings = opened
        backups = engine.openBackups()
        pace = engine.openPaceTab(opened)
        // Listening before counting, so no change falls in between.
        let changes = engine.changes()
        countProgress()
        readDeckInProgress()
        Task { [weak self] in
            for await _ in changes {
                guard let self else { return }
                readProgressSettings()
                countProgress()
                readDeckInProgress()
                pace.read(settings)
                sync?.read()
                // So a check can tell, from the log, how soon the menu shows
                // what the CLI changed.
                if let progress {
                    logger.debug("Counted again after a change: \(progress.due) due")
                }
            }
        }
        // Cards come due as time passes, without the database changing, and
        // when the device last synced, which the Sync tab says, changes
        // without the database telling.
        Task { [weak self] in
            while true {
                do {
                    try await Task.sleep(for: .seconds(60))
                } catch {
                    return
                }
                guard let self else { return }
                countProgress()
                sync?.read()
            }
        }
    }

    /// Starts a review now: the cards it brings, for the review panel to go
    /// through, or why they couldn't be brought. A click on the widget starts
    /// it with the card the widget showed, `first`, while review now still
    /// brings it.
    func startReviewNow(startingWith first: CardWay? = nil) -> Result<ReviewPanelModel, EngineError> {
        Result { () throws(EngineError) in
            try openPanel(.reviewNow, with: engine.reviewNow(settings, startingWith: first))
        }
    }

    /// Whether the review panel shows up on its own now, by what `mac` says,
    /// and with which cards, or why not. The engine decides, and notes an
    /// appearance a suppression holds back in the appearance log.
    func checkAppearance(mac: some DeviceSignals) throws(EngineError) -> AppearanceDecision {
        try engine.checkAppearance(settings, mac: mac)
    }

    /// The latest entries of the appearance log, the latest first, up to
    /// `count`, for Diagnostics.
    func latestAppearances(_ count: Int) throws(EngineError) -> [AppearanceLogEntry] {
        Array(try engine.appearanceLog().suffix(count).reversed())
    }

    /// Starts an appearance with the cards the engine picked, for the review
    /// panel to go through, or why the panel couldn't open them.
    func startAppearance(with cards: [PanelCard]) -> Result<ReviewPanelModel, EngineError> {
        Result { () throws(EngineError) in
            try openPanel(.appearance, with: cards)
        }
    }

    /// Opens the review panel with `cards`, which `trigger` brought: it times
    /// Lucas on the system's continuous clock, and writes the note it offers
    /// to flag a card forgotten often with, from its String Catalog.
    private func openPanel(_ trigger: Trigger, with cards: [PanelCard]) throws(EngineError) -> ReviewPanelModel {
        ReviewPanelModel(
            try engine.openPanel(
                trigger, with: cards, settings: settings, clock: ContinuousClock(),
                forgottenOftenNote: { ReviewPanelView.forgottenOftenNote(for: $0) }))
    }

    /// Opens the Cards window on Lucas's cards as they are now, with the
    /// scheduling settings and the active hours he set, remembering the deck
    /// he last added a card to, as this Mac's preferences keep it: what he
    /// does in it goes through the state. It reads them before the window's
    /// first layout, so the opening deck's grid is there for it: the split view
    /// opens the middle pane at its ideal width only then, and at its least
    /// otherwise (#391). The window reads them again as it starts listening
    /// for changes.
    func openCardsWindow() -> CardsWindowState {
        var state = engine.openCardsWindow(
            with: settings.scheduler, activeHours: settings.activeHours, lastDeckAddedTo: Preferences.lastDeckAddedTo)
        state.read(with: settings.scheduler)
        return state
    }

    /// Opens the Statistics window on the deck `deck`, by its whole name, or
    /// on All decks when it's nil, with the cards and their review log as
    /// they are now, read before the window's first layout, so it opens at
    /// its size with its numbers. The window reads them again as it starts
    /// listening for changes.
    func openStatistics(on deck: String?) -> StatisticsState {
        var state = engine.openStatistics(on: deck)
        state.read()
        return state
    }

    /// Every change to Lucas's cards from now on, by the app or by the
    /// `ficha` CLI, for a window that shows them to read them again.
    func changes() -> AsyncStream<Void> {
        engine.changes()
    }

    /// Ficha's decks, each as its file in the app's resources holds it, or
    /// why it couldn't be read, such as a file missing from a damaged copy
    /// of the app (ADR 0040), which the windows that offer them take as they
    /// are, to decide what they list and say: read away from the main
    /// actor, since reading them takes a while. Reading one imports nothing.
    /// Nil while `readsFichaDecks` is off, when the render tool gives the
    /// windows the decks itself.
    func readFichaDecks() async -> [FichaDeck: Result<FichaDeckFile, EngineError>]? {
        guard readsFichaDecks else { return nil }
        let files = FichaDeck.allCases.map { deck in (deck: deck, file: Self.fileOfFichaDeck(deck)) }
        return await readAwayFromTheMainActor(files, with: engine)
    }

    /// Where the file of `deck` is in the app's resources, where `project.yml`
    /// puts every file of `App/` without its folders; or, when they lack it,
    /// where it would be, for the engine to say it's missing.
    private static func fileOfFichaDeck(_ deck: FichaDeck) -> URL {
        let name = "\(deck.fileName).\(DeckFile.fileExtension)"
        return Bundle.main.url(forResource: name, withExtension: nil)
            ?? (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appending(path: name)
    }

    /// The engine's time: the system's, or, in Ficha Dev, the time its debug
    /// menu moves forward.
    var now: Date {
        engine.now
    }

    /// Starts the backups the app saves on its own: one now, when it's due,
    /// and then a check every minute, which saves one as the hour, day or week
    /// changes, also when Ficha Dev's debug menu moves the time.
    func startBackups() {
        backups.backUpIfDue(backupSettings)
        Task { [weak self] in
            while true {
                do {
                    try await Task.sleep(for: .seconds(60))
                } catch {
                    return
                }
                guard let self else { return }
                backups.backUpIfDue(backupSettings)
            }
        }
    }

    /// Counts again what the menu shows of Lucas's progress, and reads again
    /// when the next card comes, which the menu's line says with it. Changes
    /// to the database and the settings, such as a panel's closing, and the
    /// passing of time count it on their own; Ficha Dev's debug menu asks for
    /// it when it moves the time.
    func countProgress() {
        progress = try? engine.progress(settings)
        nextCard = try? engine.nextCardComing(settings)
    }

    /// Reads again the menu's deck line, the deck in progress, whenever the
    /// database changes.
    private func readDeckInProgress() {
        deckInProgress = try? engine.deckInProgress(activeHours: settings.activeHours)
    }

    /// Reads again the settings that decide a card's progress, whenever the
    /// database changes, as when another device changed them, or a restore
    /// brought back a copy's. When they can't be read, they stay as they were
    /// (the engine logs why).
    private func readProgressSettings() {
        guard let progress = try? Self.movedInProgressSettings(of: engine), progress != settings.progress else {
            return
        }
        settings.progress = progress
    }

    /// Has the engine keep those of the settings that decide a card's
    /// progress that Lucas changed in Settings from `old`, or keeps why it
    /// couldn't, for Settings to say.
    private func keepProgressSettings(changedFrom old: ProgressSettings) {
        do {
            try engine.saveProgressSettings(settings.progress, changedFrom: old)
        } catch {
            progressSettingsFailure = error
        }
    }

    /// The settings that decide a card's progress, as `engine`'s database
    /// holds them, once the engine moved in those the preferences kept before
    /// they synced, when it held none: at the update, whether the CLI opened
    /// the database first, and after a restore of a copy from before it.
    private static func movedInProgressSettings(of engine: Engine) throws(EngineError) -> ProgressSettings {
        try engine.moveInProgressSettings { Preferences.progressSettingsBeforeSync() }
        return try engine.progressSettings()
    }
}

/// Each of Ficha's decks in `files` as `engine` reads its file, or why it
/// couldn't, by deck, away from the main actor: reading the files' pictures
/// takes a while, while the windows go on answering.
@concurrent
private func readAwayFromTheMainActor(_ files: [(deck: FichaDeck, file: URL)], with engine: Engine) async
    -> [FichaDeck: Result<FichaDeckFile, EngineError>]
{
    var read: [FichaDeck: Result<FichaDeckFile, EngineError>] = [:]
    for (deck, file) in files {
        do throws(EngineError) {
            let deckFile = try await engine.readFichaDeck(deck, at: file)
            read[deck] = .success(deckFile)
        } catch {
            read[deck] = .failure(error)
        }
    }
    return read
}
