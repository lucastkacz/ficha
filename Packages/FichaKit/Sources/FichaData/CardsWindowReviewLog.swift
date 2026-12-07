import FichaCore

/// How the review log of the card the Cards window's detail shows shows: in
/// parts, its latest entries first (#696), and one way at a time while it
/// holds entries of both (#697, ADR 0061).
public struct ReviewLogPart: Sendable, Equatable {
    /// How many entries a part adds: the latest 20 as the log opens, and 20
    /// more with each Show More (provisional).
    public static let size = 20

    /// How many entries show.
    public let shown: Int
    /// How many entries the way shown holds, or the whole log while it holds
    /// one way's.
    public let total: Int
    /// The way shown while the log holds entries of both, or nil.
    public let way: Way?

    /// Whether Show More adds entries.
    public var offersMore: Bool {
        shown < total
    }

    /// Whether the log shows in parts, with its count: when the way shown
    /// holds more entries than a part.
    public var isInParts: Bool {
        total > Self.size
    }
}

extension CardsWindowState {
    /// How the detail's review log shows, while the detail shows a card
    /// whose review log was read.
    public var reviewLogPart: ReviewLogPart? {
        nil
    }

    /// Shows the 20 entries before those the review log shows, or what's
    /// left, as Show More does.
    public mutating func showMoreOfReviewLog() {}

    /// Shows the review log's entries of `way`, its latest 20, while it
    /// holds entries of both ways.
    public mutating func showReviewLog(of way: Way) {}
}
