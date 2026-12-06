import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the Statistics window's state (ADR 0058), against an engine in
/// memory whose cards are reviewed from 9 in the morning of Wednesday,
/// October 28, 2026, in Buenos Aires, whose weeks start on Monday: its
/// pop-up and its four numbers (#675), and its calendar (#682).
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

    @Test("a deck picked that's gone, renamed or deleted, leaves the pop-up on All decks at the next read", .bug(id: 675))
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
}
