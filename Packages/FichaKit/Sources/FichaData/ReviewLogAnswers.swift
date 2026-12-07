import FichaCore

// What a card's review log in the Cards window names each entry, and what
// the key under its chart lists (ADR 0059): the review panel's three
// answers, never Anki's four ratings, which a review still stores.

/// What the user answered in a review, as a card's review log names it.
public enum ReviewLogAnswer: Sendable, Equatable, CaseIterable {
    /// "Forgot".
    case forgot
    /// "Kind of".
    case kindOf
    /// "Got it".
    case gotIt

    /// The answer the review log gives a review rated `rating`.
    public init(_ rating: Rating) {
        // Stub for the tests first (#687): the code round gives each rating
        // its answer.
        self = .forgot
    }
}

/// An item of the key under a card's review log chart.
public enum ReviewLogKeyItem: Sendable, Equatable {
    /// "Imported": an import from Anki brought the card in with its
    /// progress.
    case imported
    /// One of the three answers.
    case answer(ReviewLogAnswer)

    /// The key's items for a card whose review log holds `rows`, in their
    /// order.
    public static func items(of rows: [ReviewLogRow]) -> [ReviewLogKeyItem] {
        // Stub for the tests first (#687).
        []
    }
}

extension ReviewLogEntry.Kind {
    /// The answer the review log names this entry by, or nil for a
    /// placement, which nobody answered.
    public var answer: ReviewLogAnswer? {
        // Stub for the tests first (#687).
        nil
    }
}
