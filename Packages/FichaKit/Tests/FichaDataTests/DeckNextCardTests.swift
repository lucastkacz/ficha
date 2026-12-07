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
        let due = try #require(try engine.standing(of: petricor.id, with: scheduler).due)

        let window = window(on: Deck.defaultName)

        #expect(day(of: due) > day(of: time.now + days(1)))
        #expect(window.chosenDeckNextCard == .on(day(of: time.now + days(1)), inThisYear: true))
    }

    // Past the default active hours, at 22:30, today brings no more new
    // cards, though none was met: Default's two wait, new, for Ficha's next
    // day, the 15th.
    @Test(
        "the deck new cards come from, past the active hours, says its next card comes on Ficha's next day",
        .bug(id: 691))
    func theDeckNewCardsComeFromPastTheActiveHours() throws {
        try newCardInDeck("ojalá", in: engine)
        try newCardInDeck("serendipia", in: engine)
        time.advance(by: hours(13) + minutes(30))

        let window = window(on: Deck.defaultName)

        #expect(window.chosenDeckNextCard == .on(day(of: time.now + days(1)), inThisYear: true))
    }

    // Ficha's day of the 14th runs to 4:00 on the 15th. ojalá, met at
    // 23:30, is due at 0:30, still that day; then serendipia, met at 3:30,
    // is due at 4:30, Ficha's next day. Each deck holds one card.
    @Test(
        "a met card due before 4:00 comes today, and one due after it on Ficha's next day",
        .bug(id: 691))
    func aDecksNextCardByFichasDay() throws {
        time.advance(by: hours(14) + minutes(30))
        let ojala = try newCardInDeck("ojalá", in: engine)
        try engine.meet(ojala)
        let ojalaDue = try #require(try engine.standing(of: ojala.id, with: scheduler).due)

        #expect(window(on: Deck.defaultName).chosenDeckNextCard == .today(at: ojalaDue))

        time.advance(by: hours(4))
        let serendipia = try newCardInDeck("serendipia", deck: "Palabras", in: engine)
        try engine.meet(serendipia)
        let serendipiaDue = try #require(try engine.standing(of: serendipia.id, with: scheduler).due)

        #expect(day(of: serendipiaDue) > day(of: time.now))
        #expect(window(on: "Palabras").chosenDeckNextCard == .on(day(of: serendipiaDue), inThisYear: true))
    }

    // At no new cards a day, Default's new card never comes.
    @Test("a deck whose new cards never come, at no new cards a day, says nothing of a next card", .bug(id: 691))
    func aDeckAtNoNewCardsADay() throws {
        let old = try engine.progressSettings()
        var none = old
        none.newCardsPerDay = 0
        try engine.saveProgressSettings(none, changedFrom: old)
        try newCardInDeck("ojalá", in: engine)

        #expect(window(on: Deck.defaultName).chosenDeckNextCard == nil)
    }

    // Música's met card is flagged, and its new one set aside on its own.
    @Test("a deck whose cards are all flagged or set aside on their own says nothing of a next card", .bug(id: 691))
    func aDeckWhoseCardsAreAllOut() throws {
        let bach = try newCardInDeck("Bach", deck: "Música", in: engine)
        try engine.meet(bach)
        _ = try engine.flag(bach.id, note: note("Falta el año"))
        let piazzolla = try newCardInDeck("Piazzolla", deck: "Música", in: engine)
        _ = try engine.bury(piazzolla.id)

        #expect(window(on: "Música").chosenDeckNextCard == nil)
    }

    // ojalá, met at 9, is due at 10; at 10 a search for serendipia hides it.
    @Test("a search that hides a deck's due card leaves its next card as it is", .bug(id: 691))
    func aSearchLeavesTheNextCard() throws {
        try engine.meet(try newCardInDeck("ojalá", in: engine))
        try newCardInDeck("serendipia", deck: "Palabras", in: engine)
        time.advance(by: hours(1))
        var window = window(on: Deck.defaultName)

        window.search(for: "serendipia")

        #expect(window.chosenDeckNextCard == .dueNow)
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
