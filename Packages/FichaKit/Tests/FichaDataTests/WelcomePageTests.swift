import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the Welcome page's state (ADR 0035, ADR 0041, ADR 0044, #467,
/// #597, #664): after its animation and what each answer does, it offers Ficha's decks, read from the repo's
/// `App/FichaDecks/` as the app reads them from its bundle, or a deck of
/// one's own; then How fast?; then whether Ficha opens at login, whose
/// answer adds the deck picked or makes the user's own; and after one of
/// Ficha's decks, Shall we begin? offers its first card, when a review now
/// brings it. They start at 9 in the morning in Buenos Aires, when active
/// hours start, on a new install, at Steady, in the real Ficha's first
/// launch, by hand, with the default settings, with engines in memory.
struct WelcomePageTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let settings = ReviewSettings.defaults

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Another Ficha adds Pinturas from the same file with Add Deck…'s
    // import, and saves Faster as `ficha pace faster` does, for the page's
    // engine to match. Shall we begin?'s Later then ends the page.
    @Test(
        "picking one of Ficha's decks on the Welcome page asks How fast? for it, and answering whether Ficha opens at login adds it through the engine's import of Ficha's deck files, at the pace chosen, with its emoji and description",
        .bug(id: 467), .bug(id: 597))
    func pickingOneOfFichasDecksAddsItAtThePaceChosen() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .pinturas)
        let pinturas = try await engine.readFichaDeck(.pinturas, at: shipped)
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try ficha.addFichaDeck(try await ficha.readFichaDeck(.pinturas, at: shipped))
        let old = try ficha.progressSettings()
        var faster = old
        faster.newCardsPerDay = Pace.faster.newCardsPerDay
        try ficha.saveProgressSettings(faster, changedFrom: old)
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)

        page.goOn()
        page.goOn()
        let offered = page.fichaDecks.map(\.deck)
        let couldGoOnFirst = page.canGoOn
        page.chooseFolder(FichaDeck.pinturas.folder)
        page.pickFichaDeck(.pinturas)
        let canGoOn = page.canGoOn
        page.goOn()
        let howFast = try #require(page.howFast)
        let stepOfHowFast = page.step
        let addedBeforeTheEnd = try engine.cards()
        page.chooseHowFastPace(.faster)
        page.goOn()
        let lastStep = page.step
        page.answer(.notNow)
        page.later()

        #expect(offered == FichaDeck.allCases)
        #expect(!couldGoOnFirst)
        #expect(canGoOn)
        #expect(stepOfHowFast == .howFast)
        #expect(howFast.subject == .fichaDeck(.pinturas))
        #expect(howFast.paces.map(\.pace) == [.chill, .steady, .faster])
        #expect(howFast.paces.allSatisfy { $0.finish != nil })
        #expect(addedBeforeTheEnd.isEmpty)
        #expect(lastStep == .openAtLogin)
        #expect(page.isOver)
        #expect(page.failure == nil)
        #expect(page.opening.isSetUp)
        #expect(try engine.cards().map(content(of:)) == ficha.cards().map(content(of:)))
        #expect(try engine.cards().count == pinturas.cardCount)
        let deck = try #require(try engine.decks().first { $0.name == FichaDeck.pinturas.name })
        #expect(deck.emoji == pinturas.emoji)
        #expect(deck.description == pinturas.description)
        #expect(pinturas.description != nil)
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
            firstLaunch(startsAtLogin: true), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)

        page.goOn()
        page.goOn()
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

    // The Cards window's New Deck… no longer asks How fast? (#662); the
    // Welcome page's deck of one's own still does, since the pace is first
    // chosen there. Three new cards a day are no pace, as a version of Ficha
    // before the pace could leave them.
    @Test(
        "the Welcome page still asks How fast? for a deck of the user's own, with the paces alone, at Steady while the user's new cards a day are no pace, before it makes the deck",
        .bug(id: 662))
    func theWelcomePageStillAsksHowFastForADeckOfOnesOwn() async throws {
        let old = try engine.progressSettings()
        var noPace = old
        noPace.newCardsPerDay = 3
        try engine.saveProgressSettings(noPace, changedFrom: old)
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)

        page.goOn()
        page.goOn()
        page.chooseOwnDeck(true)
        page.nameOwnDeck("Mis palabras")
        page.goOn()
        let step = page.step
        let howFast = try #require(page.howFast)

        #expect(step == .howFast)
        #expect(howFast.subject == .deck("Mis palabras"))
        #expect(howFast.line == .noCards)
        #expect(howFast.pace == .steady)
        #expect(howFast.paces.map(\.pace) == [.chill, .steady, .faster])
        #expect(!howFast.offersPutItFirst)
        #expect(try engine.decks().isEmpty)
    }

    // On a second Mac, the cards come from iCloud: Skip passes the page with
    // no deck and no pace, after one was picked and a pace chosen for it in
    // How fast?, and asks only whether Ficha opens at
    // login, or, when macOS already starts it then, ends the page.
    @Test(
        "Skip on the Welcome page's decks step goes straight to whether Ficha opens at login, and the page ends adding or making no deck and saving no pace",
        .bug(id: 467))
    func skipAddsNoDeckAndSavesNoPace() async throws {
        let paceBefore = try engine.progressSettings()
        var asking = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)
        var notAsking = engine.openWelcomePage(
            firstLaunch(startsAtLogin: true), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)

        asking.goOn()
        asking.goOn()
        asking.chooseFolder(FichaDeck.pinturas.folder)
        asking.pickFichaDeck(.pinturas)
        asking.goOn()
        asking.chooseHowFastPace(.faster)
        asking.goBack()
        asking.goBack()
        asking.skip()
        let stepAfterSkip = asking.step
        let overAfterSkip = asking.isOver
        asking.answer(.notNow)
        notAsking.goOn()
        notAsking.goOn()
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

    // Flores de Argentina is picked in the folder Flores; then the user
    // previews Flores de florería, which opens on its first flower, and
    // chooses its fifth.
    // Another Ficha adds Flores de florería, whose cards come in in its
    // file's order, for the cards chosen to match.
    @Test(
        "the Welcome page's Preview… opens on one of Ficha's decks with all its cards and its first card chosen, choosing another shows it whole, and Done closes it on the decks step with the pick as it was, adding nothing",
        .bug(id: 598), .bug(id: 640))
    func previewShowsADeckAndLeavesThePick() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .floresDeFloreria)
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try ficha.addFichaDeck(try await ficha.readFichaDeck(.floresDeFloreria, at: shipped))
        let firstFlower = try #require(try ficha.cards().first)
        let flower = try #require(try ficha.cards().dropFirst(4).first)
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeArgentina.folder)
        page.pickFichaDeck(.floresDeArgentina)

        page.previewFichaDeck(.floresDeFloreria)
        let opened = try #require(page.preview)
        page.choosePreviewCard(4)
        let chosen = try #require(page.preview)
        let pickWhileOpen = page.pick
        page.closePreview()
        let tileIDs = opened.tiles.map(\.id)

        #expect(opened.deck == .floresDeFloreria)
        #expect(tileIDs == Array(0..<30))
        #expect(opened.chosenIndex == 0)
        #expect(opened.chosenCard?.back == firstFlower.back)
        #expect(chosen.chosenIndex == 4)
        #expect(chosen.chosenCard?.front == flower.front)
        #expect(chosen.chosenCard?.back == flower.back)
        #expect(chosen.chosenCard?.frontImage == flower.frontImage)
        #expect(pickWhileOpen == .fichaDeck(.floresDeArgentina))
        #expect(page.preview == nil)
        #expect(page.step == .start)
        #expect(page.pick == .fichaDeck(.floresDeArgentina))
        #expect(page.howFast == nil)
        #expect(try engine.cards() == [])
    }

    // Pinturas is picked, and How fast? asks for it; back on the folder Arte
    // argentino, the page's engine adds Pinturas, then, in the folder
    // Flores, Flores de florería while its preview is open, as another
    // device's cards would come in, and the page reads Ficha's decks again
    // each time.
    @Test(
        "the Welcome page's Preview… opens only on the decks step, on a deck the page offers in the folder open, with its first card chosen, from which an arrow key moves, and the preview closes once the page no longer offers its deck",
        .bug(id: 598), .bug(id: 640), .bug(id: 651))
    func previewOpensOnTheDecksStepOnADeckOffered() async throws {
        let decks = try await fichaDecksInTheRepo()
        let pinturas = try #require(try decks[.pinturas]?.get())
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.pinturas.folder)
        page.pickFichaDeck(.pinturas)
        page.goOn()

        page.previewFichaDeck(.floresDeFloreria)
        let onHowFast = page.preview
        page.goBack()
        try engine.addFichaDeck(pinturas)
        page.offerFichaDecks(decks)
        page.previewFichaDeck(.pinturas)
        let onADeckNotOffered = page.preview
        page.previewFichaDeck(.floresDeFloreria)
        let onADeckOfAnotherFolder = page.preview
        page.goBack()
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.previewFichaDeck(.floresDeFloreria)
        let firstChosen = page.preview?.chosenIndex
        page.movePreviewChoice(.down, tilesPerRow: 3)
        let belowIt = page.preview?.chosenIndex
        try engine.addFichaDeck(flores)
        page.offerFichaDecks(decks)

        #expect(onHowFast == nil)
        #expect(onADeckNotOffered == nil)
        #expect(onADeckOfAnotherFolder == nil)
        #expect(firstChosen == 0)
        #expect(belowIt == 3)
        #expect(page.preview == nil)
        #expect(page.step == .start)
        #expect(page.pick == nil)
    }

    // Flores de Argentina is picked in the folder Flores, and Pick This
    // Deck acts with no preview open; then the user previews Flores de
    // florería, and Pick This Deck picks it.
    @Test(
        "the Welcome page's preview's Pick This Deck picks the deck it shows in place of the one picked, and closes it on the decks step, adding nothing, and with no preview open it changes nothing",
        .bug(id: 640))
    func pickThisDeckPicksThePreviewedDeck() async throws {
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeArgentina.folder)
        page.pickFichaDeck(.floresDeArgentina)
        page.pickPreviewedDeck()
        let pickWithNoPreview = page.pick
        let stepWithNoPreview = page.step
        page.previewFichaDeck(.floresDeFloreria)
        let opened = page.preview?.deck

        page.pickPreviewedDeck()

        #expect(pickWithNoPreview == .fichaDeck(.floresDeArgentina))
        #expect(stepWithNoPreview == .start)
        #expect(opened == .floresDeFloreria)
        #expect(page.pick == .fichaDeck(.floresDeFloreria))
        #expect(page.preview == nil)
        #expect(page.step == .start)
        #expect(page.canGoOn)
        #expect(page.howFast == nil)
        #expect(try engine.cards() == [])
    }

    // Flores de florería is picked, at the pace How fast? chose for it.
    @Test(
        "with one of Ficha's decks, the Welcome page's steps come in order: the animation, what each answer does, the decks, How fast?, Open at Login, and Shall we begin?, whose Later ends it",
        .bug(id: 597), .bug(id: 664))
    func withOneOfFichasDecksTheStepsEndInShallWeBegin() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)

        var steps = [page.step]
        page.goOn()
        steps.append(page.step)
        page.goOn()
        steps.append(page.step)
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.pickFichaDeck(.floresDeFloreria)
        page.goOn()
        steps.append(page.step)
        page.goOn()
        steps.append(page.step)
        page.answer(.notNow)
        steps.append(page.step)
        let overBeforeLater = page.isOver
        let answeredBeforeLater = page.opening.isSetUp
        let addedBeforeLater = try engine.cards().count
        page.later()

        #expect(steps == [.intro, .answers, .start, .howFast, .openAtLogin, .shallWeBegin])
        #expect(!overBeforeLater)
        #expect(answeredBeforeLater)
        #expect(addedBeforeLater == flores.cardCount)
        #expect(page.addedFichaDeck == .floresDeFloreria)
        #expect(page.isOver)
        #expect(!page.startsReviewNow)
        #expect(page.opensCardsWindow)
        #expect(page.deckToOpenOn == nil)
        #expect(page.failure == nil)
    }

    // macOS already starts this Ficha at login, so the page doesn't ask.
    @Test(
        "with one of Ficha's decks, when the Welcome page doesn't ask whether Ficha opens at login, How fast?'s Next adds the deck and goes on to Shall we begin?",
        .bug(id: 597))
    func withoutTheQuestionHowFastGoesOnToShallWeBegin() async throws {
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: true), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)

        var steps = [page.step]
        page.goOn()
        steps.append(page.step)
        page.goOn()
        steps.append(page.step)
        page.chooseFolder(FichaDeck.palabrasLindas.folder)
        page.pickFichaDeck(.palabrasLindas)
        page.goOn()
        steps.append(page.step)
        let howFastEndedThePage = page.howFastEndsThePage
        page.goOn()
        steps.append(page.step)

        #expect(steps == [.intro, .answers, .start, .howFast, .shallWeBegin])
        #expect(!howFastEndedThePage)
        #expect(!page.isOver)
        #expect(page.opening.isSetUp)
        #expect(page.addedFichaDeck == .palabrasLindas)
        #expect(try engine.decks().map(\.name) == [FichaDeck.palabrasLindas.name])
        #expect(page.failure == nil)
    }

    // One page makes a deck of the user's own, and another passes the decks
    // with Skip, each asking whether Ficha opens at login or not.
    @Test(
        "with Make my own deck or Skip, the Welcome page passes its animation and ends with no Shall we begin?",
        .bug(id: 597), arguments: [false, true])
    func ownDeckOrSkipEndsWithoutShallWeBegin(startsAtLogin: Bool) async throws {
        let decks = try await fichaDecksInTheRepo()
        var own = engine.openWelcomePage(
            firstLaunch(startsAtLogin: startsAtLogin), fichaDecks: decks, settings: settings)
        var skipping = engine.openWelcomePage(
            firstLaunch(startsAtLogin: startsAtLogin), fichaDecks: decks, settings: settings)

        var ownSteps = [own.step]
        own.goOn()
        ownSteps.append(own.step)
        own.goOn()
        ownSteps.append(own.step)
        own.chooseOwnDeck(true)
        own.nameOwnDeck("Mis palabras")
        let decksStepEndedThePage = own.howFastEndsThePage
        own.goOn()
        ownSteps.append(own.step)
        let howFastEndedThePage = own.howFastEndsThePage
        own.goOn()
        ownSteps.append(own.step)
        own.answer(.notNow)
        var skipSteps = [skipping.step]
        skipping.goOn()
        skipSteps.append(skipping.step)
        skipping.goOn()
        skipSteps.append(skipping.step)
        skipping.skip()
        skipSteps.append(skipping.step)
        skipping.answer(.notNow)

        #expect(ownSteps == [.intro, .answers, .start, .howFast, .openAtLogin])
        #expect(!decksStepEndedThePage)
        #expect(howFastEndedThePage == startsAtLogin)
        #expect(own.isOver)
        #expect(own.step != .shallWeBegin)
        #expect(own.addedFichaDeck == nil)
        #expect(!own.startsReviewNow)
        #expect(own.deckToOpenOn == "Mis palabras")
        #expect(skipSteps == [.intro, .answers, .start, .openAtLogin])
        #expect(skipping.isOver)
        #expect(skipping.step != .shallWeBegin)
        #expect(skipping.addedFichaDeck == nil)
        #expect(!skipping.startsReviewNow)
        #expect(skipping.deckToOpenOn == nil)
    }

    // Flores de florería is picked on two pages, the second on an engine
    // of its own, so that it offers the deck too. On the first, Show Me a
    // Card and Later are pressed while the page asks whether Ficha opens at
    // login, and then, on Shall we begin?, Show Me a Card and Next; on the
    // second, Later and then Show Me a Card.
    @Test(
        "Shall we begin?'s buttons act there alone: Show Me a Card and Later do nothing on an earlier step, Next nothing on Shall we begin?, and Show Me a Card nothing once Later ended the page",
        .bug(id: 597))
    func shallWeBeginsButtonsActThereAlone() async throws {
        let decks = try await fichaDecksInTheRepo()
        let another = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        var page = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        var endedByLater = another.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.pickFichaDeck(.floresDeFloreria)
        page.goOn()
        page.goOn()
        endedByLater.goOn()
        endedByLater.goOn()
        endedByLater.chooseFolder(FichaDeck.floresDeFloreria.folder)
        endedByLater.pickFichaDeck(.floresDeFloreria)
        endedByLater.goOn()
        endedByLater.goOn()
        endedByLater.answer(.notNow)
        let laterStep = endedByLater.step

        page.showMeACard()
        page.later()
        let stepAfterEarlyPresses = page.step
        let overAfterEarlyPresses = page.isOver
        let reviewingAfterEarlyPresses = page.startsReviewNow
        page.answer(.notNow)
        let stepAfterTheAnswer = page.step
        page.showMeACard()
        page.goOn()
        endedByLater.later()
        endedByLater.showMeACard()

        #expect(stepAfterEarlyPresses == .openAtLogin)
        #expect(!overAfterEarlyPresses)
        #expect(!reviewingAfterEarlyPresses)
        #expect(stepAfterTheAnswer == .shallWeBegin)
        #expect(page.step == .shallWeBegin)
        #expect(page.isOver)
        #expect(page.startsReviewNow)
        #expect(!page.opensCardsWindow)
        #expect(laterStep == .shallWeBegin)
        #expect(endedByLater.isOver)
        #expect(!endedByLater.startsReviewNow)
        #expect(endedByLater.opensCardsWindow)
    }

    // Another Ficha adds Flores de florería, whose cards come in in its
    // file's order, for its first card to match by its back, which names its
    // flower: each of the deck's fronts is a photo with the same question
    // under it, "¿Qué flor es?". The app then opens the review panel on
    // review now, with its settings and the pace the page saved.
    @Test(
        "Show Me a Card ends the Welcome page for a review now, which brings the first new card of the deck added, in its file's order",
        .bug(id: 597))
    func showMeACardStartsAReviewNowOnTheDecksFirstCard() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .floresDeFloreria)
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try ficha.addFichaDeck(try await ficha.readFichaDeck(.floresDeFloreria, at: shipped))
        let firstOfTheFile = try #require(try ficha.cards().first)
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.pickFichaDeck(.floresDeFloreria)
        page.goOn()
        page.goOn()
        page.answer(.openAtLogin)
        let stepBefore = page.step

        page.showMeACard()
        var reviewSettings = settings
        reviewSettings.progress = try engine.progressSettings()
        let brought = try engine.reviewNow(reviewSettings, startingWith: page.firstCard)

        let first = try #require(try engine.cards().first { $0.back == firstOfTheFile.back })
        #expect(stepBefore == .shallWeBegin)
        #expect(page.firstCard == CardWay(cardID: first.id, way: .frontFirst))
        #expect(page.isOver)
        #expect(page.startsReviewNow)
        #expect(!page.opensCardsWindow)
        #expect(page.deckToOpenOn == nil)
        #expect(page.opening.turnsOnStartAtLogin)
        #expect(page.failure == nil)
        #expect(brought == [.new(first)])
    }

    // Serendipia, a card of the user's own in Default, met at 9:00, is due
    // at 10:00, and ubuntu, beside it, is still new, so Default goes first in
    // the queue new cards come from until Put it first puts Flores de
    // florería ahead of it. Another Ficha adds Flores de florería's file,
    // whose cards come in in its order, for its first card to match by its
    // back, which names its flower, since every front is a photo with the
    // same question.
    @Test(
        "with a card of another deck due, and Flores de florería put first, Shall we begin? follows, and Show Me a Card's review now brings the deck's first new card before the due one",
        .bug(id: 597))
    func showMeACardBringsTheDecksFirstCardBeforeTheDueOnes() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .floresDeFloreria)
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try ficha.addFichaDeck(try await ficha.readFichaDeck(.floresDeFloreria, at: shipped))
        let firstOfTheFile = try #require(try ficha.cards().first)
        let serendipia = try newCard("serendipia", in: engine)
        try newCard("ubuntu", in: engine)
        try engine.meet(serendipia)
        time.advance(by: hours(1))
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.pickFichaDeck(.floresDeFloreria)
        page.goOn()
        let offeredToPutItFirst = page.howFast?.offersPutItFirst ?? false
        page.putHowFastFirst(true)
        page.goOn()
        page.answer(.openAtLogin)
        let stepAfterTheAnswer = page.step

        page.showMeACard()
        var reviewSettings = settings
        reviewSettings.progress = try engine.progressSettings()
        let startingWithIt = try engine.reviewNow(reviewSettings, startingWith: page.firstCard).map { $0.card.id }
        let inTheirOrder = try engine.reviewNow(reviewSettings).map { $0.card.id }

        let first = try #require(try engine.cards().first { $0.back == firstOfTheFile.back })
        #expect(offeredToPutItFirst)
        #expect(stepAfterTheAnswer == .shallWeBegin)
        #expect(page.firstCard == CardWay(cardID: first.id, way: .frontFirst))
        #expect(page.isOver)
        #expect(page.startsReviewNow)
        #expect(startingWithIt == [first.id, serendipia.id])
        #expect(inTheirOrder == [serendipia.id, first.id])
    }

    // Ubuntu, a card of the user's own in Default, came in a minute before
    // the page opened, and is still new, so Default goes first in the queue
    // new cards come from, as on a Mac whose cards came from another device.
    @Test(
        "with another deck's new cards first in the queue and Put it first unticked, the Welcome page adds one of Ficha's decks and ends with no Shall we begin?, since a review now brings none of its cards",
        .bug(id: 597))
    func anotherDeckFirstInTheQueueEndsWithoutShallWeBegin() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        try newCard("ubuntu", in: engine)
        time.advance(by: minutes(1))
        var page = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.pickFichaDeck(.floresDeFloreria)
        page.goOn()
        let offeredToPutItFirst = page.howFast?.offersPutItFirst ?? false
        page.goOn()
        page.answer(.notNow)

        #expect(offeredToPutItFirst)
        #expect(page.isOver)
        #expect(page.step == .openAtLogin)
        #expect(page.addedFichaDeck == .floresDeFloreria)
        #expect(page.firstCard == nil)
        #expect(!page.startsReviewNow)
        #expect(page.opensCardsWindow)
        #expect(page.deckToOpenOn == nil)
        #expect(page.opening.isSetUp)
        #expect(page.failure == nil)
        #expect(try engine.cards().count == flores.cardCount + 1)
    }

    // Ubuntu and petricor, cards of the user's own, were met at 9:00, the
    // day's two new cards at Steady, as on another device; macOS already
    // starts this Ficha at login, so How fast?'s Next adds the deck.
    @Test(
        "with today's new cards already met, the Welcome page adds one of Ficha's decks and ends with no Shall we begin?, since a review now brings none of its cards",
        .bug(id: 597))
    func todaysNewCardsMetEndsWithoutShallWeBegin() async throws {
        let decks = try await fichaDecksInTheRepo()
        let palabras = try #require(try decks[.palabrasLindas]?.get())
        for front in ["ubuntu", "petricor"] {
            try engine.meet(try newCard(front, in: engine))
        }
        var page = engine.openWelcomePage(firstLaunch(startsAtLogin: true), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.palabrasLindas.folder)
        page.pickFichaDeck(.palabrasLindas)
        page.goOn()
        page.goOn()

        #expect(page.isOver)
        #expect(page.step == .openAtLogin)
        #expect(page.addedFichaDeck == .palabrasLindas)
        #expect(page.firstCard == nil)
        #expect(!page.startsReviewNow)
        #expect(page.opensCardsWindow)
        #expect(page.opening.isSetUp)
        #expect(page.failure == nil)
        #expect(try engine.cards().count == palabras.cardCount + 2)
    }

    // The first page opens on a new install, with every one of Ficha's
    // decks to offer; then the page's engine adds them all, as another
    // device's cards would come in, and a second page opens on it.
    @Test(
        "the Welcome page's decks step says the decks come with Ficha while it offers one of them, and not when it offers none",
        .bug(id: 638))
    func theDecksStepSaysTheDecksComeWithFichaWhileItOffersOne() async throws {
        let decks = try await fichaDecksInTheRepo()
        var offering = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        offering.goOn()
        offering.goOn()
        for deck in FichaDeck.allCases {
            try engine.addFichaDeck(try #require(try decks[deck]?.get()))
        }
        var offeringNone = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        offeringNone.goOn()
        offeringNone.goOn()

        #expect(offering.fichaDecks.map(\.deck) == FichaDeck.allCases)
        #expect(offering.saysDecksComeWithFicha)
        #expect(offeringNone.fichaDecks.isEmpty)
        #expect(!offeringNone.saysDecksComeWithFicha)
    }

    // Flores de florería is picked and its preview open when its cards
    // come into the page's engine, as iCloud would bring them from another
    // Mac where the user added it.
    @Test(
        "once the cards of a deck the Welcome page offers become the user's while it's open, the page offers it no more, picks nothing, closes its preview, and names it as one they already have",
        .bug(id: 641))
    func aDeckWhoseCardsBecameTheUsersLeavesThePage() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.pickFichaDeck(.floresDeFloreria)
        page.previewFichaDeck(.floresDeFloreria)
        try engine.addFichaDeck(flores)

        page.cardsChanged()

        #expect(page.fichaDecks.map(\.deck) == FichaDeck.allCases.filter { $0 != .floresDeFloreria })
        #expect(page.pick == nil)
        #expect(page.preview == nil)
        #expect(page.alreadyYours == [.floresDeFloreria])
        #expect(page.step == .start)
        #expect(page.failure == nil)
    }

    // Flores de florería's cards come into the page's engine while the
    // page is on its animation, as iCloud would bring them; then Next goes
    // on to what each answer does, and Next again to the decks.
    @Test(
        "once the cards of a deck the Welcome page offers become the user's while it's on its animation, its decks step offers it no more and names it",
        .bug(id: 641))
    func aDeckWhoseCardsBecameTheUsersOnTheAnimationLeavesTheDecks() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        try engine.addFichaDeck(flores)

        page.cardsChanged()
        page.goOn()
        page.goOn()

        #expect(page.step == .start)
        #expect(page.fichaDecks.map(\.deck) == FichaDeck.allCases.filter { $0 != .floresDeFloreria })
        #expect(page.alreadyYours == [.floresDeFloreria])
        #expect(page.failure == nil)
    }

    // On the decks step, Flores de florería's cards come in alone; then
    // Palabras lindas' and Pinturas' together; then a change that
    // brings none of Ficha's decks; then Pinturas' cards are all
    // deleted, as on the other device.
    @Test(
        "the decks the Welcome page names as already the user's are in Ficha's order, each once, whatever order their cards came in, and one whose cards are all deleted is offered again and named no more",
        .bug(id: 641))
    func theDecksAlreadyTheUsersAreNamedInOrderEachOnce() async throws {
        let decks = try await fichaDecksInTheRepo()
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()

        try engine.addFichaDeck(try #require(try decks[.floresDeFloreria]?.get()))
        page.cardsChanged()
        let namedFirst = page.alreadyYours
        try engine.addFichaDeck(try #require(try decks[.palabrasLindas]?.get()))
        try engine.addFichaDeck(try #require(try decks[.pinturas]?.get()))
        page.cardsChanged()
        let namedThen = page.alreadyYours
        let offeredThen = page.fichaDecks.map(\.deck)
        page.cardsChanged()
        let namedAfterNothingCame = page.alreadyYours
        try engine.deleteDeck(FichaDeck.pinturas.name)
        page.cardsChanged()
        let offeredLast = page.fichaDecks.map(\.deck)

        #expect(namedFirst == [.floresDeFloreria])
        #expect(namedThen == [.floresDeFloreria, .pinturas, .palabrasLindas])
        #expect(offeredThen == [.floresDeArgentina, .floresDelMundo, .esculturas, .lunfardo, .originarias])
        #expect(namedAfterNothingCame == [.floresDeFloreria, .pinturas, .palabrasLindas])
        #expect(offeredLast == [.floresDeArgentina, .floresDelMundo, .pinturas, .esculturas, .lunfardo, .originarias])
        #expect(page.alreadyYours == [.floresDeFloreria, .palabrasLindas])
        #expect(page.failure == nil)
    }

    // In the folder Flores, Flores de Argentina is picked and Flores del
    // mundo's preview open, on its first card, when a change brings none of
    // Ficha's decks, then when Flores de florería's cards come in.
    @Test(
        "a change to the user's cards that leaves a deck the Welcome page offers keeps another deck's pick and preview as they were, and one that brings none of its decks changes nothing",
        .bug(id: 641))
    func aDeckArrivingLeavesAnotherDecksPickAndPreview() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeArgentina.folder)
        page.pickFichaDeck(.floresDeArgentina)
        page.previewFichaDeck(.floresDelMundo)
        let opened = try #require(page.preview)

        page.cardsChanged()
        let pickAfterNothingCame = page.pick
        let previewAfterNothingCame = page.preview
        let offeredAfterNothingCame = page.fichaDecks.map(\.deck)
        let namedAfterNothingCame = page.alreadyYours
        try engine.addFichaDeck(flores)
        page.cardsChanged()

        #expect(pickAfterNothingCame == .fichaDeck(.floresDeArgentina))
        #expect(previewAfterNothingCame == opened)
        #expect(offeredAfterNothingCame == FichaDeck.allCases)
        #expect(namedAfterNothingCame.isEmpty)
        #expect(page.pick == .fichaDeck(.floresDeArgentina))
        #expect(page.preview == opened)
        #expect(page.fichaDecks.map(\.deck) == FichaDeck.allCases.filter { $0 != .floresDeFloreria })
        #expect(page.alreadyYours == [.floresDeFloreria])
        #expect(page.failure == nil)
    }

    // Flores de florería is picked and Next went on to How fast? when
    // its cards come into the page's engine, as iCloud would bring them from
    // another Mac where the user added it; then Back goes back to the decks.
    @Test(
        "once the Welcome page is on How fast?, the cards of the deck picked becoming the user's leave How fast?, the pick and the decks it offers as they were, and Back to the decks offers it no more, picks nothing, and names it as one they already have",
        .bug(id: 641))
    func aDeckWhoseCardsBecameTheUsersOnHowFastLeavesThePageOnceBack() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder(FichaDeck.floresDeFloreria.folder)
        page.pickFichaDeck(.floresDeFloreria)
        page.goOn()
        let asked = try #require(page.howFast)
        try engine.addFichaDeck(flores)

        page.cardsChanged()
        let stepThen = page.step
        let howFastThen = page.howFast
        let pickThen = page.pick
        let offeredThen = page.fichaDecks.map(\.deck)
        let alreadyYoursThen = page.alreadyYours
        page.goBack()

        #expect(stepThen == .howFast)
        #expect(howFastThen == asked)
        #expect(pickThen == .fichaDeck(.floresDeFloreria))
        #expect(offeredThen == FichaDeck.allCases)
        #expect(alreadyYoursThen.isEmpty)
        #expect(page.step == .start)
        #expect(page.fichaDecks.map(\.deck) == FichaDeck.allCases.filter { $0 != .floresDeFloreria })
        #expect(page.pick == nil)
        #expect(page.alreadyYours == [.floresDeFloreria])
        #expect(page.failure == nil)
    }

    // Pinturas, Esculturas and Flores de florería are the user's before the
    // page opens, as another device brought them; then a second page opens
    // on an engine with every deck added.
    @Test(
        "the Welcome page's decks step offers first the folders of Ficha's decks the user hasn't added, in Ficha's order, each with its decks' emoji and how many of its decks and cards aren't added, and no folder whose decks the user all has",
        .bug(id: 651))
    func theDecksStepOffersTheFoldersFirst() async throws {
        let decks = try await fichaDecksInTheRepo()
        func file(_ deck: FichaDeck) throws -> FichaDeckFile {
            try #require(try decks[deck]?.get())
        }
        let argentina = try file(.floresDeArgentina)
        let delMundo = try file(.floresDelMundo)
        var all = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        all.goOn()
        all.goOn()
        let offeredAll = all.folders
        for deck in [FichaDeck.pinturas, .esculturas, .floresDeFloreria] {
            try engine.addFichaDeck(try file(deck))
        }
        var some = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        some.goOn()
        some.goOn()
        for deck in FichaDeck.allCases where ![.pinturas, .esculturas, .floresDeFloreria].contains(deck) {
            try engine.addFichaDeck(try file(deck))
        }
        var none = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        none.goOn()
        none.goOn()

        #expect(offeredAll.map(\.name) == ["Flores", "Arte argentino", "Palabras"])
        #expect(
            offeredAll.map { $0.decks.map(\.deck) } == [
                [.floresDeArgentina, .floresDeFloreria, .floresDelMundo], [.pinturas, .esculturas],
                [.palabrasLindas, .lunfardo, .originarias],
            ])
        let flores = try #require(offeredAll.first)
        #expect(flores.emojis == flores.decks.compactMap(\.emoji))
        #expect(flores.emojis.count == 3)
        #expect(flores.cardCount == flores.decks.map(\.cardCount).reduce(0, +))
        #expect(flores.cardCount > 0)
        #expect(some.folders.map(\.name) == ["Flores", "Palabras"])
        #expect(some.folders.first?.decks.map(\.deck) == [.floresDeArgentina, .floresDelMundo])
        #expect(some.folders.first?.emojis == [argentina, delMundo].compactMap(\.emoji))
        #expect(some.folders.first?.cardCount == argentina.cardCount + delMundo.cardCount)
        #expect(some.openFolder == nil)
        #expect(none.folders.isEmpty)
        #expect(!none.saysDecksComeWithFicha)
    }

    // The user opens the folder Flores, tries a deck of Palabras, Make my
    // own deck and Skip there, picks Flores del mundo, tries the folder
    // Palabras, goes Back, and picks Make my own deck with the folders,
    // where Back does nothing.
    @Test(
        "choosing a folder on the Welcome page shows its decks not added, in order, a deck is picked only from the folder open, Next is off until one is, another folder opens only from the folders, Back returns to them with no pick and does nothing there, and Skip and Make my own deck stay with the folders",
        .bug(id: 651))
    func choosingAFolderShowsItsDecksAndBackReturnsToTheFolders() async throws {
        let decks = try await fichaDecksInTheRepo()
        try engine.addFichaDeck(try #require(try decks[.floresDeFloreria]?.get()))
        var page = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseOwnDeck(true)
        page.nameOwnDeck("Mis palabras")

        page.chooseFolder("Flores")
        let open = page.openFolder
        let shown = page.folder?.decks.map(\.deck)
        let ownPickDropped = page.pick
        let couldGoOnFirst = page.canGoOn
        page.pickFichaDeck(.palabrasLindas)
        let pickOfAnotherFolder = page.pick
        page.chooseOwnDeck(true)
        let ownInAFolder = page.pick
        page.skip()
        let stepAfterSkipInAFolder = page.step
        page.pickFichaDeck(.floresDelMundo)
        let picked = page.pick
        let canGoOn = page.canGoOn
        page.chooseFolder("Palabras")
        let openAfterAnotherFolder = page.openFolder
        let pickAfterAnotherFolder = page.pick
        page.goBack()
        let openAfterBack = page.openFolder
        let folderAfterBack = page.folder
        let pickAfterBack = page.pick
        let stepAfterBack = page.step
        page.chooseFolder("Esculturas")
        let openOnANameNotAFolder = page.openFolder
        page.chooseOwnDeck(true)
        page.goBack()

        #expect(open == "Flores")
        #expect(shown == [.floresDeArgentina, .floresDelMundo])
        #expect(ownPickDropped == nil)
        #expect(!couldGoOnFirst)
        #expect(pickOfAnotherFolder == nil)
        #expect(ownInAFolder == nil)
        #expect(stepAfterSkipInAFolder == .start)
        #expect(picked == .fichaDeck(.floresDelMundo))
        #expect(canGoOn)
        #expect(openAfterAnotherFolder == "Flores")
        #expect(pickAfterAnotherFolder == .fichaDeck(.floresDelMundo))
        #expect(openAfterBack == nil)
        #expect(folderAfterBack == nil)
        #expect(pickAfterBack == nil)
        #expect(stepAfterBack == .start)
        #expect(openOnANameNotAFolder == nil)
        #expect(page.pick == .ownDeck)
        #expect(page.ownDeckName == "Mis palabras")
        #expect(page.canGoOn)
    }

    // A folder's tile is pressed on the animation first. In the folder
    // Palabras, Lunfardo is picked; the user previews Originarias, presses
    // Back in it, and closes it with Done, then picks it with Pick This
    // Deck; How fast? asks for it, and Back returns.
    @Test(
        "on the Welcome page, the preview's Done and Pick This Deck, and How fast?'s Back, return to the folder's decks, the pick kept, Back does nothing while the preview is open, and a folder opens only on the decks step",
        .bug(id: 651))
    func previewAndHowFastReturnToTheFoldersDecks() async throws {
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)
        page.chooseFolder("Palabras")
        let openOnTheAnimation = page.openFolder
        page.goOn()
        page.goOn()
        page.chooseFolder("Palabras")
        page.pickFichaDeck(.lunfardo)

        page.previewFichaDeck(.originarias)
        let previewing = page.preview?.deck
        page.goBack()
        let previewAfterBack = page.preview?.deck
        let openAfterBackInThePreview = page.openFolder
        page.closePreview()
        let openAfterDone = page.openFolder
        let pickAfterDone = page.pick
        page.previewFichaDeck(.originarias)
        page.pickPreviewedDeck()
        let openAfterPick = page.openFolder
        let pickAfterPick = page.pick
        page.goOn()
        let stepOfHowFast = page.step
        page.goBack()

        #expect(openOnTheAnimation == nil)
        #expect(previewing == .originarias)
        #expect(previewAfterBack == .originarias)
        #expect(openAfterBackInThePreview == "Palabras")
        #expect(openAfterDone == "Palabras")
        #expect(pickAfterDone == .fichaDeck(.lunfardo))
        #expect(openAfterPick == "Palabras")
        #expect(pickAfterPick == .fichaDeck(.originarias))
        #expect(stepOfHowFast == .howFast)
        #expect(page.step == .start)
        #expect(page.openFolder == "Palabras")
        #expect(page.folder?.decks.map(\.deck) == [.palabrasLindas, .lunfardo, .originarias])
        #expect(page.pick == .fichaDeck(.originarias))
        #expect(page.canGoOn)
    }

    // In the folder Arte argentino, Pinturas is picked when its cards come
    // into the page's engine, as iCloud would bring them; then Esculturas',
    // the folder's last deck; then Flores de florería's, with the folders
    // shown.
    @Test(
        "on the Welcome page, a deck that became the user's leaves its folder, which names it, and a folder with none after that returns the page to the folders, which name the deck",
        .bug(id: 651))
    func aDeckThatBecameTheUsersLeavesItsFolder() async throws {
        let decks = try await fichaDecksInTheRepo()
        var page = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder("Arte argentino")
        page.pickFichaDeck(.pinturas)

        try engine.addFichaDeck(try #require(try decks[.pinturas]?.get()))
        page.cardsChanged()
        let openThen = page.openFolder
        let shownThen = page.folder?.decks.map(\.deck)
        let pickThen = page.pick
        let namedThen = page.namedAlreadyYours
        try engine.addFichaDeck(try #require(try decks[.esculturas]?.get()))
        page.cardsChanged()
        let openAfterTheLast = page.openFolder
        let foldersAfterTheLast = page.folders.map(\.name)
        let namedAfterTheLast = page.namedAlreadyYours
        page.chooseFolder("Flores")
        let namedInFlores = page.namedAlreadyYours
        try engine.addFichaDeck(try #require(try decks[.floresDeFloreria]?.get()))
        page.cardsChanged()

        #expect(openThen == "Arte argentino")
        #expect(shownThen == [.esculturas])
        #expect(pickThen == nil)
        #expect(namedThen == [.pinturas])
        #expect(openAfterTheLast == nil)
        #expect(foldersAfterTheLast == ["Flores", "Palabras"])
        #expect(namedAfterTheLast == [.pinturas, .esculturas])
        #expect(namedInFlores.isEmpty)
        #expect(page.openFolder == "Flores")
        #expect(page.namedAlreadyYours == [.floresDeFloreria])
        #expect(page.alreadyYours == [.floresDeFloreria, .pinturas, .esculturas])
        #expect(page.step == .start)
        #expect(page.failure == nil)
    }

    // The user opens the folder Flores, picks Flores de Argentina, and
    // answers Not Now; Show Me a Card ends the page.
    @Test(
        "after one of Ficha's decks, picked in its folder on the Welcome page, the page's end adds it, and Shall we begin?'s Show Me a Card brings its first new card",
        .bug(id: 651))
    func aDeckPickedInItsFolderEndsWithItsFirstCard() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeArgentina]?.get())
        var page = engine.openWelcomePage(firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        page.goOn()
        page.chooseFolder("Flores")
        let shown = page.folder?.decks.map(\.deck)
        page.pickFichaDeck(.floresDeArgentina)
        page.goOn()
        page.goOn()
        page.answer(.notNow)
        let first = try #require(page.firstCard)

        page.showMeACard()

        #expect(shown == [.floresDeArgentina, .floresDeFloreria, .floresDelMundo])
        #expect(page.addedFichaDeck == .floresDeArgentina)
        #expect(try engine.cards().count == flores.cardCount)
        let card = try #require(try engine.cards().first { $0.id == first.cardID })
        #expect(card.deck == FichaDeck.floresDeArgentina.name)
        #expect(page.isOver)
        #expect(page.startsReviewNow)
        #expect(!page.opensCardsWindow)
        #expect(page.failure == nil)
    }

    @Test(
        "the Welcome page's second step shows what each answer does, with the spans the scheduler gives a new card at a new install's settings, each rounded to its word",
        .bug(id: 664))
    func theAnswersStepShowsTheSchedulersSpans() async throws {
        let page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)
        let spans = try Scheduler.newInstall.spans(ofANewCardAnswered: [.good, .good, .good, .again])

        let answers = try #require(page.answers)

        #expect(answers.hops.map(\.button) == [.gotIt, .gotIt, .gotIt, .forgot])
        #expect(answers.hops.map(\.line) == [.gotIt, .gotItAgain, .andAgain, .forgot])
        #expect(answers.hops.map(\.span) == spans)
        #expect(answers.hops.map(\.words) == spans.map(RoundedSpan.init))
        // The stops, after now, are the spans' words, shortest first: an
        // hour, 4 hours, then the graduated days.
        #expect(answers.stops == [spans[3], spans[0], spans[1], spans[2]].map(RoundedSpan.init))
        #expect(answers.hops.map(\.stop) == [2, 3, 4, 1])
        #expect(answers.hops.allSatisfy { answers.stops[$0.stop - 1] == $0.words })
    }

    @Test(
        "the Welcome page's steps go from its animation to what each answer does, then to the decks, with Back from the new step to the animation",
        .bug(id: 664))
    func theAnswersStepComesSecondWithNextAndBack() async throws {
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: try await fichaDecksInTheRepo(), settings: settings)

        var steps = [page.step]
        page.goBack()
        let stepAfterBackOnTheAnimation = page.step
        page.goOn()
        steps.append(page.step)
        page.goBack()
        let stepAfterBack = page.step
        page.goOn()
        page.goOn()
        steps.append(page.step)

        #expect(steps == [.intro, .answers, .start])
        #expect(stepAfterBackOnTheAnimation == .intro)
        #expect(stepAfterBack == .intro)
    }

    // Flores de florería's cards come into the page's engine while the
    // page is on what each answer does, as iCloud would bring them; then
    // Next goes on to the decks.
    @Test(
        "once the cards of a deck the Welcome page offers become the user's while it's on what each answer does, its decks step offers it no more and names it",
        .bug(id: 664))
    func aDeckWhoseCardsBecameTheUsersOnTheAnswersLeavesTheDecks() async throws {
        let decks = try await fichaDecksInTheRepo()
        let flores = try #require(try decks[.floresDeFloreria]?.get())
        var page = engine.openWelcomePage(
            firstLaunch(startsAtLogin: false), fichaDecks: decks, settings: settings)
        page.goOn()
        let stepWhenTheCardsCame = page.step
        try engine.addFichaDeck(flores)

        page.cardsChanged()
        let offeredOnTheAnswers = page.fichaDecks.map(\.deck)
        page.goOn()

        #expect(stepWhenTheCardsCame == .answers)
        #expect(offeredOnTheAnswers == FichaDeck.allCases.filter { $0 != .floresDeFloreria })
        #expect(page.step == .start)
        #expect(page.alreadyYours == [.floresDeFloreria])
        #expect(page.failure == nil)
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
