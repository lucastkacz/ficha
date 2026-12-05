import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on a deck's menu in the Cards window (ADR 0011, ADR 0024): Set
/// Aside, for Default too, the same menu in the sidebar and in the
/// Actions menu above the grid, which is its keyboard path, and a
/// set-aside deck grayed in the sidebar, on the default scheduler. They start at
/// 9 in the morning in Buenos Aires, when active hours start.
struct CardsWindowDeckSwitchesTests {
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        let calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Arte, with Las Meninas, is set aside, a deck beside the folder Arte,
    // whose Arte::Pintura takes nothing from it (ADR 0052).
    @Test(
        "a deck's menu, Default's too, ticks Set Aside while the deck is set aside on its own", .bug(id: 541))
    func aDecksMenu() throws {
        try newCardInDeck("petricor", deck: Deck.defaultName, in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Revolución de Mayo", deck: "Historia", in: engine)
        try engine.setAside(deck: "Arte")

        let window = openWindow()
        let menus = [Deck.defaultName, "Arte", "Arte::Pintura", "Historia"].map(window.menu(forDeck:))

        #expect(menus.map { $0?.deck.name } == [Deck.defaultName, "Arte", "Arte::Pintura", "Historia"])
        #expect(menus.map { $0?.isSetAsideTicked } == [false, true, false, false])
        #expect(window.menu(forDeck: "Música") == nil)
    }

    // Each card met the day before is due.
    @Test(
        "Set Aside in a deck's menu grays it alone in the sidebar, and takes its cards out of the due counts, until Lucas chooses it again",
        .bug(id: 620))
    func settingADeckAsideFromItsMenu() throws {
        let cards = [
            try newCardInDeck("petricor", deck: Deck.defaultName, in: engine),
            try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine),
            try newCardInDeck("La Piedad", deck: "Arte", in: engine),
            try newCardInDeck("Revolución de Mayo", deck: "Historia", in: engine),
        ]
        for card in cards {
            try engine.meet(card)
        }
        time.advance(by: days(1))
        var window = openWindow()

        window.chooseSetAside(onDeck: "Arte")
        let setAside = window.sidebarRows.outline
        window.chooseSetAside(onDeck: Deck.defaultName)
        let defaultSetAside = window.sidebarRows.outline
        window.chooseSetAside(onDeck: "Arte")
        window.chooseSetAside(onDeck: Deck.defaultName)

        // A deck set aside goes last, and Default stays first (#491).
        #expect(setAside == ["Default 1", "[Arte] 1", "  Pintura 1", "Historia 1", "Arte 0 grayed"])
        #expect(defaultSetAside == ["Default 0 grayed", "[Arte] 1", "  Pintura 1", "Historia 1", "Arte 0 grayed"])
        #expect(window.sidebarRows.outline == ["Default 1", "Arte 1", "[Arte] 1", "  Pintura 1", "Historia 1"])
        #expect(try engine.decks().map(\.switchedOn) == [nil, nil, nil, nil])
        #expect(window.failure == nil)
    }

    // Default is listed only while it holds cards or is set aside, and its
    // one card moved out after it was set aside.
    @Test(
        "Default stays in the sidebar, grayed, while it's set aside with no card, so its menu can untick Set Aside, and leaves it then"
    )
    func aSetAsideDefaultWithNoCardStaysInTheSidebar() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        var window = openWindow()
        window.chooseSetAside(onDeck: Deck.defaultName)
        try engine.changeDeck(of: [petricor.id], to: "Arte")
        window.read(with: scheduler)

        let setAside = window.deckRows.outline
        let menu = window.menu(forDeck: Deck.defaultName)
        window.chooseSetAside(onDeck: Deck.defaultName)

