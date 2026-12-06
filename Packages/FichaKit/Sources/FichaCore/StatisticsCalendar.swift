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
    /// review at 3:00 counts for the day before, from 4:00. Placements, and
    /// entries of other cards, count for nothing.
    public static func reviewsByDay(
        of log: [ReviewLogEntry], cards: Set<Int64>, from firstDay: Date, through lastDay: Date, calendar: Calendar,
        dayStartsAtHour: Int
    ) -> [ReviewsOnADay] {
        var reviewsOn: [Date: Int] = [:]
        for entry in log where cards.contains(entry.cardID) && !entry.isPlacement {
            let day = calendar.calendarDay(ofFichasDayOf: entry.answeredAt, startingAt: dayStartsAtHour)
            reviewsOn[day, default: 0] += 1
        }
        var days: [ReviewsOnADay] = []
        var day = calendar.startOfDay(for: firstDay)
        while day <= lastDay {
            days.append(ReviewsOnADay(day: day, reviews: reviewsOn[day] ?? 0))
            let next = calendar.day(1, daysFrom: day)
            guard next > day else {
                break
            }
            day = next
        }
        return days
    }

    /// The calendar of the last `ReviewCalendar.weekCount` weeks of the
    /// reviews of the cards whose ids are `cards` in `log`, at `now`, by
    /// Ficha's days in `calendar`, which start at the hour
    /// `dayStartsAtHour`: a column a week, each from `calendar.firstWeekday`,
    /// as the Mac's region settings give it, the last holding today's
    /// Ficha's day, last, and no day after it.
    public static func reviewCalendar(
        of log: [ReviewLogEntry], cards: Set<Int64>, now: Date, calendar: Calendar, dayStartsAtHour: Int
    ) -> ReviewCalendar {
        let today = calendar.calendarDay(ofFichasDayOf: now, startingAt: dayStartsAtHour)
        let daysIntoItsWeek = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
        let firstDay = calendar.day(-(daysIntoItsWeek + 7 * (ReviewCalendar.weekCount - 1)), daysFrom: today)
        let days = reviewsByDay(
            of: log, cards: cards, from: firstDay, through: today, calendar: calendar, dayStartsAtHour: dayStartsAtHour)
        let weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        return ReviewCalendar(weeks: weeks, monthStarts: monthStarts(of: weeks, calendar: calendar))
    }

    /// The columns of `weeks` the window writes a month's name over, by the
    /// first day of each, by its month in `calendar`: each column whose first
    /// day's month isn't the one before's, and the first column too, unless
    /// the second starts a month, so the first month shown is named where
    /// its name has room.
    private static func monthStarts(of weeks: [[ReviewsOnADay]], calendar: Calendar) -> [Int: Date] {
        let firstDays = weeks.map { $0.first?.day }
        func startsAMonth(_ column: Int) -> Bool {
            guard column > 0, column < firstDays.count, let first = firstDays[column],
                let before = firstDays[column - 1]
            else {
                return false
            }
            return calendar.component(.month, from: first) != calendar.component(.month, from: before)
        }
        var starts: [Int: Date] = [:]
        for (column, first) in firstDays.enumerated() {
            guard let first, startsAMonth(column) || (column == 0 && !startsAMonth(1)) else {
                continue
            }
            starts[column] = first
        }
        return starts
    }
}

extension Calendar {
    /// The start of the calendar day `count` days from the one that starts
    /// at `day`, back when `count` is negative.
    fileprivate func day(_ count: Int, daysFrom day: Date) -> Date {
        // Foundation finds a date for every count of days from a day's start;
        // were there none, the day would stay, and `reviewsByDay` would stop.
        startOfDay(for: date(byAdding: .day, value: count, to: day) ?? day)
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
    /// The columns of `weeks`, by their place, that the window writes a
    /// month's name over, each with the day whose month it names, its first:
    /// those that start a month, and the first, unless the second starts
    /// one, by the calendar the days were counted in.
    public let monthStarts: [Int: Date]
    /// The reviews of the busiest day of `weeks`, 0 when none has any.
    private let busiest: Int

    /// The calendar of `weeks`, with a month's name over the columns
    /// `monthStarts` holds, none unless it's given.
    public init(weeks: [[ReviewsOnADay]], monthStarts: [Int: Date] = [:]) {
        self.weeks = weeks
        self.monthStarts = monthStarts
        busiest = weeks.joined().map(\.reviews).max() ?? 0
    }

    /// The green step of `day`'s cell: 0, gray, with no review, and else 1
    /// to 3, three times its reviews over the busiest day's of `weeks`,
    /// rounded up, so the busiest day is 3.
    public func level(of day: ReviewsOnADay) -> Int {
        guard day.reviews > 0, busiest > 0 else {
            return 0
        }
        return min(3, (3 * day.reviews + busiest - 1) / busiest)
    }

    /// A move through the days, as the arrow keys make it: a row is a
    /// weekday, so up and down go a day, and a column a week, so the side
    /// arrows go a week.
    public enum Move: Sendable {
        case dayBefore, dayAfter, weekBefore, weekAfter
    }

    /// The day `move` goes to from the one that starts at `day`: the day
    /// before or after it, or its weekday a week before or after it, or
    /// today, a week after a weekday today's week hasn't reached yet. A move
    /// past the first day or today stays on `day`. Today when `day` is nil
    /// or not in `weeks`, as the arrow keys start; nil only while `weeks`
    /// holds no day.
    public func day(_ move: Move, from day: Date?) -> ReviewsOnADay? {
        let days = Array(weeks.joined())
        guard let today = days.indices.last else {
            return nil
        }
        guard let day, let index = days.firstIndex(where: { $0.day == day }) else {
            return days[today]
        }
        let todaysWeek = days.count - (weeks.last?.count ?? 0)
        let target =
            switch move {
            case .dayBefore: index - 1
            case .dayAfter: index + 1
            case .weekBefore: index - 7
            case .weekAfter: index < todaysWeek ? min(index + 7, today) : index + 7
            }
        return days[days.indices.contains(target) ? target : index]
    }
}
