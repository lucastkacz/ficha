/// Lucas's progress as the engine counts it: what is due, which Review now in
/// the menu and the menu bar's icon show. A flagged card, or one set aside,
/// counts nowhere.
public struct ProgressCounts: Sendable, Equatable {
    /// How many ways of the cards in his reviews are due: a card that goes
    /// both ways counts once for each way that's due.
    public let due: Int
    /// How many graduated due ways wait for another day, past the reviews a
    /// day (ADR 0046).
    public let waiting: Int
}