        #expect(setAside == ["Default 0 grayed", "Arte 0"])
        #expect(menu?.isSetAsideTicked == true)
        #expect(window.deckRows.outline == ["Arte 0"])
        #expect(window.menu(forDeck: Deck.defaultName) == nil)
        #expect(window.failure == nil)
    }

    @Test(
        "the Actions menu above the grid is the chosen deck's menu, the keyboard's way to it, while the sidebar chose a deck",
        .bug(id: 540))
    func theActionsMenuIsTheChosenDecksMenu() throws {
        let petricor = try newCardInDeck("petricor", deck: Deck.defaultName, in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        var window = openWindow()

        let onOpening = window.chosenDeckMenu
        window.choose(.cards(.deck("Arte")))
        let onArte = window.chosenDeckMenu
        window.chooseSetAside(onDeck: "Arte")
        let onArteSetAside = window.chosenDeckMenu
        window.choose(.cards(.deck(Deck.defaultName)))
        let onDefault = window.chosenDeckMenu
        window.select([petricor.id])
        window.startEditing()
        let whileEditing = window.chosenDeckMenu

        // The window opens on the first deck of the queue new cards come
        // from, Default, whose petricor came in first.
        #expect(onOpening?.deck.name == Deck.defaultName)
        #expect(onArte?.deck.name == "Arte" && onArte?.isSetAsideTicked == false)
        #expect(onArteSetAside?.isSetAsideTicked == true)
        #expect(onDefault?.deck.name == Deck.defaultName)
        #expect(whileEditing?.deck.name == Deck.defaultName)
    }

    // Arte is set aside; then Default is too.
    @Test(
        "the bar above a deck's cards says whether the deck is in the user's reviews or set aside, as the deck is, Default too",
        .bug(id: 665))
    func theBarSaysWhereTheDeckStands() throws {
        try newCardInDeck("petricor", deck: Deck.defaultName, in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        try newCardInDeck("Revolución de Mayo", deck: "Historia", in: engine)
        try engine.setAside(deck: "Arte")
        var window = openWindow()

        var standings: [CardsWindowState.DeckMenu.Standing?] = []
        for deck in [Deck.defaultName, "Arte", "Historia"] {
            window.choose(.cards(.deck(deck)))
            standings.append(window.chosenDeckMenu?.standing)
        }
        try engine.setAside(deck: Deck.defaultName)
        window.read(with: scheduler)
        window.choose(.cards(.deck(Deck.defaultName)))
        let defaultSetAside = window.chosenDeckMenu?.standing

        #expect(standings == [.inReviews, .setAside, .inReviews])
        #expect(defaultSetAside == .setAside)
    }

    // The bar's button does what the menu's Set Aside does, through the same
    // call, on Arte and on Default.
    @Test(
        "the bar's Set Aside button sets the deck aside and its Put Back puts it back, as the menu's Set Aside does, Default too, with the menu ticked in step",
        .bug(id: 665))
    func theBarsButtonSetsTheDeckAsideAndPutsItBack() throws {
        try newCardInDeck("petricor", deck: Deck.defaultName, in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        var window = openWindow()

        for deck in ["Arte", Deck.defaultName] {
            window.choose(.cards(.deck(deck)))
            let before = window.chosenDeckMenu
            window.chooseSetAside(onDeck: deck)
            let setAside = window.chosenDeckMenu
            let setAsideInTheEngine = try engine.decks().first { $0.name == deck }?.isSetAside
            window.chooseSetAside(onDeck: deck)
            let putBack = window.chosenDeckMenu
            let putBackInTheEngine = try engine.decks().first { $0.name == deck }?.isSetAside

            #expect(before?.standing == .inReviews)
            #expect(before?.isSetAsideTicked == false)
            #expect(setAside?.standing == .setAside)
            #expect(setAside?.isSetAsideTicked == true)
            #expect(setAsideInTheEngine == true)
            #expect(putBack?.standing == .inReviews)
            #expect(putBack?.isSetAsideTicked == false)
            #expect(putBackInTheEngine != true)
        }
        #expect(window.failure == nil)
    }

    /// The window as it opens, on the first deck of the queue new cards come
    /// from, with the cards read.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
    }
}
