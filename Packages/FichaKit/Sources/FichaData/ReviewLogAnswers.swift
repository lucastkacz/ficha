import FichaCore

// What a card's review log in the Cards window names each entry, and what
// the key under its chart lists (ADR 0059): the review panel's three
// answers, never Anki's four ratings, which a review still stores. Which
// answer and which items are the window's decision, so FichaData works them
// out here, and the app writes them with their words and colors.

/// What the user answered in a review, as a card's review log names it: the
/// review panel's three answers.
public enum ReviewLogAnswer: Sendable, Equatable, CaseIterable {
    /// "Forgot", in red: a review rated again.
    case forgot
    /// "Kind of", in the yellow of its button in the panel: a review rated
    /// hard.
    case kindOf
    /// "Got it", in green: a review rated good, or easy, which nothing on the
    /// Mac writes now, and which one stored before ADR 0039, or Ficha Dev's
    /// iPhone, still holds (provisional).
    case gotIt

    /// The answer the review log gives a review rated `rating`. A new card's
    /// first review reads as any other, though the panel names its buttons
    /// New to me, Kind of and Knew it then (provisional).
    public init(_ rating: Rating) {
        switch rating {
        case .again: self = .forgot
        case .hard: self = .kindOf
        case .good, .easy: self = .gotIt
        }
    }
}

/// An item of the key under a card's review log chart.
public enum ReviewLogKeyItem: Sendable, Equatable {
    /// "Imported", in gray: an import from Anki brought the card in with its
    /// progress.
    case imported
    /// One of the three answers.
    case answer(ReviewLogAnswer)

    /// The key's items for a card whose review log holds `rows`, in their
    /// order: Imported first, while one of them is a placement, and then the
    /// three answers, also those the card hasn't had, never a fourth.
    public static func items(of rows: [ReviewLogRow]) -> [ReviewLogKeyItem] {
        let answers = ReviewLogAnswer.allCases.map(ReviewLogKeyItem.answer)
        return rows.contains { $0.entry.isPlacement } ? [.imported] + answers : answers
    }
}

extension ReviewLogEntry.Kind {
    /// The answer the review log names this entry by, or nil for a
    /// placement, which nobody answered.
    public var answer: ReviewLogAnswer? {
        switch self {
        case .review(let rating): ReviewLogAnswer(rating)
        case .placement: nil
        }
    }

    /// The entry's item in the key under the chart, whose name VoiceOver
    /// gives its point and whose color it takes: its answer, or Imported for
    /// a placement.
    public var keyItem: ReviewLogKeyItem {
        answer.map(ReviewLogKeyItem.answer) ?? .imported
    }
}

extension CardsWindowState {
    /// The key under the review log's chart of the card the detail shows, as
    /// `ReviewLogKeyItem.items(of:)` lists it from its whole log, once it's
    /// read, also while the entries shown hold no placement (#696): the
    /// three answers alone until then, or when it couldn't be read.
    public var reviewLogKey: [ReviewLogKeyItem] {
        guard case .success(let rows)? = wholeReviewLog else {
            return ReviewLogKeyItem.items(of: [])
        }
        return ReviewLogKeyItem.items(of: rows)
    }
}
