/// Lucas's progress as the engine counts it: what is due today, which Review
/// now in the menu, the menu bar's icon and the iPhone's Due show, and what
/// waits for another day. A flagged card, or one set aside, counts nowhere.
public struct ProgressCounts: Sendable, Equatable {
    /// How many ways of the cards in his reviews review now brings today:
    /// those due in their learning or relearning steps, and the graduated
    /// ones due within the reviews a day (ADR 0046). A card that goes both
    /// ways counts once for each way.
    public let due: Int
    /// How many graduated due ways, either way, wait for another day, past
    /// the reviews a day, which See more brings (ADR 0046).
    public let waiting: Int
}
