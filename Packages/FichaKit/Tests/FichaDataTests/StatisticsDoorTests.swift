import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the ways into Statistics and out of it, in the Cards window's
/// state (ADR 0062): the bar's one button, which reads Statistics in the
/// Cards view and Cards in the Statistics view, All Decks' bar, ⌘1 and ⌘2,
/// the menu bar's request and the menus' item, with no switch in the
/// toolbar (#698); and the bar's name, a path whose parts lead up a level
/// (#699). Against an engine in memory, on the morning of Wednesday,
/// October 28, 2026, in Buenos Aires.
struct StatisticsDoorTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 28, in: calendar))
        engine = try Engine(location: .inMemory, time: time, calendar: calendar)
    }

    /// The Cards window as it opens, with the cards read.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
    }

    /// Ciencias::Naturales and Ciencias::Física in the folder Ciencias,
    /// Historia in none, and Idiomas::Español::Rioplatense, whose name past
    /// its folder holds a level of its own, a card each.
    private func makeDecks() throws {
        try newCardInDeck("Ceibo", deck: "Ciencias::Naturales", in: engine)
        try newCardInDeck("Gravedad", deck: "Ciencias::Física", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("che", deck: "Idiomas::Español::Rioplatense", in: engine)
    }

    @Test(
        "the toolbar offers no switch: New Card and the search field in the Cards view, nothing in Statistics",
        .bug(id: 698))
    func theToolbarHasNoSwitch() throws {
        try makeDecks()
        var window = openWindow()
        let inCards = window.toolbarItems

        window.show(.statistics)

        #expect(inCards == [.newCard, .search])
        #expect(window.toolbarItems.isEmpty)
    }

    @Test(
        "the bar's button reads Statistics in the Cards view and Cards in the Statistics view, for a deck and for a folder, and pressed there shows the Cards view on it",
        .bug(id: 698))
    func theBarsButtonLeadsToTheOtherView() throws {
        try makeDecks()
        var window = openWindow()
        window.choose(.cards(.deck("Historia")))
        let deckInCards = window.barButton

        window.pressBarButton()
        let deckInStatistics = (window.view, window.sidebarItem, window.statistics.picked, window.barButton)
        window.pressBarButton()
        let deckBack = (window.view, window.sidebarItem)
        window.choose(.cards(.folder("Ciencias")))
        let folderInCards = window.barButton
        window.pressBarButton()
        let folderInStatistics = (window.view, window.statistics.picked, window.barButton)
        window.pressBarButton()

        #expect(deckInCards == .statistics)
        #expect(deckInStatistics.0 == .statistics)
        #expect(deckInStatistics.1 == .cards(.deck("Historia")))
        #expect(deckInStatistics.2 == .deck("Historia"))
        #expect(deckInStatistics.3 == .cards)
        #expect(deckBack.0 == .cards)
        #expect(deckBack.1 == .cards(.deck("Historia")))
        #expect(folderInCards == .statistics)
        #expect(folderInStatistics.0 == .statistics)
        #expect(folderInStatistics.1 == .folder("Ciencias"))
        #expect(folderInStatistics.2 == .cards)
        #expect(window.view == .cards)
        #expect(window.sidebarItem == .cards(.folder("Ciencias")))
    }

    @Test(
        "All Decks has a bar in the Statistics view, whose button returns to what was chosen before it, or to nothing when nothing was",
        .bug(id: 698))
    func allDecksHasABarThatLeadsBack() throws {
        try makeDecks()
        var fromADeck = openWindow()
        fromADeck.choose(.cards(.deck("Historia")))
        let inCards = fromADeck.showsAllDecksBar
        fromADeck.pressBarButton()
        let onTheDeck = fromADeck.showsAllDecksBar
        fromADeck.choose(.allDecks)
        let onAllDecks = (fromADeck.showsAllDecksBar, fromADeck.barButton)
        fromADeck.pressBarButton()
        let empty = try Engine(location: .inMemory, time: time, calendar: calendar)
        var fromNothing = empty.openCardsWindow(with: scheduler)
        fromNothing.read(with: scheduler)
        fromNothing.show(.statistics)
        let onAllDecksFromNothing = (fromNothing.sidebarItem, fromNothing.showsAllDecksBar)
        fromNothing.pressBarButton()

        #expect(!inCards)
        #expect(!onTheDeck)
        #expect(onAllDecks.0)
        #expect(onAllDecks.1 == .cards)
        #expect(fromADeck.view == .cards)
        #expect(fromADeck.sidebarItem == .cards(.deck("Historia")))
        #expect(onAllDecksFromNothing.0 == .allDecks)
        #expect(onAllDecksFromNothing.1)
        #expect(fromNothing.view == .cards)
        #expect(fromNothing.sidebarItem == nil)
        #expect(!fromNothing.showsAllDecksBar)
    }

    @Test(
        "⌘1 and ⌘2 turn the view while nothing is edited, ⌘2 from nothing chosen choosing All Decks",
        .bug(id: 698))
    func theKeysTurnTheViewWhileNothingIsEdited() throws {
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let empty = try Engine(location: .inMemory, time: time, calendar: calendar)
        var fromNothing = empty.openCardsWindow(with: scheduler)
        fromNothing.read(with: scheduler)
        fromNothing.show(.statistics)
        var window = openWindow()
        window.show(.statistics)
        let onTheDeck = (window.view, window.sidebarItem)
        window.show(.cards)
        window.select([coliseo.id])
        window.startEditing()

        window.show(.statistics)

        #expect(fromNothing.view == .statistics)
        #expect(fromNothing.sidebarItem == .allDecks)
        #expect(onTheDeck.0 == .statistics)
        #expect(onTheDeck.1 == .cards(.deck("Historia")))
        #expect(window.editing != nil)
        #expect(window.view == .cards)
    }

    @Test("the menu bar's request opens the Cards view, from the Statistics view too", .bug(id: 698))
    func theMenuBarOpensTheCardsViewAlone() throws {
        try makeDecks()
        var window = openWindow()
        window.choose(.cards(.deck("Historia")))
        window.show(.statistics)
        window.choose(.allDecks)

        window.openFromMenu()

        #expect(window.view == .cards)
        #expect(window.sidebarItem == .cards(.deck("Historia")))
    }

    @Test(
        "a deck's and a folder's menu item leads to Statistics, and to Cards while the Statistics view shows that deck or folder",
        .bug(id: 698))
    func theMenusItemReadsByTheView() throws {
        try makeDecks()
        var window = openWindow()
        window.choose(.cards(.deck("Historia")))
        let inCards = (window.viewLeadsTo(from: .deck("Historia")), window.viewLeadsTo(from: .folder("Ciencias")))
        window.show(.statistics)
        let onTheDeck = (window.viewLeadsTo(from: .deck("Historia")), window.viewLeadsTo(from: .folder("Ciencias")))
        window.choose(.cards(.folder("Ciencias")))

        #expect(inCards.0 == .statistics)
        #expect(inCards.1 == .statistics)
        #expect(onTheDeck.0 == .cards)
        #expect(onTheDeck.1 == .statistics)
        #expect(window.viewLeadsTo(from: .folder("Ciencias")) == .cards)
        #expect(window.viewLeadsTo(from: .deck("Historia")) == .statistics)
    }

    /// The bar's path of what the window chose, each part with the row it
    /// leads to.
    private func path(_ window: CardsWindowState) -> [CardsWindowState.BarPathStep] {
        window.barPath
    }

    @Test(
        "the bar's path leads up to the folder in the Cards view, and to the folder and All Decks in the Statistics view, a name past its folder one last part",
        .bug(id: 699))
    func theBarsPathLeadsUp() throws {
        typealias Step = CardsWindowState.BarPathStep
        try makeDecks()
        var window = openWindow()
        window.choose(.cards(.deck("Ciencias::Naturales")))
        let deckInAFolder = path(window)
        window.choose(.cards(.deck("Historia")))
        let deckInNone = path(window)
        window.choose(.cards(.folder("Ciencias")))
        let folder = path(window)
        window.choose(.cards(.deck("Idiomas::Español::Rioplatense")))
        let twoLevelsPast = path(window)

        window.show(.statistics)
        let twoLevelsPastInStatistics = path(window)
        window.choose(.cards(.deck("Ciencias::Naturales")))
        let deckInAFolderInStatistics = path(window)
        window.choose(.cards(.deck("Historia")))
        let deckInNoneInStatistics = path(window)
        window.choose(.cards(.folder("Ciencias")))
        let folderInStatistics = path(window)
        window.choose(.allDecks)

        #expect(
            deckInAFolder == [
                Step(part: .folder("Ciencias"), leadsTo: .cards(.folder("Ciencias"))),
                Step(part: .deck("Ciencias::Naturales"), leadsTo: nil),
            ])
        #expect(deckInNone == [Step(part: .deck("Historia"), leadsTo: nil)])
        #expect(folder == [Step(part: .folder("Ciencias"), leadsTo: nil)])
        #expect(
            twoLevelsPast == [
                Step(part: .folder("Idiomas"), leadsTo: .cards(.folder("Idiomas"))),
                Step(part: .deck("Idiomas::Español::Rioplatense"), leadsTo: nil),
            ])
        #expect(
            twoLevelsPastInStatistics == [
                Step(part: .allDecks, leadsTo: .allDecks),
                Step(part: .folder("Idiomas"), leadsTo: .cards(.folder("Idiomas"))),
                Step(part: .deck("Idiomas::Español::Rioplatense"), leadsTo: nil),
            ])
        #expect(
            deckInAFolderInStatistics == [
                Step(part: .allDecks, leadsTo: .allDecks),
                Step(part: .folder("Ciencias"), leadsTo: .cards(.folder("Ciencias"))),
                Step(part: .deck("Ciencias::Naturales"), leadsTo: nil),
            ])
        #expect(
            deckInNoneInStatistics == [
                Step(part: .allDecks, leadsTo: .allDecks), Step(part: .deck("Historia"), leadsTo: nil),
            ])
        #expect(
            folderInStatistics == [
                Step(part: .allDecks, leadsTo: .allDecks), Step(part: .folder("Ciencias"), leadsTo: nil),
            ])
        #expect(path(window) == [Step(part: .allDecks, leadsTo: nil)])
    }

    @Test(
        "Default's path is All Decks › Default in the Statistics view and Default alone in the Cards view",
        .bug(id: 699))
    func defaultsPath() throws {
        typealias Step = CardsWindowState.BarPathStep
        try newCardInDeck("petricor", in: engine)
        var window = openWindow()
        window.choose(.cards(.deck(Deck.defaultName)))
        let inCards = path(window)

        window.show(.statistics)

        #expect(inCards == [Step(part: .deck(Deck.defaultName), leadsTo: nil)])
        #expect(
            path(window) == [
                Step(part: .allDecks, leadsTo: .allDecks), Step(part: .deck(Deck.defaultName), leadsTo: nil),
            ])
    }

    @Test(
        "one of Ficha's decks the user hasn't added has no path and no bar's button to press",
        .bug(id: 698), .bug(id: 699))
    func fichasDeckHasNoBar() async throws {
        try makeDecks()
        let words = try fichaDeckFileInTheRepo(of: .palabrasLindas)
        let file = try await engine.readFichaDeck(.palabrasLindas, at: words)
        var window = openWindow()
        window.offerFichaDecks([.palabrasLindas: .success(file)])
        window.choose(.fichaDeck(.palabrasLindas))

        window.pressBarButton()

        #expect(window.barPath.isEmpty)
        #expect(window.view == .cards)
        #expect(window.sidebarItem == .fichaDeck(.palabrasLindas))
    }

    @Test(
        "choosing a part of the bar's path chooses its row and keeps the view, and does nothing while a card is edited",
        .bug(id: 699))
    func choosingAPartChoosesItsRow() throws {
        let ceibo = try newCardInDeck("Ceibo", deck: "Ciencias::Naturales", in: engine)
        try engine.meet(ceibo)
        var window = openWindow()
        window.choose(.cards(.deck("Ciencias::Naturales")))
        window.chooseInBar(.cards(.folder("Ciencias")))
        let inCards = (window.view, window.sidebarItem)
        window.choose(.cards(.deck("Ciencias::Naturales")))
        window.show(.statistics)
        window.chooseInBar(.cards(.folder("Ciencias")))
        let folderInStatistics = (window.view, window.sidebarItem, window.statistics.picked)
        window.chooseInBar(.allDecks)
        let allDecksInStatistics = (window.view, window.sidebarItem, window.statistics.picked)
        window.choose(.cards(.deck("Ciencias::Naturales")))
        window.chooseInStatistics(ceibo.id)
        window.startEditing()

        window.chooseInBar(.cards(.folder("Ciencias")))

        #expect(inCards.0 == .cards)
        #expect(inCards.1 == .cards(.folder("Ciencias")))
        #expect(folderInStatistics.0 == .statistics)
        #expect(folderInStatistics.1 == .cards(.folder("Ciencias")))
        #expect(folderInStatistics.2 == .folder("Ciencias"))
        #expect(allDecksInStatistics.0 == .statistics)
        #expect(allDecksInStatistics.1 == .allDecks)
        #expect(allDecksInStatistics.2 == .allDecks)
        #expect(window.editing != nil)
        #expect(window.sidebarItem == .cards(.deck("Ciencias::Naturales")))
    }
}
