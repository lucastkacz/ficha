import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the Statistics window's state (ADR 0058), against an engine in
/// memory whose cards are reviewed from 9 in the morning of Wednesday,
/// October 28, 2026, in Buenos Aires, whose weeks start on Monday: its
/// pop-up and its four numbers (#675), its calendar (#682), and its hardest
/// cards, its list of every card and the card chosen (#683).
struct StatisticsTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine

    init() throws {
        var calendar = try buenosAiresCalendar()
        calendar.firstWeekday = 2
        self.calendar = calendar
        time = ManualTimeSource(now: try morning(of: 28, in: calendar))
        engine = try Engine(location: .inMemory, time: time, calendar: calendar)
    }

    /// Opens the Statistics window on `deck`, or All decks, and reads it, as
    /// the window does once it listens for the engine's changes.
    private func openStatistics(on deck: String? = nil) -> StatisticsState {
        var statistics = engine.openStatistics(on: deck)
        statistics.read()
        return statistics
    }

    @Test(
        "the pop-up offers All decks and then the user's decks by their whole names, as Your Decks lists them, and the window opens on the deck it's asked for, or All decks",
        .bug(id: 675))
    func thePopUpOffersAllDecksAndTheUsersDecks() throws {
        try newCardInDeck("petricor", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)

        let onAllDecks = openStatistics()
        let onPintura = openStatistics(on: "Arte::Pintura")

        // Arte is a folder, and no deck.
        #expect(onAllDecks.decks == [Deck.defaultName, "Arte::Pintura", "Historia"])
        #expect(
            onAllDecks.pickable == [.allDecks, .deck(Deck.defaultName), .deck("Arte::Pintura"), .deck("Historia")])
        #expect(onAllDecks.picked == .allDecks)
        #expect(onPintura.picked == .deck("Arte::Pintura"))
    }

    @Test(
        "a deck picked that's gone, renamed or deleted, leaves the pop-up on All decks at the next read", .bug(id: 675))
    func aDeckGoneFallsBackToAllDecks() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("petricor", in: engine)
        var statistics = openStatistics(on: "Historia")
        let before = statistics.picked

        try engine.renameDeck("Historia", to: "Historia antigua")
        statistics.read()

        #expect(before == .deck("Historia"))
        #expect(statistics.picked == .allDecks)
        #expect(statistics.decks == [Deck.defaultName, "Historia antigua"])
    }

    // La Gioconda lives in Arte and is also in Historia (#622): met, then
    // remembered on its first learning step. Coliseo, in Historia, is met.
    // Petricor, in Default, is new.
    @Test(
        "the four numbers count a card in two decks in each, and once in All decks, and a deck alone counts its own",
        .bug(id: 675))
    func theFourNumbersFollowThePopUp() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("petricor", in: engine)
        try engine.meet(gioconda)
        try engine.reviewWhenDue(gioconda, .good, movingForward: time)
        try engine.meet(coliseo)

        var statistics = openStatistics()
        let inAllDecks = statistics.numbers
        statistics.pick(.deck("Arte"))
        let inArte = statistics.numbers
        statistics.pick(.deck("Historia"))
        let inHistoria = statistics.numbers
        statistics.pick(.deck(Deck.defaultName))
        let inDefault = statistics.numbers

        #expect(inAllDecks == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inArte == StatisticsNumbers(cardsSeen: 1, reviews: 2, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inHistoria == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inDefault == .zero)
        #expect(statistics.picked == .deck(Deck.defaultName))
    }

    @Test("the window reads its numbers again once a review is logged", .bug(id: 675))
    func theNumbersFollowAReview() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        var statistics = openStatistics()
        let before = statistics.numbers

        try engine.meet(petricor)
        statistics.read()

        #expect(before == .zero)
        #expect(
            statistics.numbers == StatisticsNumbers(cardsSeen: 1, reviews: 1, remembered: 0, rememberedOf: 0, days: 1))
        #expect(statistics.failure == nil)
    }

    // Coliseo, in Historia, is met on Wednesday the 28th; petricor, in
    // Default, and La Gioconda, in Arte, on Thursday the 29th, today.
    @Test(
        "the window's calendar shows the days of what's picked, its 12 weeks from the calendar's first weekday to today",
        .bug(id: 682))
    func theCalendarFollowsThePopUp() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.meet(coliseo)
        time.move(to: try morning(of: 29, in: calendar))
        try engine.meet(petricor)
        try engine.meet(gioconda)
        let today = calendar.startOfDay(for: time.now)
        let yesterday = calendar.startOfDay(for: try morning(of: 28, in: calendar))
        // Twelve weeks back from Monday the 26th.
        let firstMonday = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 10)))

        var statistics = openStatistics()
        let inAllDecks = statistics.reviewCalendar
        statistics.pick(.deck("Arte"))
        let inArte = statistics.reviewCalendar

        let lastDaysInAllDecks = inAllDecks.weeks.last.map { Array($0.suffix(2)) }
        let lastDaysInArte = inArte.weeks.last.map { Array($0.suffix(2)) }
        #expect(inAllDecks.weeks.count == ReviewCalendar.weekCount)
        #expect(inAllDecks.weeks.first?.first?.day == firstMonday)
        #expect(
            lastDaysInAllDecks == [ReviewsOnADay(day: yesterday, reviews: 1), ReviewsOnADay(day: today, reviews: 2)])
        #expect(lastDaysInArte == [ReviewsOnADay(day: yesterday, reviews: 0), ReviewsOnADay(day: today, reviews: 1)])
    }

    // No Swift test runs a SwiftUI menu, so this reads the menu's source, as
    // `SourceWordsTests` reads the sources: each item's title is a string
    // of its own line.
    @Test("the menu bar's menu has Statistics… between Cards… and Settings…", .bug(id: 675))
    func theMenuHasStatisticsBetweenCardsAndSettings() throws {
        let app = try SourceFile.swift(in: ["App"])
        let menuFile = app.first { $0.path == "App/MenuContent.swift" }
        let menu = try #require(menuFile, "App/MenuContent.swift, the menu bar's menu, is gone.")
        let cardsLine = menu.lines.firstIndex { $0.contains(#""Cards…""#) }
        let statisticsLine = menu.lines.firstIndex { $0.contains(#""Statistics…""#) }
        let settingsLine = menu.lines.firstIndex { $0.contains(#""Settings…""#) }

        let cards = try #require(cardsLine, "The menu bar's menu has no Cards… item.")
        let statistics = try #require(statisticsLine, "The menu bar's menu has no Statistics… item (#675).")
        let settings = try #require(settingsLine, "The menu bar's menu has no Settings… item.")
        #expect(cards < statistics)
        #expect(statistics < settings)
    }

    // Each card is met, an again that doesn't count, and then forgotten as
    // many times as `forgets` says, one card after another, so tres, forgotten
    // three times, before cuatro. Zorro is met and remembered; abeja is new.
    @Test(
        "Hardest cards lists the five forgotten most, and the list every card, opening by Forgot, a tie going to the card forgotten last, then those never forgotten by name",
        .bug(id: 683))
    func hardestCardsAndTheList() throws {
        let names = ["uno", "dos", "tres", "cuatro", "cinco", "seis", "siete"]
        let forgets = [1, 2, 3, 3, 4, 5, 6]
        for (name, times) in zip(names, forgets) {
            let card = try newCardInDeck(name, in: engine)
            try engine.meet(card)
            for _ in 0..<times {
                try engine.reviewWhenDue(card, .again, movingForward: time)
            }
        }
        let zorro = try newCardInDeck("zorro", in: engine)
        try newCardInDeck("abeja", in: engine)
        try engine.meet(zorro)
        try engine.reviewWhenDue(zorro, .good, movingForward: time)

        let statistics = openStatistics()

        #expect(statistics.hardest.map(\.name) == ["siete", "seis", "cinco", "cuatro", "tres"])
        #expect(statistics.hardest.map(\.forgot) == [6, 5, 4, 3, 3])
        #expect(
            statistics.lines.map(\.name) == [
                "siete", "seis", "cinco", "cuatro", "tres", "dos", "uno", "abeja", "zorro",
            ])
        #expect(statistics.lines.map(\.forgot) == [6, 5, 4, 3, 3, 2, 1, 0, 0])
        #expect(statistics.lines.map(\.seen) == [7, 6, 5, 4, 4, 3, 2, 0, 2])
    }

    @Test("Hardest cards lists fewer than five when fewer were forgotten, and none when none was", .bug(id: 683))
    func hardestCardsListsFewerOrNone() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let ataraxia = try newCardInDeck("ataraxia", in: engine)
        try engine.meet(petricor)
        try engine.meet(ataraxia)
        var statistics = openStatistics()
        let beforeForgetting = statistics.hardest
        let listed = statistics.lines.map(\.name)

        try engine.reviewWhenDue(petricor, .again, movingForward: time)
        statistics.read()

        // Each first review, an again, met its card.
        #expect(beforeForgetting.isEmpty)
        #expect(listed == ["ataraxia", "petricor"])
        #expect(statistics.hardest.map(\.name) == ["petricor"])
        #expect(statistics.hardest.map(\.forgot) == [1])
    }

    // A picture deck's fronts share their question (ADR 0054), so the
    // back's first line names the card.
    @Test("a card's name is its front's text, or its back's first line when its front has a picture", .bug(id: 683))
    func aCardsNameIsItsFrontOrItsBacksFirstLine() throws {
        let image = try engine.addImage(try picture(width: 40, height: 30))
        let painting = try card(
            nil, front: "¿Quién la pintó?", back: "La Gioconda\nLeonardo da Vinci, hacia 1503.", frontImage: image)
        try engine.create(painting)
        try newCardInDeck("petricor", in: engine)

        let statistics = openStatistics()

        #expect(statistics.lines.map(\.name) == ["La Gioconda", "petricor"])
    }

    // La Gioconda lives in Arte and is also in Historia (#622).
    @Test(
        "choosing a card shows it whole, and Open in Cards opens it in the deck picked, or in its home deck in All decks",
        .bug(id: 683))
    func choosingACardShowsItAndOpensItInCards() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let inBoth = try #require(try engine.cards().first { $0.id == gioconda.id })

        var inHistoria = openStatistics(on: "Historia")
        let beforeChoosing = inHistoria.openInCards
        inHistoria.choose(gioconda.id)
        var inAllDecks = openStatistics()
        inAllDecks.choose(gioconda.id)
        let chosenInAllDecks = inAllDecks.chosenCard
        inAllDecks.choose(nil)

        #expect(beforeChoosing == nil)
        #expect(inHistoria.chosenCard?.card == inBoth)
        #expect(inHistoria.chosenCard?.name == "La Gioconda")
        #expect(inHistoria.openInCards == StatisticsState.CardToOpen(deck: "Historia", cardID: gioconda.id))
        #expect(chosenInAllDecks?.card == inBoth)
        #expect(inAllDecks.chosenCard == nil)
        inAllDecks.choose(gioconda.id)
        #expect(inAllDecks.openInCards == StatisticsState.CardToOpen(deck: "Arte", cardID: gioconda.id))
    }

    @Test(
        "Open in Cards chooses the card's deck in the Cards window, with no search, selects the card and scrolls to it",
        .bug(id: 683))
    func openInCardsShowsTheCardInItsDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try newCardInDeck("petricor", in: engine)
        let scheduler = ReviewSettings.defaults.scheduler
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.choose(.cards(.deck(Deck.defaultName)))
        window.search(for: "petri")

        window.showCard(gioconda.id, inDeck: "Historia")

        #expect(window.sidebarItem == .cards(.deck("Historia")))
        #expect(window.search == "")
        #expect(window.selectedRows.map(\.id) == [gioconda.id])
        #expect(window.cardToReveal == gioconda.id)
    }

    // Each card is met, then forgotten once, dos after uno, so dos comes
    // first.
    @Test(
        "the arrow keys move the choice through Hardest cards, from the first while none is chosen, staying at either end",
        .bug(id: 683))
    func theArrowKeysMoveThroughHardestCards() throws {
        for name in ["uno", "dos"] {
            let card = try newCardInDeck(name, in: engine)
            try engine.meet(card)
            try engine.reviewWhenDue(card, .again, movingForward: time)
        }
        var statistics = openStatistics()

        statistics.moveChoiceInHardest(forward: true)
        let first = statistics.chosenCard?.name
        statistics.moveChoiceInHardest(forward: true)
        statistics.moveChoiceInHardest(forward: true)
        let atTheEnd = statistics.chosenCard?.name
        statistics.moveChoiceInHardest(forward: false)
        statistics.moveChoiceInHardest(forward: false)
        let backAtTheStart = statistics.chosenCard?.name

        #expect(first == "dos")
        #expect(atTheEnd == "uno")
        #expect(backAtTheStart == "dos")
    }
}
