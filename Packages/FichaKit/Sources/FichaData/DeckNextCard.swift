import FichaCore
import Foundation

/// When a deck's next card comes, as the bar above its cards in the Cards
/// window says it, small, after where the deck stands (#691, ADR 0059).
public enum DeckNextCard: Sendable, Equatable {
    /// "Next card due now": one of its cards the user met is due.
    case dueNow
    /// "Next card today": it's the deck new cards come from, and today still
    /// brings one of them.
    case newCardToday
    /// "Next card today at 3:00 PM": the soonest of its cards the user met
    /// is due later in today's Ficha's day, at this time.
    case today(at: Date)
    /// "Next card on Thu, Dec 24": its next card comes on a later Ficha's
    /// day, as the start of the calendar day it starts on, written with its
    /// year too unless `inThisYear`.
    case on(Date, inThisYear: Bool)
    /// "New cards wait their turn": its cards in the user's reviews are new,
    /// and new cards come from another deck first.
    case newCardsWaitTheirTurn
}

extension DeckNextCard {
    /// When the next card of a deck whose cards are in `rows` comes, at
    /// `now`, by Ficha's days in `calendar`, which start at the hour
    /// `dayStartsAtHour` (ADR 0045), by its cards' own times, not the day's
    /// limit of reviews (ADR 0046), and with the active hours only in
    /// whether today still brings a new card (provisional): due now
    /// while one of its cards the user met is; today while it's the first
    /// deck of the queue new cards come from (ADR 0034), `isFirstInQueue`,
    /// and today still brings one of them, `bringsNewCardsToday`; else when
    /// the soonest of its met cards in the user's reviews is due, later today
    /// or on a later day, or, sooner, as the first deck of the queue once
    /// today brings no more new cards, on Ficha's next day, while
    /// `newCardsADay` brings any; else, for a deck that still has new cards in
    /// the user's reviews, `isInQueue`, that they wait their turn, while
    /// `newCardsADay` brings any; and nil otherwise, as for a deck whose cards
    /// are all flagged or set aside on their own, since none of them comes.
    static func of(
        _ rows: [CardRow], isFirstInQueue: Bool, isInQueue: Bool, bringsNewCardsToday: Bool, newCardsADay: Int,
        now: Date, calendar: Calendar, dayStartsAtHour: Int
    ) -> DeckNextCard? {
        if rows.contains(where: { $0.isDue(at: now) }) {
            return .dueNow
        }
        if isFirstInQueue, bringsNewCardsToday {
            return .newCardToday
        }
        let today = calendar.calendarDay(ofFichasDayOf: now, startingAt: dayStartsAtHour)
        let soonest = rows.compactMap(\.soonerDue).min()
        if let soonest, calendar.calendarDay(ofFichasDayOf: soonest, startingAt: dayStartsAtHour) == today {
            return .today(at: soonest)
        }
        let soonestDay = soonest.map { calendar.calendarDay(ofFichasDayOf: $0, startingAt: dayStartsAtHour) }
        let newCardsDay =
            isFirstInQueue && newCardsADay > 0
            ? calendar.calendarDay(
                ofFichasDayOf: calendar.startOfNextFichasDay(after: now, startingAt: dayStartsAtHour),
                startingAt: dayStartsAtHour)
            : nil
        if let day = [soonestDay, newCardsDay].compactMap(\.self).min() {
            return .on(day, inThisYear: calendar.isDate(day, equalTo: today, toGranularity: .year))
        }
        return isInQueue && newCardsADay > 0 ? .newCardsWaitTheirTurn : nil
    }
}

extension Engine {
    /// When the next card of the deck `deck`, by its whole name, or Default
    /// by `Deck.defaultName`, comes, at the engine's time, as
    /// `DeckNextCard.of(_:isFirstInQueue:isInQueue:bringsNewCardsToday:newCardsADay:now:calendar:dayStartsAtHour:)`
    /// says it, each card standing as `scheduler` replays its log, the queue
    /// new cards come from read with `settings`' pace, active hours and
    /// Ficha's day: nil while the deck is set aside, or has no card.
    func nextCard(ofDeck deck: String, with scheduler: Scheduler, settings: ReviewSettings) throws(EngineError)
        -> DeckNextCard?
    {
        let now = time.now
        return try read { db in
            let rows = try FichaData.cardRows(in: .deck(deck), matching: "", with: scheduler, at: now, in: db)
            guard !rows.isEmpty, try !setAsideDecks(in: db).contains(deck) else {
                return nil
            }
            let inReviews = try cardsThatShowUp(in: db).inReviews
            let queue = settings.queue(of: inReviews, now: now, calendar: calendar)
            return DeckNextCard.of(
                rows, isFirstInQueue: queue.first?.deck == deck, isInQueue: queue.contains { $0.deck == deck },
                bringsNewCardsToday: settings.bringsNewCardsToday(in: inReviews, now: now, calendar: calendar),
                newCardsADay: settings.newCardsPerDay, now: now, calendar: calendar,
                dayStartsAtHour: settings.dayStartsAtHour)
        }
    }
}

extension CardsWindowState {
    /// Reads when the next card of the deck the sidebar chose comes, with
    /// the window's settings, as the queue new cards come from reads them
    /// (`Engine.cardsWindowQueueSettings(activeHours:)`), or nil while it
    /// chose no deck.
    mutating func readChosenDeckNextCard() throws(EngineError) {
        guard case .cards(.deck(let deck)) = sidebarItem else {
            chosenDeckNextCard = nil
            return
        }
        chosenDeckNextCard = try engine.nextCard(
            ofDeck: deck, with: scheduler, settings: engine.cardsWindowQueueSettings(activeHours: activeHours))
    }
}
