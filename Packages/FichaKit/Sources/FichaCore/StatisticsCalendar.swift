import Foundation

// The Statistics window's calendar of the days the user reviewed (#682,
// ADR 0058): each Ficha's day's reviews, a cell a day, a column a week, and
// a green that steps up with the reviews against the busiest day shown. No
// streak, goal or days in a row: a day with no review is gray, and nothing
// more.

extension Statistics {
    /// The reviews of the cards whose ids are `cards` in `log` on each
    /// Ficha's day from the one that starts on the calendar day `firstDay`
    /// through the one that starts on `lastDay`, each the start of its
    /// calendar day in `calendar`, in their order, a day with none too, with
    /// zero, by Ficha's days that start at the hour `dayStartsAtHour`: a
    /// review at 3:00 counts for the day before, from 4:00.
    ///
    /// A stub until #682 fills it: it lists no day yet.
    public static func reviewsByDay(
        of log: [ReviewLogEntry], cards: Set<Int64>, from firstDay: Date, through lastDay: Date, calendar: Calendar,
        dayStartsAtHour: Int
    ) -> [ReviewsOnADay] {
        []
    }

    /// The calendar of the last `ReviewCalendar.weekCount` weeks of the
    /// reviews of the cards whose ids are `cards` in `log`, at `now`, by
    /// Ficha's days in `calendar`, which start at the hour
    /// `dayStartsAtHour`: a column a week, each from `calendar.firstWeekday`,
    /// as the Mac's region settings give it, the last holding today's
    /// Ficha's day, last, and no day after it.
    ///
    /// A stub until #682 fills it: it holds no week yet.
    public static func reviewCalendar(
        of log: [ReviewLogEntry], cards: Set<Int64>, now: Date, calendar: Calendar, dayStartsAtHour: Int
    ) -> ReviewCalendar {
        ReviewCalendar(weeks: [])
    }
}

/// The reviews of a Ficha's day.
public struct ReviewsOnADay: Sendable, Equatable {
    /// The calendar day the Ficha's day starts on, as its start in the
    /// calendar it was counted by, which the window writes as "Tuesday,
    /// October 6".
    public let day: Date
    /// Its reviews, which the window calls answers.
    public let reviews: Int

    public init(day: Date, reviews: Int) {
        self.day = day
        self.reviews = reviews
    }
}

/// The calendar of the days the user reviewed, which the Statistics window
/// draws under its four numbers (#682).
public struct ReviewCalendar: Sendable, Equatable {
    /// How many weeks it shows.
    public static let weekCount = 12

    /// Its weeks, oldest first, each its days in order from the calendar's
    /// first weekday: seven each, but the last, which ends on today's
    /// Ficha's day.
    public let weeks: [[ReviewsOnADay]]

    public init(weeks: [[ReviewsOnADay]]) {
        self.weeks = weeks
    }

    /// The green step of `day`'s cell: 0, gray, with no review, and else 1
    /// to 3, three times its reviews over the busiest day's of `weeks`,
    /// rounded up, so the busiest day is 3.
    ///
    /// A stub until #682 fills it: every day is 0 yet.
    public func level(of day: ReviewsOnADay) -> Int {
        0
    }
}
