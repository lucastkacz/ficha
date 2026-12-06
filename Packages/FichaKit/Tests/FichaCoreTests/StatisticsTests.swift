import FichaCore
import Foundation
import Testing

/// Tests on what the Statistics window sums from the review log (ADR 0058),
/// over logs made by hand in Buenos Aires, in October 2026, whose Ficha's
/// day starts at 4:00 unless a test says otherwise: the four numbers (#675),
/// the calendar of the days reviewed (#682), and how many times each card
/// was forgotten (#683).
struct StatisticsTests {
    let calendar: Calendar

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
    }

    /// The hour `hour`, and minute `minute`, of the day `day` of October
    /// 2026, by the tests' calendar.
    private func october(_ day: Int, at hour: Int, _ minute: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute)))
    }

    /// The start of the calendar day `day` of `month`, 2026, by `calendar`.
    private func midnight(of day: Int, month: Int = 10) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    }

    /// The reviews of the card `cardID`'s way `way`, each rated and answered
    /// as `answers` say, in their order, each answering the entry before it,
    /// as recording answers writes them: the first answers `after`, such as
    /// the placement an import gave the way, or none, as a new way's first
    /// review, "New to me", does.
    private func reviews(
        _ answers: [(Rating, Date)], cardID: Int64 = 1, way: Way = .frontFirst, after first: ReviewLogEntry? = nil
    ) -> [ReviewLogEntry] {
        var entries: [ReviewLogEntry] = []
        var answered = first?.uuid
        for (index, (rating, time)) in answers.enumerated() {
            let kind = Int(cardID) * 100 + (way == .frontFirst ? 0 : 50) + index
            let entry = review(
                rating, at: time, cardID: cardID, way: way, answering: answered, uuid: fixedID(at: time, kind: kind))
            entries.append(entry)
            answered = entry.uuid
        }
        return entries
    }

    /// The numbers of the cards `cards` over `log`, with Ficha's day
    /// starting at `hour`.
    private func numbers(of log: [ReviewLogEntry], cards: Set<Int64>, hour: Int = 4) -> StatisticsNumbers {
        Statistics.numbers(of: log, cards: cards, calendar: calendar, dayStartsAtHour: hour)
    }

    // Card 1 goes both ways; card 2 came from Anki with a placement, which
    // is no review, and its review after it is of a way already met.
    @Test(
        "the four numbers count a card's reviews both ways, a card once, and leave out placements and each way's first review from the share remembered",
        .bug(id: 675))
    func theFourNumbersCountBothWays() throws {
        let frontFirst = reviews([
            (.again, try october(6, at: 10)), (.good, try october(6, at: 11)), (.again, try october(6, at: 15)),
        ])
        let backFirst = reviews(
            [(.good, try october(6, at: 12)), (.hard, try october(6, at: 16))], way: .backFirst)
        let placed = ReviewLogEntry(
            placing: 2, on: Placement(interval: .days(10), due: try october(6, at: 9)), at: try october(1, at: 9),
            uuid: fixedID(at: try october(1, at: 9), kind: 299))
        let afterThePlacement = reviews([(.good, try october(6, at: 13))], cardID: 2, after: placed)
        let log = frontFirst + backFirst + [placed] + afterThePlacement

        let counted = numbers(of: log, cards: [1, 2])

        // Not first: card 1's good and again front first, its hard back
        // first, and card 2's good after its placement.
        #expect(counted == StatisticsNumbers(cardsSeen: 2, reviews: 6, remembered: 3, rememberedOf: 4, days: 1))
        #expect(counted.rememberedShare == 0.75)
    }

    // Arte holds cards 1 and 2, Historia cards 2 and 3: card 2 is in both
    // (#622). Card 4 is in neither.
    @Test(
        "a card in two decks counts in each deck, a deck alone counts its own cards, and both together count it once",
        .bug(id: 675))
    func aCardInTwoDecksCountsInEach() throws {
        let log =
            reviews([(.good, try october(6, at: 10))], cardID: 1)
            + reviews([(.good, try october(6, at: 11)), (.again, try october(6, at: 15))], cardID: 2)
            + reviews([(.easy, try october(6, at: 12))], cardID: 3)
            + reviews([(.good, try october(6, at: 13))], cardID: 4)
        let arte: Set<Int64> = [1, 2]
        let historia: Set<Int64> = [2, 3]

        let inArte = numbers(of: log, cards: arte)
        let inHistoria = numbers(of: log, cards: historia)
        let inBoth = numbers(of: log, cards: arte.union(historia))

        #expect(inArte == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 0, rememberedOf: 1, days: 1))
        #expect(inHistoria == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 0, rememberedOf: 1, days: 1))
        #expect(inBoth == StatisticsNumbers(cardsSeen: 3, reviews: 4, remembered: 0, rememberedOf: 1, days: 1))
    }

    // 23:00 on the 6th and 3:00 on the 7th are one Ficha's day from 4:00,
    // and two from midnight; 5:00 on the 8th starts another either way.
    @Test("the days count Ficha's days, so a review at 3:00 counts for the day before at 4:00", .bug(id: 675))
    func theDaysCountFichasDays() throws {
        let log = reviews([
            (.good, try october(6, at: 23)), (.good, try october(7, at: 3)), (.good, try october(8, at: 5)),
        ])

        let fromFour = numbers(of: log, cards: [1], hour: 4)
        let fromMidnight = numbers(of: log, cards: [1], hour: 0)

        #expect(fromFour.days == 2)
        #expect(fromMidnight.days == 3)
        #expect(fromFour.reviews == 3)
    }

    @Test(
        "a new way's first review is left out of the share remembered, which is none until a way already met is reviewed",
        .bug(id: 675))
    func theFirstReviewIsLeftOutOfTheShare() throws {
        let met = reviews([(.good, try october(6, at: 10))])
        let metBothWays = met + reviews([(.again, try october(6, at: 11))], way: .backFirst)
        let reviewedAgain = reviews([(.good, try october(6, at: 10)), (.again, try october(7, at: 10))])

        let afterMeeting = numbers(of: metBothWays, cards: [1])
        let afterForgetting = numbers(of: reviewedAgain, cards: [1])

        #expect(afterMeeting == StatisticsNumbers(cardsSeen: 1, reviews: 2, remembered: 0, rememberedOf: 0, days: 1))
        #expect(afterMeeting.rememberedShare == nil)
        #expect(afterForgetting == StatisticsNumbers(cardsSeen: 1, reviews: 2, remembered: 0, rememberedOf: 1, days: 2))
        #expect(afterForgetting.rememberedShare == 0)
    }

    // An import from Anki placed card 1 and brought no review.
    @Test("with no review, the numbers are zero and the share remembered is none, until a first review", .bug(id: 675))
    func noReviewCountsNothing() throws {
        let placed = ReviewLogEntry(
            placing: 1, on: Placement(interval: .days(10), due: try october(6, at: 9)), at: try october(1, at: 9),
            uuid: fixedID(at: try october(1, at: 9), kind: 199))
        let firstReview = reviews([(.good, try october(6, at: 10))], after: placed)

        let withNone = numbers(of: [placed], cards: [1])
        let withOne = numbers(of: [placed] + firstReview, cards: [1])

        #expect(withNone == .zero)
        #expect(withNone.rememberedShare == nil)
        #expect(withOne == StatisticsNumbers(cardsSeen: 1, reviews: 1, remembered: 1, rememberedOf: 1, days: 1))
    }

    // Card 3 is in no deck picked; card 2's placement is no review.
    @Test(
        "each Ficha's day has its reviews, a review at 3:00 counting for the day before, and a day with none is there with zero",
        .bug(id: 682))
    func eachDayHasItsReviews() throws {
        let placed = ReviewLogEntry(
            placing: 2, on: Placement(interval: .days(10), due: try october(8, at: 9)), at: try october(8, at: 9),
            uuid: fixedID(at: try october(8, at: 9), kind: 299))
        let log =
            reviews([(.good, try october(6, at: 10)), (.good, try october(7, at: 3))], cardID: 1) + [placed]
            + reviews([(.good, try october(8, at: 10))], cardID: 2, after: placed)
            + reviews([(.good, try october(8, at: 11))], cardID: 3)
        let first = try midnight(of: 5)
        let last = try midnight(of: 9)
        let days = try (5...9).map { try midnight(of: $0) }

        let inBoth = Statistics.reviewsByDay(
            of: log, cards: [1, 2], from: first, through: last, calendar: calendar, dayStartsAtHour: 4)
        let inOne = Statistics.reviewsByDay(
            of: log, cards: [1], from: first, through: last, calendar: calendar, dayStartsAtHour: 4)

        #expect(inBoth == zip(days, [0, 2, 0, 1, 0]).map { ReviewsOnADay(day: $0, reviews: $1) })
        #expect(inOne == zip(days, [0, 2, 0, 0, 0]).map { ReviewsOnADay(day: $0, reviews: $1) })
    }

    // At 2:00 on Thursday, October 29, today's Ficha's day is Wednesday's,
    // the 28th. Twelve weeks back from the week it's in start on Monday,
    // August 10, or on Sunday, August 9.
    @Test(
        "the calendar holds 12 weeks, each from the calendar's first weekday, the last ending on today's Ficha's day",
        .bug(id: 682))
    func theCalendarHoldsTwelveWeeks() throws {
        let log = reviews([(.good, try october(28, at: 10)), (.good, try october(29, at: 1))])
        let now = try october(29, at: 2)
        var fromMonday = calendar
        fromMonday.firstWeekday = 2
        var fromSunday = calendar
        fromSunday.firstWeekday = 1

        let mondays = Statistics.reviewCalendar(
            of: log, cards: [1], now: now, calendar: fromMonday, dayStartsAtHour: 4)
        let sundays = Statistics.reviewCalendar(
            of: log, cards: [1], now: now, calendar: fromSunday, dayStartsAtHour: 4)

        let monday = try midnight(of: 10, month: 8)
        let sunday = try midnight(of: 9, month: 8)
        let today = ReviewsOnADay(day: try midnight(of: 28), reviews: 2)
        #expect(mondays.weeks.count == ReviewCalendar.weekCount)
        #expect(mondays.weeks.map(\.count) == Array(repeating: 7, count: 11) + [3])
        #expect(mondays.weeks.first?.first?.day == monday)
        #expect(mondays.weeks.last?.last == today)
        #expect(sundays.weeks.map(\.count) == Array(repeating: 7, count: 11) + [4])
        #expect(sundays.weeks.first?.first?.day == sunday)
        #expect(sundays.weeks.last?.last == today)
        let days = mondays.weeks.flatMap { $0 }.map(\.day)
        let consecutive = zip(days, days.dropFirst()).allSatisfy { earlier, later in
            calendar.date(byAdding: .day, value: 1, to: earlier) == later
        }
        #expect(consecutive)
    }

    // From Monday on Wednesday, October 28, the first column starts on
    // Monday, August 10, and September and October start on the 7th's and
    // the 5th's. From Sunday on Wednesday, November 18, the first starts on
    // Sunday, August 30, and the second on September 6, which names
    // September, so August goes unnamed.
    @Test(
        "the calendar names a month over each column that starts one, and over the first unless the second starts one",
        .bug(id: 682))
    func theMonthsNameTheirColumns() throws {
        var fromMonday = calendar
        fromMonday.firstWeekday = 2
        var fromSunday = calendar
        fromSunday.firstWeekday = 1
        let november18 = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 10)))

        let mondays = Statistics.reviewCalendar(
            of: [], cards: [], now: try october(28, at: 10), calendar: fromMonday, dayStartsAtHour: 4)
        let sundays = Statistics.reviewCalendar(
            of: [], cards: [], now: november18, calendar: fromSunday, dayStartsAtHour: 4)

        #expect(
            mondays.monthStarts == [
                0: try midnight(of: 10, month: 8), 4: try midnight(of: 7, month: 9), 8: try midnight(of: 5),
            ])
        #expect(
            sundays.monthStarts == [
                1: try midnight(of: 6, month: 9), 5: try midnight(of: 4), 9: try midnight(of: 1, month: 11),
            ])
        #expect(ReviewCalendar(weeks: []).monthStarts.isEmpty)
    }

    // Each review is of a card of its own, met that day.
    @Test(
        "a day's green steps up to 3 with its reviews against the busiest day shown, and a day with none is gray",
        .bug(id: 682))
    func theGreenStepsUp() throws {
        let counts = [20: 1, 21: 2, 22: 3, 23: 6]
        var log: [ReviewLogEntry] = []
        for (day, count) in counts.sorted(by: { $0.key < $1.key }) {
            for index in 0..<count {
                let cardID = Int64(day * 10 + index)
                log += reviews([(.good, try october(day, at: 10 + index))], cardID: cardID)
            }
        }
        let cards = Set(log.map(\.cardID))

        let grid = Statistics.reviewCalendar(
            of: log, cards: cards, now: try october(28, at: 10), calendar: calendar, dayStartsAtHour: 4)

        let byDay = Dictionary(grid.weeks.flatMap { $0 }.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        var levels: [Int] = []
        for day in 20...24 {
            let date = try midnight(of: day)
            levels.append(grid.level(of: try #require(byDay[date], "October \(day) isn't in the calendar.")))
        }
        #expect(levels == [1, 1, 2, 3, 0])
    }

    @Test("with no review, the calendar's 12 weeks are there, every day gray", .bug(id: 682))
    func withNoReviewEveryDayIsGray() throws {
        let grid = Statistics.reviewCalendar(
            of: [], cards: [], now: try october(28, at: 10), calendar: calendar, dayStartsAtHour: 4)

        let days = grid.weeks.flatMap { $0 }
        let levels = days.map { grid.level(of: $0) }
        #expect(grid.weeks.count == ReviewCalendar.weekCount)
        #expect(days.allSatisfy { $0.reviews == 0 })
        #expect(levels.allSatisfy { $0 == 0 })
    }

    // Weeks from Sunday: today, Wednesday the 28th, ends the last, which
    // started on Sunday the 25th; the first starts on Sunday, August 9.
    @Test(
        "the arrow keys go a day up and down and a week sideways, to today from a weekday its week hasn't reached, and stay at the ends",
        .bug(id: 682))
    func theArrowKeysMoveThroughTheDays() throws {
        var fromSunday = calendar
        fromSunday.firstWeekday = 1
        let grid = Statistics.reviewCalendar(
            of: [], cards: [], now: try october(28, at: 10), calendar: fromSunday, dayStartsAtHour: 4)
        let firstDay = try midnight(of: 9, month: 8)
        let the21st = try midnight(of: 21)
        let the23rd = try midnight(of: 23)
        let the24th = try midnight(of: 24)
        let the25th = try midnight(of: 25)
        let the26th = try midnight(of: 26)
        let the27th = try midnight(of: 27)
        let today = try midnight(of: 28)

        func move(_ step: ReviewCalendar.Move, from day: Date?) -> Date? {
            grid.day(step, from: day).map(\.day)
        }

        #expect(move(.dayBefore, from: nil) == today)
        #expect(move(.dayBefore, from: today) == the27th)
        #expect(move(.dayAfter, from: the24th) == the25th)
        #expect(move(.weekBefore, from: today) == the21st)
        #expect(move(.weekAfter, from: the21st) == today)
        #expect(move(.weekAfter, from: the23rd) == today)
        #expect(move(.dayAfter, from: today) == today)
        #expect(move(.weekAfter, from: the26th) == the26th)
        #expect(move(.weekBefore, from: firstDay) == firstDay)
        #expect(move(.dayBefore, from: firstDay) == firstDay)
        #expect(ReviewCalendar(weeks: []).day(.dayAfter, from: today) == nil)
    }

    // Its first review, again, met the card; the next again was on its
    // first learning step.
    @Test(
        "a new way's first again doesn't count as forgotten, and an again on a learning step does", .bug(id: 683))
    func aLearningStepsAgainCounts() throws {
        let log = reviews([
            (.again, try october(6, at: 10)), (.again, try october(6, at: 11)), (.good, try october(6, at: 12)),
            (.good, try october(6, at: 16)),
        ])

        let forgotAt = try october(6, at: 11)

        let counts = Statistics.forgotCounts(of: log, cards: [1])

        #expect(counts == [ForgotCount(cardID: 1, times: 1, lastForgotAt: forgotAt)])
    }

    @Test("a card's agains both ways add up, each way's first left out", .bug(id: 683))
    func bothWaysAddUp() throws {
        let frontFirst = reviews([(.good, try october(6, at: 10)), (.again, try october(8, at: 10))])
        let backFirst = reviews(
            [(.again, try october(6, at: 11)), (.again, try october(6, at: 12)), (.good, try october(6, at: 13))],
            way: .backFirst)

        let lastForgotAt = try october(8, at: 10)

        let counts = Statistics.forgotCounts(of: frontFirst + backFirst, cards: [1])

        #expect(counts == [ForgotCount(cardID: 1, times: 2, lastForgotAt: lastForgotAt)])
    }

    // Cards 1, 2 and 4 were forgotten twice: card 2 last, and cards 1 and 4
    // at the same moment, on two devices. Card 3 once; card 5 never; card 6
    // is in no deck picked.
    @Test(
        "the cards forgotten most come first, a tie going to the card forgotten last, then to the lower id, and a card never forgotten isn't there",
        .bug(id: 683))
    func theMostForgottenComeFirst() throws {
        func forgotTwice(_ cardID: Int64, lastAt hour: Int) throws -> [ReviewLogEntry] {
            reviews(
                [(.good, try october(6, at: 8)), (.again, try october(6, at: 9)), (.again, try october(6, at: hour))],
                cardID: cardID)
        }
        let log =
            try forgotTwice(1, lastAt: 15) + forgotTwice(2, lastAt: 16) + forgotTwice(4, lastAt: 15)
            + forgotTwice(6, lastAt: 17)
            + reviews([(.good, try october(6, at: 8)), (.again, try october(6, at: 18))], cardID: 3)
            + reviews([(.good, try october(6, at: 8)), (.good, try october(7, at: 8))], cardID: 5)

        let counts = Statistics.forgotCounts(of: log, cards: [1, 2, 3, 4, 5])

        #expect(counts.map(\.cardID) == [2, 1, 4, 3])
        #expect(counts.map(\.times) == [2, 2, 2, 1])
    }
}
