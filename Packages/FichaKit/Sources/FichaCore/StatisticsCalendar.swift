import Foundation

// Statistics' calendar of the days the user reviewed (#682, ADR 0058): a
// calendar year, January to December (#686, ADR 0060), each Ficha's day's
// reviews, a cell a day, a column a week, and a green that steps up with the
// reviews against the busiest day of the year shown. No streak, goal or days
// in a row: a day with no review is gray, and nothing more.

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

    /// The calendar of the year `year` of the reviews of the cards whose
    /// ids are `cards` in `log`, by Ficha's days in `calendar`, which start
    /// at the hour `dayStartsAtHour` (#686): a column a week, each from
    /// `calendar.firstWeekday`, as the Mac's region settings give it, from
    /// the week that holds January 1 to the one that holds December 31, 53
    /// columns or 54, with no day of another year in them, and a day still
    /// to come after today's Ficha's day, at `now`, with no review. The year
    /// is the Gregorian calendar's, January to December, whatever calendar
    /// the Mac's region gives `calendar`, whose time zone and first weekday
    /// it keeps (`Calendar.gregorianTwin`).
    public static func reviewCalendar(
        of log: [ReviewLogEntry], cards: Set<Int64>, year: Int, now: Date, calendar: Calendar, dayStartsAtHour: Int
    ) -> ReviewCalendar {
        let calendar = calendar.gregorianTwin
        let today = calendar.calendarDay(ofFichasDayOf: now, startingAt: dayStartsAtHour)
        guard let firstDay = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
            let lastDay = calendar.date(from: DateComponents(year: year, month: 12, day: 31))
        else {
            // Foundation finds both days of any year in the Gregorian
            // calendar: were there none, the calendar would be wrong.
            preconditionFailure("The Gregorian calendar has no January 1 or December 31 in \(year).")
        }
        let days = reviewsByDay(
            of: log, cards: cards, from: firstDay, through: calendar.startOfDay(for: lastDay), calendar: calendar,
            dayStartsAtHour: dayStartsAtHour)
        let daysBefore = (calendar.component(.weekday, from: firstDay) - calendar.firstWeekday + 7) % 7
        let slots: [ReviewsOnADay?] = Array(repeating: nil, count: daysBefore) + days.map(Optional.some)
        let filled = slots + Array(repeating: nil, count: (7 - slots.count % 7) % 7)
        let weeks = stride(from: 0, to: filled.count, by: 7).map { Array(filled[$0..<$0 + 7]) }
        return ReviewCalendar(
            year: year, weeks: weeks, monthStarts: monthStarts(of: weeks, calendar: calendar), today: today)
    }

    /// The calendar year of the Ficha's day `date` is in, the Gregorian
    /// calendar's, in `calendar`'s time zone, as its days start at the hour
    /// `dayStartsAtHour`: a review at 2:00 on January 1 is in the year
    /// before.
    public static func year(ofFichasDayOf date: Date, calendar: Calendar, dayStartsAtHour: Int) -> Int {
        let calendar = calendar.gregorianTwin
        return calendar.component(.year, from: calendar.calendarDay(ofFichasDayOf: date, startingAt: dayStartsAtHour))
    }

    /// The year of the first review of the cards whose ids are `cards` in
    /// `log`, by Ficha's days, as `year(ofFichasDayOf:calendar:dayStartsAtHour:)`
    /// says it, which the calendar goes back to and no further; nil while
    /// they have none. A placement is no review.
    public static func firstYear(
        of log: [ReviewLogEntry], cards: Set<Int64>, calendar: Calendar, dayStartsAtHour: Int
    ) -> Int? {
        log.filter { cards.contains($0.cardID) && !$0.isPlacement }
            .map { year(ofFichasDayOf: $0.answeredAt, calendar: calendar, dayStartsAtHour: dayStartsAtHour) }
            .min()
    }

    /// The columns of `weeks` the window writes a month's name over, by the
    /// first day of each that's drawn, of the year: each column whose first
    /// day's month isn't the one before's, and the first column, which
    /// holds January 1, so each month is named over the first column that
    /// starts in it, and January over the first.
    private static func monthStarts(of weeks: [[ReviewsOnADay?]], calendar: Calendar) -> [Int: Date] {
        let firstDays = weeks.map { $0.lazy.compactMap(\.self).first?.day }
        var starts: [Int: Date] = [:]
        for (column, first) in firstDays.enumerated() {
            guard let first else { continue }
            let before = column > 0 ? firstDays[column - 1] : nil
            if let before, calendar.component(.month, from: first) == calendar.component(.month, from: before) {
                continue
            }
            starts[column] = first
        }
        return starts
    }
}

