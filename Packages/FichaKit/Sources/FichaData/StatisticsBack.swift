import FichaCore
import Foundation

// What Statistics' list says of a card under Back (#683, ADR
// 0058), and the order that column sorts in: a card in the user's reviews
// that they met is back when a card's detail in the Cards window says it
// is (`CardRow.Wording.Back`), in shorter words (#705), and a new one
// waits its turn; a card out of the reviews is flagged or set aside, which
// the list says, since no box above the card says why, as the detail's
// does.

extension StatisticsState.CardLine {
    /// When a line's card is back, as the list's Back says it.
    public enum Back: Sendable, Hashable {
        /// In the user's reviews, met: back when a card's detail in the
        /// Cards window says it is, now, later today or on a later day.
        case inReviews(CardRow.Wording.Back)
        /// New, in the user's reviews, waiting its turn in the queue.
        case new
        /// Flagged, out of the user's reviews until it's fixed, new or not.
        case flagged
        /// Set aside, on its own or with its decks, out of the user's
        /// reviews until it's put back, new or not.
        case setAside

        /// When the card in `row` is back, at `now`, by Ficha's days in
        /// `calendar`, which start at the hour `dayStartsAtHour`, as
        /// `CardRow.wording(at:calendar:dayStartsAtHour:)` says it while
        /// it's in the user's reviews, and where it stands otherwise.
        init(of row: CardRow, at now: Date, calendar: Calendar, dayStartsAtHour: Int) {
            switch row.cardStanding {
            case .flagged:
                self = .flagged
            case .buried, .setAside:
                self = .setAside
            case .inReviews:
                switch row.wording(at: now, calendar: calendar, dayStartsAtHour: dayStartsAtHour) {
                case .new: self = .new
                case .seen(_, let back): self = .inReviews(back)
                }
            }
        }
    }

    /// Where a line sorts when the list sorts by Back: the cards met in the
    /// user's reviews by the time they're back, the soonest first, so those
    /// due now come before those back later today, and those before the
    /// ones back on a later day, at whatever hour Ficha's day starts; then
    /// new cards, flagged cards and the cards set aside. Two lines sort
    /// alike only when both hold. Our own order.
    public struct BackOrder: Sendable, Hashable, Comparable {
        /// The kind of line: 0 met in the reviews, 1 new, 2 flagged, 3 set
        /// aside.
        let rank: Int
        /// When a card met in the reviews is due, its sooner way, or
        /// `distantFuture` while neither way has a time; `distantPast` for
        /// the others, which no time sorts.
        let due: Date

        /// Where a line that says `back` sorts, its card's sooner way due
        /// at `due`, while it's in the user's reviews.
        public init(of back: Back, due: Date?) {
            switch back {
            case .inReviews:
                rank = 0
                self.due = due ?? .distantFuture
            case .new:
                rank = 1
                self.due = .distantPast
            case .flagged:
                rank = 2
                self.due = .distantPast
            case .setAside:
                rank = 3
                self.due = .distantPast
            }
        }

        public static func < (lhs: Self, rhs: Self) -> Bool {
            (lhs.rank, lhs.due) < (rhs.rank, rhs.due)
        }
    }
}
