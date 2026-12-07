import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on when a deck's next card comes, as the bar above its cards in the
/// Cards window says it (#691, ADR 0059): by its cards' own times, by
/// Ficha's day, which starts at 4:00 (ADR 0045), and the queue new cards
/// come from, one deck at a time (ADR 0034). They start at 9 in the morning
/// of Wednesday the 14th of October 2026 in Buenos Aires, inside the default
/// active hours, with the default pace.
struct DeckNextCardTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    /// The Cards window on `deck`, as the sidebar chooses it.
    private func window(on deck: String) -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.choose(.cards(.deck(deck)))
        return window
    }

    /// The calendar day the Ficha's day of `time` starts on, which a later
    /// day's line names.
    private func day(of time: Date) -> Date {
        calendar.calendarDay(ofFichasDayOf: time, startingAt: ReviewSettings.defaults.dayStartsAtHour)
    }

    // ojalá, Default's only card, is met at 9, due on its first learning
    // step at 10. The window reads again as time passes, every minute.
    @Test(
        "a deck whose soonest met card is due later today says at what time, and once time passes it, that it's due now",
        .bug(id: 691))
    func aDecksNextCardLaterTodayThenNow() throws {
        let ojala = try newCardInDeck("ojalá", in: engine)
        try engine.meet(ojala)
        var window = window(on: Deck.defaultName)

        #expect(window.chosenDeckNextCard == .today(at: time.now + hours(1)))

        time.advance(by: hours(1))
        window.read(with: scheduler)

        #expect(window.chosenDeckNextCard == .dueNow)
    }

    // petricor climbs its two learning steps and graduates at 2 in the
    // afternoon, due a day or more later.
    @Test("a deck whose soonest met card is due on a later day this year says that day", .bug(id: 691))
    func aDecksNextCardOnALaterDay() throws {
        let petricor = try newCardInDeck("petricor", deck: "Palabras", in: engine)
        try engine.climb(petricor, goods: 2, movingForward: time)
        let due = try #require(try engine.standing(of: petricor.id, with: scheduler).due)

        let window = window(on: "Palabras")

        #expect(day(of: due) > day(of: time.now))
        #expect(window.chosenDeckNextCard == .on(day(of: due), inThisYear: true))
    }

    // On the last day of 2026, petricor graduates at 2 in the afternoon, due
    // in 2027.
    @Test("a deck whose soonest met card is due next year says that day with its year", .bug(id: 691))
    func aDecksNextCardInAnotherYear() throws {
        let newYearsEve = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 9)))
        let time = ManualTimeSource(now: newYearsEve)
        let engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        let petricor = try newCardInDeck("petricor", deck: "Palabras", in: engine)
        try engine.climb(petricor, goods: 2, movingForward: time)
        let due = try #require(try engine.standing(of: petricor.id, with: scheduler).due)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.choose(.cards(.deck("Palabras")))

        #expect(calendar.component(.year, from: day(of: due)) == 2027)
        #expect(window.chosenDeckNextCard == .on(day(of: due), inThisYear: false))
    }

    // Default's cards came in first, so new cards come from it. ojalá is met
    // at 9, due at 10, and serendipia waits, new, while today still brings
    // new cards; Filosofía's new cards wait their turn after Default's.
    @Test(
        "the deck new cards come from says its next card comes today while today still brings one, unless a card of its own is due now, and a deck whose new cards wait says they wait their turn",
        .bug(id: 691))
    func theDeckNewCardsComeFromAndOneThatWaits() throws {
        let ojala = try newCardInDeck("ojalá", in: engine)
        try newCardInDeck("serendipia", in: engine)
        time.advance(by: minutes(1))
        try newCardInDeck("eudaimonía", deck: "Filosofía", in: engine)
        try newCardInDeck("ataraxia", deck: "Filosofía", in: engine)
        try engine.meet(ojala)

        var window = window(on: Deck.defaultName)

        #expect(window.chosenDeckNextCard == .newCardToday)

        window.choose(.cards(.deck("Filosofía")))

        #expect(window.chosenDeckNextCard == .newCardsWaitTheirTurn)

        time.advance(by: hours(1))
        window.choose(.cards(.deck(Deck.defaultName)))

        #expect(window.chosenDeckNextCard == .dueNow)
    }

    // At a new card a day, petricor is today's: it graduates at 2 in the
    // afternoon, due a day or more later, and serendipia's turn comes on
    // Ficha's next day, the 15th, as early as petricor's at the earliest.
    @Test(
        "the deck new cards come from, once today brings no more of them, says its next card comes on Ficha's next day, unless a met card of its comes sooner",
        .bug(id: 691))
    func theDeckNewCardsComeFromOnceTodaysAreMet() throws {
        let old = try engine.progressSettings()
        var oneADay = old
        oneADay.newCardsPerDay = 1
        try engine.saveProgressSettings(oneADay, changedFrom: old)
        let petricor = try newCardInDeck("petricor", in: engine)
        try newCardInDeck("serendipia", in: engine)
        try engine.climb(petricor, goods: 2, movingForward: time)

        let window = window(on: Deck.defaultName)

        #expect(window.chosenDeckNextCard == .on(day(of: time.now + days(1)), inThisYear: true))
    }

    // Música, with a met card, is set aside; Recetas, which New Deck… named,
    // has no card; Idiomas is a folder.
    @Test(
        "a deck set aside, a deck with no cards and a folder say nothing of a next card",
        .bug(id: 691))
    func aDeckSetAsideOrEmptySaysNothing() throws {
        try engine.meet(try newCardInDeck("Bach", deck: "Música", in: engine))
        try engine.setAside(deck: "Música")
        try engine.makeDeck(named: "Recetas")
        try engine.meet(try newCardInDeck("hello", deck: "Idiomas::Inglés", in: engine))

        var window = window(on: "Música")

        #expect(window.chosenDeckNextCard == nil)

        window.choose(.cards(.deck("Recetas")))

        #expect(window.sidebarItem == .cards(.deck("Recetas")))
        #expect(window.chosenDeckNextCard == nil)

        window.choose(.cards(.folder("Idiomas")))

        #expect(window.chosenDeckNextCard == nil)
    }
}