extension Calendar {
    /// The Gregorian calendar with this one's time zone, locale, first
    /// weekday and least days in a first week, so a region that gives a
    /// Hebrew, Islamic, Japanese or Buddhist calendar still sees a year from
    /// January to December, numbered as the Gregorian calendar numbers it.
    var gregorianTwin: Calendar {
        guard identifier != .gregorian else { return self }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        gregorian.locale = locale
        gregorian.firstWeekday = firstWeekday
        gregorian.minimumDaysInFirstWeek = minimumDaysInFirstWeek
        return gregorian
    }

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

/// The calendar of a year's days the user reviewed, January to December,
/// which Statistics draws under its four numbers (#682, #686).
public struct ReviewCalendar: Sendable, Equatable {
    /// The year it shows.
    public let year: Int
    /// Its weeks, oldest first, each seven slots, its days in order from the
    /// calendar's first weekday: a day of another year, in the first week
    /// and the last, is nil, which the window doesn't draw.
    public let weeks: [[ReviewsOnADay?]]
    /// The columns of `weeks`, by their place, that the window writes a
    /// month's name over, each with the day whose month it names, its first:
    /// the first column, and each whose first day starts a month, by the
    /// calendar the days were counted in.
    public let monthStarts: [Int: Date]
    /// The start of the calendar day today's Ficha's day starts on, as the
    /// calendar was counted: a day after it is still to come.
    public let today: Date
    /// The reviews of the busiest day of the year, 0 when none has any.
    private let busiest: Int

    /// The calendar of `year`, of `weeks`, with a month's name over the
    /// columns `monthStarts` holds, none unless it's given, counted on
    /// `today`.
    public init(year: Int, weeks: [[ReviewsOnADay?]], monthStarts: [Int: Date] = [:], today: Date) {
        self.year = year
        self.weeks = weeks
        self.monthStarts = monthStarts
        self.today = today
        busiest = weeks.joined().compactMap { $0?.reviews }.max() ?? 0
    }

    /// No calendar, with no day, as Statistics holds before it first reads.
    public static let none = ReviewCalendar(year: 0, weeks: [], today: .distantPast)

    /// The year's days, January 1 to December 31, in order.
    public var days: [ReviewsOnADay] {
        weeks.joined().compactMap(\.self)
    }

    /// Whether `day` is still to come: after today's Ficha's day, which the
    /// window draws empty and fainter, and says only the date of.
    public func isToCome(_ day: ReviewsOnADay) -> Bool {
        day.day > today
    }

    /// The green step of `day`'s cell: 0, gray, with no review, and else 1
    /// to 3, three times its reviews over the busiest day's of the year,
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

    /// The day the arrow keys start from: today, while the year holds it,
    /// and else the year's last day; nil while it holds no day.
    public var firstRinged: ReviewsOnADay? {
        let days = days
        return days.first { $0.day == today } ?? days.last
    }

    /// The day `move` goes to from the one that starts at `day`: the day
    /// before or after it, or its weekday a week before or after it, or
    /// the year's first or last day, a week before or after a weekday the
    /// first or the last week doesn't hold. A move past the year's first or
    /// last day stays on `day`. `firstRinged` when `day` is nil or not in
    /// the year; nil only while it holds no day.
    public func day(_ move: Move, from day: Date?) -> ReviewsOnADay? {
        let days = days
        guard let last = days.indices.last else {
            return nil
        }
        guard let day, let index = days.firstIndex(where: { $0.day == day }) else {
            return firstRinged
        }
        let firstWeek = weeks.first?.compactMap(\.self).count ?? 0
        let lastWeek = days.count - (weeks.last?.compactMap(\.self).count ?? 0)
        let target =
            switch move {
            case .dayBefore: index - 1
            case .dayAfter: index + 1
            case .weekBefore: index >= firstWeek ? max(index - 7, 0) : index - 7
            case .weekAfter: index < lastWeek ? min(index + 7, last) : index + 7
            }
        return days[days.indices.contains(target) ? target : index]
    }
}
