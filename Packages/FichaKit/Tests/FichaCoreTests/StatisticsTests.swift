import FichaCore
import Foundation
import Testing

/// Tests on what Statistics sums from the review log (ADR 0058),
/// over logs made by hand in Buenos Aires, in October 2026, whose Ficha's
/// day starts at 4:00 unless a test says otherwise: the four numbers (#675),
/// the calendar of a year's days reviewed (#682, #686), and how many times
/// each card was forgotten (#683).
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

    /// The start of the calendar day `day` of `month`, in `year`, by the
    /// tests' calendar.
    private func midnight(of day: Int, month: Int, year: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    /// The tests' calendar, its weeks starting on `firstWeekday`: 1 for
    /// Sunday, 2 for Monday.
    private func calendar(from firstWeekday: Int) -> Calendar {
        var calendar = calendar
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    // 2026 starts on a Thursday and ends on a Thursday: 4 days of 2025 before
    // it from Sunday, 3 from Monday. 2028, a leap year, starts on a Saturday
    // and ends on a Sunday: from Sunday, 6 days of 2027 before it and 6 of
    // 2029 after it, 54 columns.
    @Test(
        "the calendar holds a year, a column a week from January 1's week to December 31's, from Sunday or Monday, with no day of another year",
        .bug(id: 686),
        arguments: [(2026, 1, 53, 4, 2), (2026, 2, 53, 3, 3), (2028, 1, 54, 6, 6), (2028, 2, 53, 5, 0)])
    func theCalendarHoldsAYear(year: Int, firstWeekday: Int, columns: Int, before: Int, after: Int) throws {
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 10)))

        let grid = Statistics.reviewCalendar(
            of: [], cards: [], year: year, now: now, calendar: calendar(from: firstWeekday), dayStartsAtHour: 4)

        let slots = grid.weeks.flatMap { $0 }
        let days = grid.days.map(\.day)
        let consecutive = zip(days, days.dropFirst()).allSatisfy { earlier, later in
            calendar.date(byAdding: .day, value: 1, to: earlier) == later
        }
        #expect(grid.year == year)
        #expect(grid.weeks.count == columns)
        #expect(grid.weeks.allSatisfy { $0.count == 7 })
        #expect(slots.prefix(before).allSatisfy { $0 == nil })
        #expect(slots.suffix(after).allSatisfy { $0 == nil })
        #expect(slots.count == before + days.count + after)
        #expect(days.first == (try midnight(of: 1, month: 1, year: year)))
        #expect(days.last == (try midnight(of: 31, month: 12, year: year)))
        #expect(days.count == (year == 2028 ? 366 : 365))
        #expect(consecutive)
    }

    // A region may give a Hebrew, Islamic, Japanese or Buddhist calendar,
    // whose years and months aren't January to December: the calendar still
    // shows the Gregorian year, numbered as it is, from the region's first
    // weekday.
    @Test(
        "the calendar's year is the Gregorian one, January to December, whatever calendar the region gives",
        .bug(id: 686), arguments: [Calendar.Identifier.hebrew, .islamicUmmAlQura, .japanese, .buddhist])
    func theYearIsGregorianInAnyRegion(identifier: Calendar.Identifier) throws {
        var regions = Calendar(identifier: identifier)
        regions.timeZone = calendar.timeZone
        regions.firstWeekday = 2
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 10)))

        let grid = Statistics.reviewCalendar(
            of: [], cards: [], year: 2026, now: now, calendar: regions, dayStartsAtHour: 4)

        #expect(Statistics.year(ofFichasDayOf: now, calendar: regions, dayStartsAtHour: 4) == 2026)
        #expect(grid.weeks.count == 53)
        #expect(grid.weeks.flatMap { $0 }.prefix(3).allSatisfy { $0 == nil })
        #expect(grid.days.first?.day == (try midnight(of: 1, month: 1, year: 2026)))
        #expect(grid.days.last?.day == (try midnight(of: 31, month: 12, year: 2026)))
        #expect(grid.days.count == 365)
    }

    // 2026 from Monday: February 1 is a Sunday, so February's column is the
    // next, which starts on Monday the 2nd; March 1 too, Monday the 2nd.
    @Test(
        "the calendar names January over its first column, and each other month over the first column that starts in it",
        .bug(id: 686))
    func theMonthsNameTheirColumns() throws {
        let now = try october(28, at: 10)

        let grid = Statistics.reviewCalendar(
            of: [], cards: [], year: 2026, now: now, calendar: calendar(from: 2), dayStartsAtHour: 4)

        let named = grid.monthStarts.sorted { $0.key < $1.key }
        #expect(named.count == 12)
        #expect(named.first?.key == 0)
        #expect(named.first?.value == (try midnight(of: 1, month: 1, year: 2026)))
        #expect(named.map { calendar.component(.month, from: $0.value) } == Array(1...12))
        #expect(grid.monthStarts[5] == (try midnight(of: 2, month: 2, year: 2026)))
        #expect(ReviewCalendar.none.monthStarts.isEmpty)
    }

    // At 2:00 on January 1, 2027, the Ficha's day is still December 31,
    // 2026's.
    @Test(
        "a review at 2:00 on January 1 counts on December 31 of the year before, which is its first review's year",
        .bug(id: 686))
    func aReviewBeforeFourOnNewYearsDayIsTheYearBefore() throws {
        let newYear = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 2)))
        let later = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 10)))
        let log = reviews([(.good, newYear)]) + reviews([(.good, later)], cardID: 2)

        let in2026 = Statistics.reviewCalendar(
            of: log, cards: [1, 2], year: 2026, now: later, calendar: calendar, dayStartsAtHour: 4)
        let in2027 = Statistics.reviewCalendar(
            of: log, cards: [1, 2], year: 2027, now: later, calendar: calendar, dayStartsAtHour: 4)

        let lastOf2026 = in2026.days.last
        let firstOf2027 = in2027.days.first
        #expect(lastOf2026 == ReviewsOnADay(day: try midnight(of: 31, month: 12, year: 2026), reviews: 1))
        #expect(firstOf2027 == ReviewsOnADay(day: try midnight(of: 1, month: 1, year: 2027), reviews: 0))
        #expect(Statistics.firstYear(of: log, cards: [1, 2], calendar: calendar, dayStartsAtHour: 4) == 2026)
        #expect(Statistics.firstYear(of: log, cards: [2], calendar: calendar, dayStartsAtHour: 4) == 2027)
        #expect(Statistics.firstYear(of: log, cards: [3], calendar: calendar, dayStartsAtHour: 4) == nil)
        #expect(Statistics.year(ofFichasDayOf: newYear, calendar: calendar, dayStartsAtHour: 4) == 2026)
    }

    // Each review is of a card of its own, met that day. December 2025's
    // busiest day, of 12, isn't in 2026's calendar.
    @Test(
        "a day's green steps up to 3 with its reviews against the busiest day of the year shown, and a day with none is gray",
        .bug(id: 686))
    func theGreenStepsUpAgainstTheYearsBusiest() throws {
        var log: [ReviewLogEntry] = []
        func review(_ count: Int, on day: Date, from firstID: Int64) {
            for index in 0..<count {
                log += reviews([(.good, day + TimeInterval(index * 60))], cardID: firstID + Int64(index))
            }
        }
        let lastYear = try #require(calendar.date(from: DateComponents(year: 2025, month: 12, day: 20, hour: 10)))
        review(12, on: lastYear, from: 1000)
        for (day, count) in [20: 1, 21: 2, 22: 3, 23: 6] {
            review(count, on: try october(day, at: 10), from: Int64(day * 10))
        }
        let cards = Set(log.map(\.cardID))

        let grid = Statistics.reviewCalendar(
            of: log, cards: cards, year: 2026, now: try october(28, at: 10), calendar: calendar, dayStartsAtHour: 4)

        let byDay = Dictionary(grid.days.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        var levels: [Int] = []
        for day in 20...24 {
            let date = try midnight(of: day)
            levels.append(grid.level(of: try #require(byDay[date], "October \(day) isn't in the calendar.")))
        }
        #expect(levels == [1, 1, 2, 3, 0])
    }

    @Test("with no review, the year's days are there, every day gray", .bug(id: 686))
    func withNoReviewEveryDayIsGray() throws {
        let grid = Statistics.reviewCalendar(
            of: [], cards: [], year: 2026, now: try october(28, at: 10), calendar: calendar, dayStartsAtHour: 4)

        let levels = grid.days.map { grid.level(of: $0) }
        #expect(grid.days.count == 365)
        #expect(grid.days.allSatisfy { $0.reviews == 0 })
        #expect(levels.allSatisfy { $0 == 0 })
    }

    // At 2:00 on Thursday, October 29, today's Ficha's day is still
    // Wednesday the 28th's.
    @Test("the days after today's Ficha's day are still to come, today and the days before it aren't", .bug(id: 686))
    func theDaysAfterTodayAreToCome() throws {
        let grid = Statistics.reviewCalendar(
            of: [], cards: [], year: 2026, now: try october(29, at: 2), calendar: calendar, dayStartsAtHour: 4)

        let toCome = grid.days.filter { grid.isToCome($0) }.map(\.day)
        #expect(grid.today == (try midnight(of: 28)))
        #expect(toCome.first == (try midnight(of: 29)))
        #expect(toCome.last == (try midnight(of: 31, month: 12, year: 2026)))
        #expect(toCome.count == 64)
    }

    // 2026 from Sunday: its first week holds Thursday, January 1, to
    // Saturday the 3rd; its last, Sunday, December 27, to Thursday the 31st.
    @Test(
        "the arrow keys go a day up and down and a week sideways, to the year's first or last day from a weekday the first or last week doesn't hold, and stay at the ends",
        .bug(id: 686))
    func theArrowKeysMoveThroughTheYear() throws {
        let grid = Statistics.reviewCalendar(
            of: [], cards: [], year: 2026, now: try october(28, at: 10), calendar: calendar(from: 1),
            dayStartsAtHour: 4)
        let past = Statistics.reviewCalendar(
            of: [], cards: [], year: 2025, now: try october(28, at: 10), calendar: calendar(from: 1),
            dayStartsAtHour: 4)
        func day(_ day: Int, _ month: Int) throws -> Date {
            try midnight(of: day, month: month, year: 2026)
        }

        func move(_ step: ReviewCalendar.Move, from day: Date?) -> Date? {
            grid.day(step, from: day).map(\.day)
        }

        #expect(move(.dayBefore, from: nil) == (try day(28, 10)))
        #expect(move(.dayBefore, from: try day(28, 10)) == (try day(27, 10)))
        #expect(move(.dayAfter, from: try day(28, 10)) == (try day(29, 10)))
        #expect(move(.weekBefore, from: try day(28, 10)) == (try day(21, 10)))
        #expect(move(.weekAfter, from: try day(28, 10)) == (try day(4, 11)))
        #expect(move(.weekBefore, from: try day(4, 1)) == (try day(1, 1)))
        #expect(move(.weekBefore, from: try day(2, 1)) == (try day(2, 1)))
        #expect(move(.dayBefore, from: try day(1, 1)) == (try day(1, 1)))
        #expect(move(.weekAfter, from: try day(26, 12)) == (try day(31, 12)))
        #expect(move(.weekAfter, from: try day(30, 12)) == (try day(30, 12)))
        #expect(move(.dayAfter, from: try day(31, 12)) == (try day(31, 12)))
        #expect(past.day(.dayBefore, from: nil)?.day == (try midnight(of: 31, month: 12, year: 2025)))
        #expect(ReviewCalendar.none.day(.dayAfter, from: try day(28, 10)) == nil)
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
