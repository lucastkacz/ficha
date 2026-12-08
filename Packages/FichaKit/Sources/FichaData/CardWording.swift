import FichaCore
import Foundation

// How a card's detail says in words where the card is (#537), as the desktop
// mock's card pane says it: a new card in the reviews, that it's new; a card
// the user has seen, how many times, "Seen 3 times", and when it's back: now,
// at a time later today, or on a later day, "Back on Tue, Dec 15", with its
// year when it isn't this year's; or not while it's out of the reviews, new
// or not. Its days are Ficha's (ADR 0045). FSRS's numbers and the review log
// wait under Details, closed until the user opens it. Which words is the
// window's decision, so FichaData works them out here, and the app's views
// write them from the String Catalog, as a finish date's
// (`FinishDateWording.swift`), with a day or a time as the system's date
// formats write it. Statistics' list of every card says when the card is
// back under Back (#683), in shorter words (#705), so they're the row's
// (`CardRow.wording(at:calendar:dayStartsAtHour:)`), which both call; the
// list says instead whether a card out of the reviews is flagged or set
// aside, and sorts by the time it's back (`StatisticsBack.swift`).

extension CardRow {
    /// How a card's detail says where the card is, in words.
    public enum Wording: Sendable, Hashable {
        /// When a card is back, the sooner of its ways when it goes both
        /// ways.
        public enum Back: Sendable, Hashable {
            /// It's due now.
            case now
            /// Later in today's Ficha's day, at this time.
            case today(at: Date)
            /// On a later Ficha's day, as the start of the calendar day it
            /// starts on, in the engine's calendar, which the app writes with
            /// its weekday, month and day, "Back on Tue, Dec 15", and its
            /// year too unless `inThisYear`: whether that day is in the year
            /// of today's Ficha's day.
            case on(Date, inThisYear: Bool)
            /// Not while it's out of the user's reviews, flagged or set aside,
            /// which the detail says above the card.
            case outOfReviews
        }

        /// A new card in the user's reviews, which waits its turn in the
        /// queue, as its tile in the grid says.
        case new
        /// A card the user has seen this many times, either way, as
        /// `CardRow.reviews` counts them, back when `back` says. None for a
        /// card an import placed with its progress, which nobody reviewed in
        /// Ficha since, and for a new card out of the user's reviews, which
        /// waits no turn while it's out.
        case seen(times: Int, back: Back)
    }
}

extension CardRow {
    /// How a card's detail, and Statistics' list (#683), say
    /// where the card in this row is, in words, at `now`, by Ficha's days in
    /// `calendar`, which start at the hour `dayStartsAtHour`: new while its
    /// front-first way is, as its tile says (`Tile.Mark.new`), since its
    /// back-first way comes only after, and it's in the user's reviews; and
    /// otherwise seen as many times as `reviews` counts, and back now while a
    /// way of it is due, as its tile's dot says, later today at its sooner
    /// way's due time, while that time falls in today's Ficha's day, or else
    /// on the calendar day that time's Ficha's day starts on; or not while
    /// it's out of the user's reviews.
    public func wording(at now: Date, calendar: Calendar, dayStartsAtHour: Int) -> Wording {
        if case .new = frontFirst.standing, case .inReviews = cardStanding {
            return .new
        }
        return .seen(times: reviews, back: back(at: now, calendar: calendar, dayStartsAtHour: dayStartsAtHour))
    }

    /// When the card is back, as `wording(at:calendar:dayStartsAtHour:)`
    /// says it.
    private func back(at now: Date, calendar: Calendar, dayStartsAtHour: Int) -> Wording.Back {
        guard case .inReviews = cardStanding, let due = soonerDue else {
            return .outOfReviews
        }
        if isDue(at: now) {
            return .now
        }
        let today = calendar.calendarDay(ofFichasDayOf: now, startingAt: dayStartsAtHour)
        let day = calendar.calendarDay(ofFichasDayOf: due, startingAt: dayStartsAtHour)
        guard day != today else {
            return .today(at: due)
        }
        return .on(day, inThisYear: calendar.isDate(day, equalTo: today, toGranularity: .year))
    }

    /// When the sooner of its ways is due, while the card is in the user's
    /// reviews and a way of it isn't new; nil otherwise.
    var soonerDue: Date? {
        [frontFirst.due, backFirst?.due].compactMap(\.self).min()
    }
}

extension CardsWindowState {
    /// How the detail says where the card in `row` is, in words, from the
    /// engine's time when the window read the cards, by Ficha's days, which
    /// start at the hour `dayStartsAtHour` the window read with them
    /// (`CardRow.wording(at:calendar:dayStartsAtHour:)`).
    public func wording(of row: CardRow) -> CardRow.Wording {
        row.wording(at: now, calendar: engine.calendar, dayStartsAtHour: dayStartsAtHour)
    }

    /// Opens Details in the detail of a card, with FSRS's numbers and the
    /// review log, or closes it when `isOpen` is false. It starts closed, and
    /// the window keeps it as it is from card to card while it's open.
    public mutating func setDetailsOpen(_ isOpen: Bool) {
        isDetailsOpen = isOpen
    }
}
