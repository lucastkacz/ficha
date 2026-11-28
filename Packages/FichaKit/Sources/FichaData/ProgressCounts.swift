/// Lucas's progress as the engine counts it: what is due, which Review now in
/// the menu and the menu bar's icon show, and what he learned, which the
/// menu no longer shows (#541). Each card counts in one place at most: a
/// flagged card, or one set aside, nowhere.
public struct ProgressCounts: Sendable, Equatable {
    /// How many ways of the cards in his reviews are due: a card that goes
    /// both ways counts once for each way that's due.
    public let due: Int
    /// How many cards in his reviews he learned: those whose front-first way
    /// graduated with an interval of 21 days or more.
    public let learned: Int
}
