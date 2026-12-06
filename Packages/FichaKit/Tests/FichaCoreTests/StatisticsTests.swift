import FichaCore
import Foundation
import Testing

/// Tests on what the Statistics window sums from the review log (ADR 0058),
/// over logs made by hand in Buenos Aires, in October 2026, whose Ficha's
/// day starts at 4:00 unless a test says otherwise: the four numbers (#675).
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
}
