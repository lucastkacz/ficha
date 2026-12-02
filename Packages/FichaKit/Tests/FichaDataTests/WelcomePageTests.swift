import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the Welcome page's state (ADR 0035, ADR 0041, ADR 0044, #467):
/// it offers Ficha's decks, read from the repo's `App/FichaDecks/` as the app
/// reads them from its bundle, or a deck of one's own; then How fast?; then
/// whether Ficha opens at login; and its last button adds the deck picked or
/// makes the user's own. They start at 9 in the morning in Buenos Aires, when
/// active hours start, on a new install, at Steady, in the real Ficha's
/// first launch, by hand, with engines in memory.
struct WelcomePageTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let activeHours = ReviewSettings.defaults.activeHours

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Another Ficha adds Arte argentino from the same file with Add Deck…'s
    // import, and saves Faster as `ficha pace faster` does, for the page's
    // engine to match.
    @Test(
        "picking one of Ficha's decks on the Welcome page asks How fast? for it, and the page's last button adds it through the engine's import of Ficha's deck files, at the pace chosen, with its emoji and description",
        .bug(id: 467))
    func pickingOneOfFichasDecksAddsItAtThePaceChosen() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .arteArgentino)
        let arte = try await engine.readFichaDeck(.arteArgentino, at: shipped)
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try ficha.addFichaDeck(try await ficha.readFichaDeck(.arteArgentino, at: shipped))
        let old = try ficha.progressSettings()
        var faster = old
        faster.newCardsPerDay = Pace.faster.newCardsPerDay
        try ficha.saveProgressSettings(faster, changedFrom: old)
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), activeHours: activeHours)

        let offered = page.fichaDecks.map(\.deck)
        let couldGoOnFirst = page.canGoOn
        page.pickFichaDeck(.arteArgentino)
        let canGoOn = page.canGoOn
        page.goOn()
        let howFast = try #require(page.howFast)
        let stepOfHowFast = page.step
        let addedBeforeTheEnd = try engine.cards()
        page.chooseHowFastPace(.faster)
        page.goOn()
        let lastStep = page.step
        page.answer(.notNow)

        #expect(offered == FichaDeck.allCases)
        #expect(!couldGoOnFirst)
        #expect(canGoOn)
        #expect(stepOfHowFast == .howFast)
        #expect(howFast.subject == .fichaDeck(.arteArgentino))
        #expect(howFast.paces.map(\.pace) == [.chill, .steady, .faster])
        #expect(howFast.paces.allSatisfy { $0.finish != nil })
        #expect(addedBeforeTheEnd.isEmpty)
        #expect(lastStep == .openAtLogin)
        #expect(page.isOver)
        #expect(page.failure == nil)
        #expect(page.opening.isSetUp)
        #expect(try engine.cards().map(content(of:)) == ficha.cards().map(content(of:)))
        #expect(try engine.cards().count == arte.cardCount)
        let deck = try #require(try engine.decks().first { $0.name == FichaDeck.arteArgentino.name })
        #expect(deck.emoji == arte.emoji)
        #expect(deck.description == arte.description)
        #expect(arte.description != nil)
        #expect(try engine.progressSettings() == ficha.progressSettings())
        #expect(try engine.progressSettings().newCardsPerDay == Pace.faster.newCardsPerDay)
    }

    // macOS already starts this Ficha at login, so How fast?'s Continue ends
    // the page.
    @Test(
        "making a deck of one's own on the Welcome page asks for its name, with the New Deck sheet's checks, then How fast? with the paces alone, and the page's last button makes it with no card, at the pace chosen, for the Cards window to open on",
        .bug(id: 467))
    func makingADeckOfOnesOwnAsksForItsNameAndMakesItEmpty() async throws {
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: true), fichaDecks: try await fichaDecksInTheRepo(), activeHours: activeHours)

        page.chooseOwnDeck(true)
        let asksForTheName = page.asksForOwnDeckName
        let blank = page.ownDeckEntry
        let couldGoOnBlank = page.canGoOn
        page.nameOwnDeck("Default")
        let defaultsName = page.ownDeckEntry
        let couldGoOnWithDefaultsName = page.canGoOn
        page.nameOwnDeck(" Mis palabras ")
        let named = page.ownDeckEntry
        page.chooseOwnDeck(false)
        let pickUnticked = page.pick
        page.chooseOwnDeck(true)
        let canGoOn = page.canGoOn
        page.goOn()
        let howFast = try #require(page.howFast)
        page.goBack()
        let stepBack = page.step
        let pickBack = page.pick
        page.goOn()
        let decksBeforeTheEnd = try engine.decks()
        let openOnBeforeTheEnd = page.deckToOpenOn
        page.chooseHowFastPace(.chill)
        page.goOn()
        let lastStep = page.step

        #expect(asksForTheName)
        #expect(blank == .blankName)
        #expect(!couldGoOnBlank)
        #expect(defaultsName == .refused(.defaultDeckName("Default")))
        #expect(!couldGoOnWithDefaultsName)
        #expect(named == .name("Mis palabras"))
        #expect(pickUnticked == nil)
        #expect(canGoOn)
        #expect(howFast.subject == .deck("Mis palabras"))
        #expect(howFast.line == .noCards)
        #expect(howFast.paces.map(\.pace) == [.chill, .steady, .faster])
        #expect(howFast.paces.allSatisfy { $0.finish == nil })
        #expect(stepBack == .start)
        #expect(pickBack == .ownDeck)
        #expect(decksBeforeTheEnd.isEmpty)
        #expect(openOnBeforeTheEnd == nil)
        #expect(lastStep == .openAtLogin)
        #expect(page.isOver)
        #expect(page.failure == nil)
        #expect(page.opening.isSetUp)
        #expect(!page.opening.turnsOnStartAtLogin)
        #expect(try engine.decks().map(\.name) == ["Mis palabras"])
        #expect(try engine.cards().isEmpty)
        #expect(try engine.progressSettings().newCardsPerDay == Pace.chill.newCardsPerDay)
        #expect(page.deckToOpenOn == "Mis palabras")
    }

    // On a second Mac, the cards come from iCloud: Skip passes the page with
    // no deck and no pace, after one was picked and a pace chosen for it in
    // How fast?, and asks only whether Ficha opens at
    // login, or, when macOS already starts it then, ends the page.
    @Test(
        "Skip on the Welcome page's first step goes straight to whether Ficha opens at login, and the page ends adding or making no deck and saving no pace",
        .bug(id: 467))
    func skipAddsNoDeckAndSavesNoPace() async throws {
        let paceBefore = try engine.progressSettings()
        var asking = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), activeHours: activeHours)
        var notAsking = engine.openWelcomePage(
            firstLaunch(startsAtLogin: true), fichaDecks: try await fichaDecksInTheRepo(), activeHours: activeHours)

        asking.pickFichaDeck(.arteArgentino)
        asking.goOn()
        asking.chooseHowFastPace(.faster)
        asking.goBack()
        asking.skip()
        let stepAfterSkip = asking.step
        let overAfterSkip = asking.isOver
        asking.answer(.notNow)
        notAsking.chooseOwnDeck(true)
        notAsking.nameOwnDeck("Mis palabras")
        notAsking.skip()

        #expect(stepAfterSkip == .openAtLogin)
        #expect(!overAfterSkip)
        #expect(asking.pick == nil)
        #expect(asking.howFast == nil)
        #expect(asking.isOver)
        #expect(asking.failure == nil)
        #expect(asking.opening.isSetUp)
        #expect(asking.deckToOpenOn == nil)
        #expect(notAsking.isOver)
        #expect(notAsking.failure == nil)
        #expect(notAsking.opening.isSetUp)
        #expect(notAsking.deckToOpenOn == nil)
        #expect(try engine.decks().isEmpty)
        #expect(try engine.cards().isEmpty)
        #expect(try engine.progressSettings() == paceBefore)
    }

    // Arte argentino is picked; then the user previews Flores de Buenos
    // Aires and chooses its fifth flower. Another Ficha adds Flores de
    // Buenos Aires, whose cards come in in its file's order, for the card
    // chosen to match.
    @Test(
        "the Welcome page's Preview… opens a sheet on one of Ficha's decks with all its cards, choosing one shows it whole, and Done closes it on the first step with the pick as it was, adding nothing",
        .bug(id: 598))
    func previewShowsADeckAndLeavesThePick() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .floresDeBuenosAires)
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try ficha.addFichaDeck(try await ficha.readFichaDeck(.floresDeBuenosAires, at: shipped))
        let flower = try #require(try ficha.cards().dropFirst(4).first)
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), activeHours: activeHours)
        page.pickFichaDeck(.arteArgentino)

        page.previewFichaDeck(.floresDeBuenosAires)
        let opened = try #require(page.preview)
        page.choosePreviewCard(4)
        let chosen = try #require(page.preview)
        let pickWhileOpen = page.pick
        page.closePreview()
        let tileIDs = opened.tiles.map(\.id)

        #expect(opened.deck == .floresDeBuenosAires)
        #expect(tileIDs == Array(0..<30))
        #expect(opened.chosenIndex == nil)
        #expect(chosen.chosenIndex == 4)
        #expect(chosen.chosenCard?.front == flower.front)
        #expect(chosen.chosenCard?.back == flower.back)
        #expect(chosen.chosenCard?.frontImage == flower.frontImage)
        #expect(pickWhileOpen == .fichaDeck(.arteArgentino))
        #expect(page.preview == nil)
        #expect(page.step == .start)
        #expect(page.pick == .fichaDeck(.arteArgentino))
        #expect(page.howFast == nil)
        #expect(try engine.cards() == [])
    }

    // Arte argentino is picked, and How fast? asks for it; back on the first
    // step, the page's engine adds Arte argentino, then Flores de Buenos
    // Aires while its Preview sheet is open, as another device's cards would
    // come in, and the page reads Ficha's decks again each time.
    @Test(
        "the Welcome page's Preview… opens only on the first step, on a deck the page offers, an arrow key chooses its first card, and the sheet closes once the page no longer offers its deck",
        .bug(id: 598))
    func previewOpensOnTheFirstStepOnADeckOffered() async throws {
        let decks = try await fichaDecksInTheRepo()
        let arte = try #require(try decks[.arteArgentino]?.get())
        let flores = try #require(try decks[.floresDeBuenosAires]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, activeHours: activeHours)
        page.pickFichaDeck(.arteArgentino)
        page.goOn()

        page.previewFichaDeck(.floresDeBuenosAires)
        let onHowFast = page.preview
        page.goBack()
        try engine.addFichaDeck(arte)
        page.offerFichaDecks(decks)
        page.previewFichaDeck(.arteArgentino)
        let onADeckNotOffered = page.preview
        page.previewFichaDeck(.floresDeBuenosAires)
        page.movePreviewChoice(.down, tilesPerRow: 3)
        let firstChosen = page.preview?.chosenIndex
        page.movePreviewChoice(.down, tilesPerRow: 3)
        let belowIt = page.preview?.chosenIndex
        try engine.addFichaDeck(flores)
        page.offerFichaDecks(decks)

        #expect(onHowFast == nil)
        #expect(onADeckNotOffered == nil)
        #expect(firstChosen == 0)
        #expect(belowIt == 3)
        #expect(page.preview == nil)
        #expect(page.step == .start)
        #expect(page.pick == nil)
    }

    /// The real Ficha's first launch, by hand, which shows the Welcome page:
    /// asking whether it opens at login unless macOS already starts it then,
    /// as `startsAtLogin` says.
    private func firstLaunch(startsAtLogin: Bool) -> AppOpening {
        AppOpening(appMayStartAtLogin: true, isSetUp: false, startsAtLogin: startsAtLogin, launch: .byHand)
    }

    /// Ficha's decks, read from the repo's `App/FichaDecks/` as the app reads
    /// them from its bundle.
    private func fichaDecksInTheRepo() async throws -> [FichaDeck: Result<FichaDeckFile, EngineError>] {
        var files: [FichaDeck: Result<FichaDeckFile, EngineError>] = [:]
        for deck in FichaDeck.allCases {
            files[deck] = .success(try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck)))
        }
        return files
    }
}
