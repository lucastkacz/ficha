import FichaCore
import Foundation
internal import GRDB

/// When the next card comes, as the review panel's end and the menu say it
/// (ADR 0052, #601): from the first appearance the Mac's plan brings, out of
/// every way, back first too, as if Lucas rated nothing in between, given the
/// last closing. Ficha's day, from `dayStartsAtHour` (ADR 0045), decides
/// whether it's today's.
public enum NextCard: Sendable, Equatable {
    /// It comes before Ficha's day ends, at about this time: "Next card
    /// around 16:40.", since a meeting or a full-screen app can hold it back.
    case around(Date)
    /// It comes in Ficha's next day, whose active hours start at this time:
    /// "That's all for today." with "More tomorrow, from 9:00."
    case tomorrow(from: Date)
    /// It comes in a day after Ficha's next one: "That's all for today."
    /// alone.
    case notToday
    /// None comes until Lucas does something: "That's all for now." Not
    /// named `none`, which a `NextCard?` would confuse with nil.
    case allForNow

    /// What the menu's line at its top says, with `due`, the cards Review
    /// now's title counts (`ProgressCounts.due`): when the next card comes
    /// while none waits, and nil, no line, while `due` counts some, since
    /// Review now brings them.
    public func menuLine(due: Int) -> NextCard? {
        due > 0 ? nil : self
    }
}

extension Engine {
    /// When the next card comes, at the engine's time, with `settings`: from
    /// the first appearance the planner plans (`plannedAppearances`, with
    /// `upTo: 1`, every way, back first too), read only: unlike
    /// `upcomingAppearances`, it keeps no plan and logs no snooze. It waits
    /// the separation from the last closing: the later of `closing`, given
    /// when the panel is about to close then, and the database's last one,
    /// since either holds the next appearance back. Before the start of
    /// Ficha's next day, it comes around its time; within that day,
    /// tomorrow, from the start of its active hours; later, not today; and
    /// with none planned, it's all for now.
    public func nextCardComing(_ settings: ReviewSettings, closingAt closing: Date? = nil) throws(EngineError)
        -> NextCard
    {
        let now = time.now
        return try read { db in
            let cards = try cardsThatShowUp(in: db)
            let databasesClosing = try lastClosing(in: db)
            let closedLast = [closing, databasesClosing].compactMap(\.self).max()
            let planned = try settings.plannedAppearances(
                cards: cards.inReviews, lastClosing: closedLast, from: now, calendar: calendar, upTo: 1,
                frontFirstOnly: false)
            guard let first = planned.first?.time else {
                return .allForNow
            }
            let nextDay = calendar.startOfNextFichasDay(after: now, startingAt: settings.dayStartsAtHour)
            guard first >= nextDay else {
                return .around(first)
            }
            let dayAfter = calendar.startOfNextFichasDay(after: nextDay, startingAt: settings.dayStartsAtHour)
            guard first < dayAfter else {
                return .notToday
            }
            // The appearance comes within active hours, so they start that
            // day by its time at the latest, which stands in should the
            // calendar find no hour of theirs.
            let activeHoursStart = settings.startOfActiveHours(inFichasDayStartingAt: nextDay, calendar: calendar)
            return .tomorrow(from: min(activeHoursStart ?? first, first))
        }
    }
}
