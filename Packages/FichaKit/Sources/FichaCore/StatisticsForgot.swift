import Foundation

// The Statistics window's hardest cards and its list (#683, ADR 0058): how
// many times the user forgot each card, the reviews of a way already met
// rated again, both ways together, in its learning steps too, which the
// panel's Forgot gives, rather than FSRS's difficulty, which ties too often
// to order them.

extension Statistics {
    /// How many times the user forgot each card whose id is in `cards`, from
    /// the reviews in `log`, for the cards forgotten at least once, the most
    /// first: its reviews rated again, either way, but each way's first
    /// review, "New to me", which met it; an again on a learning step
    /// counts. A tie goes to the card whose last such again is the latest,
    /// and then to the lower id.
    ///
    /// A stub until #683 fills it: it counts no card yet.
    public static func forgotCounts(of log: [ReviewLogEntry], cards: Set<Int64>) -> [ForgotCount] {
        []
    }
}

/// How many times the user forgot a card, as `Statistics.forgotCounts`
/// counts it.
public struct ForgotCount: Sendable, Equatable {
    public let cardID: Int64
    /// Its reviews rated again that count, both ways together.
    public let times: Int
    /// When the last of them was answered.
    public let lastForgotAt: Date

    public init(cardID: Int64, times: Int, lastForgotAt: Date) {
        self.cardID = cardID
        self.times = times
        self.lastForgotAt = lastForgotAt
    }
}
