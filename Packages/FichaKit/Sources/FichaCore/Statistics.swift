import Foundation

// What the Statistics window sums from the review log (ADR 0058), as pure
// functions over its entries and the cards of what's picked, passed in by
// id, so a card in several decks counts in each, and once in all of them:
// the four numbers (#675). Only reviews count, an import's reviews from
// another app too; a placement is no review. Days are Ficha's (ADR 0045).

/// The sums of the Statistics window, a namespace for its functions over the
/// review log.
public enum Statistics {
    /// The four numbers of the cards whose ids are `cards`, from the reviews
    /// in `log`, since its first, by Ficha's days in `calendar`, which start
    /// at the hour `dayStartsAtHour`: the cards with a review, every review,
    /// the reviews of a way already met that weren't rated again, out of all
    /// of those, and the Ficha's days with a review. A way's first review,
    /// "New to me", which met it, isn't one of a way already met. Entries of
    /// other cards, and placements, count for nothing.
    public static func numbers(
        of log: [ReviewLogEntry], cards: Set<Int64>, calendar: Calendar, dayStartsAtHour: Int
    ) -> StatisticsNumbers {
        let entries = log.filter { cards.contains($0.cardID) }
        let firstReviews = wayFirstReviews(in: entries)
        var seen: Set<Int64> = []
        var days: Set<Date> = []
        var reviews = 0
        var remembered = 0
        var rememberedOf = 0
        for (index, entry) in entries.enumerated() {
            guard case .review(let rating) = entry.kind else { continue }
            reviews += 1
            seen.insert(entry.cardID)
            days.insert(calendar.startOfFichasDay(for: entry.answeredAt, startingAt: dayStartsAtHour))
            guard !firstReviews.contains(index) else { continue }
            rememberedOf += 1
            if rating != .again {
                remembered += 1
            }
        }
        return StatisticsNumbers(
            cardsSeen: seen.count, reviews: reviews, remembered: remembered, rememberedOf: rememberedOf,
            days: days.count)
    }

    /// The places in `entries` of each way's first review, "New to me",
    /// which met it: the way's first entry, as the scheduler replays its log
    /// (`ReviewLogEntry.precedes(_:)`), when that entry is a review. A way
    /// whose first entry is a placement, which an import gave it with the
    /// other app's progress, was met there, so none of its reviews is its
    /// first.
    static func wayFirstReviews(in entries: [ReviewLogEntry]) -> Set<Int> {
        var firstEntries: [CardWay: Int] = [:]
        for (index, entry) in entries.enumerated() {
            if let first = firstEntries[entry.cardWay], entries[first].precedes(entry) {
                continue
            }
            firstEntries[entry.cardWay] = index
        }
        return Set(firstEntries.values.filter { !entries[$0].isPlacement })
    }
}

/// The Statistics window's four numbers, for All decks or one deck (#675).
public struct StatisticsNumbers: Sendable, Equatable {
    /// The cards with at least one review, either way, which the window
    /// labels cards seen.
    public let cardsSeen: Int
    /// Every review, which the window labels answers.
    public let reviews: Int
    /// The reviews of a way already met, its first review left out, not
    /// rated again.
    public let remembered: Int
    /// The reviews of a way already met, which `remembered` is a share of.
    public let rememberedOf: Int
    /// The Ficha's days with a review.
    public let days: Int

    public init(cardsSeen: Int, reviews: Int, remembered: Int, rememberedOf: Int, days: Int) {
        self.cardsSeen = cardsSeen
        self.reviews = reviews
        self.remembered = remembered
        self.rememberedOf = rememberedOf
        self.days = days
    }

    /// The numbers with no review: zero each.
    public static let zero = StatisticsNumbers(cardsSeen: 0, reviews: 0, remembered: 0, rememberedOf: 0, days: 0)

    /// The share remembered, from 0 to 1, `remembered` out of
    /// `rememberedOf`, or nil while there's no review of a way already met,
    /// which the window shows as a dash.
    public var rememberedShare: Double? {
        rememberedOf == 0 ? nil : Double(remembered) / Double(rememberedOf)
    }
}
