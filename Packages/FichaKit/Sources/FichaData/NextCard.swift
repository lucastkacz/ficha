import FichaCore
import Foundation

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

    /// What the menu's line at its top says, as the menu opens, with `due`,
    /// the cards Review now's title counts (`ProgressCounts.due`): this, or
    /// no line while cards wait, when `due` is more than none. Stub of the
    /// tests first: for now it always says this.
    public func menuLine(due: Int) -> NextCard? {
        self
    }
}

extension Engine {
    /// When the next card comes, at the engine's time, with `settings`: from
    /// the first appearance the planner plans (`plannedAppearances`, with
    /// `upTo: 1`, every way, back first too), read only, writing no plan and
    /// logging nothing, given the last closing, at `closing` when the panel is
    /// about to close then, or the database's last one otherwise. Stub of
    /// the tests first: for now it says none comes.
    public func nextCardComing(_ settings: ReviewSettings, closingAt closing: Date? = nil) throws(EngineError)
        -> NextCard
    {
        .allForNow
    }
}
