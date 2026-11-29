import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the reviews a day (ADR 0046): at most 20 reviews of graduated
/// cards a day, by Ficha's day, unless the settings say another number or no
/// limit, so that coming back after a break looks like a normal day. Every
/// card is met at 9 in the morning of Wednesday the 14th of October 2026, in
/// Buenos Aires, rated easy, so it graduates, due again in about two weeks,
/// and Lucas comes back thirteen weeks later, at 9 on Wednesday the 13th of
/// January 2027, with every one of them due.
struct ReviewsADayTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    /// When Lucas comes back: 9 in the morning, 13 weeks after he met the
    /// cards.
    let dayBack: Date

    init() throws {
        calendar = try buenosAiresCalendar()
        let start = try morning(of: 14, in: calendar)
        time = ManualTimeSource(now: start)
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        // Buenos Aires keeps one offset all year, so 13 weeks are 91 days of
        // 24 hours.
        dayBack = start + days(13 * 7)
    }

    @Test(
        "after 13 weeks away, with 78 graduated cards due and the reviews a day at 20, the first Ficha day brings 20 of them, a lapse included, then the lapse's relearning step, and the other 58 stay due with their due times",
        .bug(id: 460))
    func theDayBackBringsTwenty() throws {
        let cards = try graduatedCards(78)
        time.move(to: dayBack)
        let before = try standings(of: cards)

        let firstPasses = try reviewEverything(.defaults, lapsingTheFirst: true)
        let lapsed = try #require(firstPasses.first)
        time.advance(by: hours(1))
        let relearning = try reviewEverything(.defaults)

        #expect(firstPasses.count == 20)
        #expect(firstPasses.allSatisfy { $0.isReview })
        #expect(relearning == [.review(lapsed.card)])
        let reviewed = Set(firstPasses.map(\.card.id))
        let waiting = cards.filter { !reviewed.contains($0.id) }
        #expect(waiting.count == 58)
        #expect(try standings(of: waiting) == before.filter { !reviewed.contains($0.key) })
        #expect(try waiting.allSatisfy { try isDue($0) })
    }

    @Test("the next Ficha day brings 20 more, from 4:00 and not before", .bug(id: 460))
    func theNextDayBringsTwentyMore() throws {
        let cards = try graduatedCards(78)
        time.move(to: dayBack)
        let firstDay = Set(try reviewEverything(.defaults).map(\.card.id))

        // 3:59 the next morning is still the day back, by Ficha's day.
        time.move(to: dayBack + days(1) - hours(5) - minutes(1))
        let atThreeFiftyNine = try reviewEverything(.defaults)
        time.move(to: dayBack + days(1) - hours(5))
        let secondDay = try reviewEverything(.defaults)

        #expect(firstDay.count == 20)
        #expect(atThreeFiftyNine.isEmpty)
        #expect(secondDay.count == 20)
        #expect(secondDay.allSatisfy { $0.isReview && !firstDay.contains($0.card.id) })
        #expect(cards.count - firstDay.count - secondDay.count == 38)
    }

    @Test(
        "no new card comes while a graduated card due waits for another day, and once none waits, new cards come at the pace again",
        .bug(id: 460))
    func newCardsWaitUntilNoneWaits() throws {
        try graduatedCards(25)
        let new = try ["ubuntu", "petricor", "serendipia"].map { try newCard($0, in: engine) }
        time.move(to: dayBack)

        let firstDay = try reviewEverything(.defaults)
        time.move(to: dayBack + days(1))
        let secondDay = try reviewEverything(.defaults)

        #expect(firstDay.count == 20)
        #expect(firstDay.allSatisfy { $0.isReview })
        #expect(secondDay.filter(\.isReview).count == 5)
        // Steady's two new cards a day, in the order they came in.
        #expect(secondDay.filter(\.isNew) == [.new(new[0]), .new(new[1])])
    }

    // Ubuntu was met two days before the day back, so it's the way closest
    // to being due, ahead of the 20 just reviewed, which wait weeks now.
    @Test(
        "See more brings the cards held back past the reviews a day, in today's order, then reviews ahead, and never a new card",
        .bug(id: 460))
    func seeMoreBringsTheHeldBack() throws {
        let cards = try graduatedCards(23)
        try newCard("petricor", in: engine)
        time.move(to: dayBack - days(2))
        let ubuntu = try newCard("ubuntu", in: engine)
        try meetEasily(ubuntu)
        time.move(to: dayBack)
        let reviewed = Set(try reviewEverything(.defaults).filter(\.isReview).map(\.card.id))
        let heldBack = try inTodaysOrder(cards.filter { !reviewed.contains($0.id) })

        let panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(.defaults), settings: .defaults)

        #expect(reviewed.count == 20)
        #expect(heldBack.count == 3)
        #expect(panel.cards.isEmpty)
        #expect(Array(panel.moreCards.prefix(4)) == heldBack.map { PanelCard.review($0) } + [.reviewAhead(ubuntu)])
        #expect(panel.moreCards.count == 5)
        #expect(!panel.moreCards.contains { $0.isNew })
    }

    @Test(
        "the menu counts what Review now brings today: 20 due and 58 waiting on the day back, and 0 due and 58 waiting once the 20 are reviewed",
        .bug(id: 460))
    func theMenuCountsTodaysReviews() throws {
        try graduatedCards(78)
        time.move(to: dayBack)
        let before = try engine.progress(.defaults)

        try reviewEverything(.defaults)

        #expect(before.due == 20)
        #expect(before.waiting == 58)
        let after = try engine.progress(.defaults)
        #expect(after.due == 0)
        #expect(after.waiting == 58)
    }

    @Test(
        "the iPhone's planned appearances stop at the reviews a day, and start again as Ficha's next day starts, at 4:00",
        .bug(id: 460))
    func plannedAppearancesWaitForTheNextDay() throws {
        var settings = ReviewSettings.defaults
        settings.activeHours = try #require(ActiveHours(from: 0, to: 24))
        try graduatedCards(25)
        time.move(to: dayBack)
        let beforeTheReviews = try engine.upcomingAppearances(settings).first

        let reviewed = Set(try reviewEverything(settings).map(\.card.id))
        let planned = try engine.upcomingAppearances(settings)

        #expect(beforeTheReviews?.time == dayBack)
        #expect(beforeTheReviews?.cards.count == 5)
        #expect(reviewed.count == 20)
        let next = try #require(planned.first)
        #expect(next.time == dayBack + days(1) - hours(5))
        #expect(next.cards.count == 5)
        #expect(next.cards.allSatisfy { $0.isReview && !reviewed.contains($0.card.id) })
    }

    @Test(
        "with no limit, the day back brings every one of the 78 due, as Ficha did before, and the menu counts them all",
        .bug(id: 460))
    func noLimitBringsTheWall() throws {
        var settings = ReviewSettings.defaults
        settings.reviewsADay = nil
        try graduatedCards(78)
        time.move(to: dayBack)
        let before = try engine.progress(settings)

        let brought = try reviewEverything(settings)

        #expect(before.due == 78)
        #expect(before.waiting == 0)
        #expect(brought.count == 78)
    }

    /// Makes `count` cards, "palabra 1" on, and meets each now, rated easy,
    /// so it graduates, due again in about two weeks; returns them in the
    /// order they came in.
    @discardableResult
    private func graduatedCards(_ count: Int) throws -> [Card] {
        try (1...count).map { number in
            let card = try newCard("palabra \(number)", in: engine)
            try meetEasily(card)
            return card
        }
    }

    /// Records the first review of a card's new way, front first, rated
    /// easy, from review now: it graduates, due days later.
    private func meetEasily(_ card: Card) throws {
        try engine.record(
            .review(.easy), of: card.id, responseTime: .seconds(8), trigger: .reviewNow, settings: .defaults)
    }

    /// Goes through review now until it brings nothing more, as Lucas does
    /// on the day back, with `settings`: each card it brings rated good, but
    /// the very first, rated again when `lapsingTheFirst` says so; returns
    /// the cards it brought, in order.
    @discardableResult
    private func reviewEverything(_ settings: ReviewSettings, lapsingTheFirst: Bool = false) throws -> [PanelCard] {
        var brought: [PanelCard] = []
        // More passes than any test needs, so that a test whose review now
        // never runs dry fails rather than hangs.
        for _ in 0..<100 {
            let cards = try engine.reviewNow(settings)
            guard !cards.isEmpty else {
                return brought
            }
            for card in cards {
                let rating: Rating = lapsingTheFirst && brought.isEmpty ? .again : .good
                try engine.record(
                    .review(rating), of: card.card.id, way: card.way, responseTime: .seconds(4), trigger: .reviewNow,
                    settings: settings)
                brought.append(card)
            }
        }
        Issue.record("Review now kept bringing cards after 100 passes")
        return brought
    }

    /// Where each card's front-first way stands, by the card's id.
    private func standings(of cards: [Card]) throws -> [Int64: WayStanding] {
        let scheduler = ReviewSettings.defaults.scheduler
        return try Dictionary(
            uniqueKeysWithValues: cards.map { ($0.id, try engine.standing(of: $0.id, with: scheduler)) })
    }

    /// Whether a card's front-first way is due now.
    private func isDue(_ card: Card) throws -> Bool {
        try engine.standing(of: card.id, with: ReviewSettings.defaults.scheduler).isDue(at: time.now)
    }

    /// `cards`, each due and graduated, in the order review now brings them:
    /// shortest interval first, then the longest overdue, then in the order
    /// they came in.
    private func inTodaysOrder(_ cards: [Card]) throws -> [Card] {
        let scheduler = ReviewSettings.defaults.scheduler
        let sorted = try cards.enumerated().map { order, card in
            let standing = try engine.standing(of: card.id, with: scheduler)
            let interval = try #require(standing.interval)
            let due = try #require(standing.due)
            return (card: card, interval: interval, due: due, order: order)
        }
        return sorted.sorted { ($0.interval, $0.due, $0.order) < ($1.interval, $1.due, $1.order) }.map(\.card)
    }
}

extension PanelCard {
    /// Whether the panel brings the card as due, for a review.
    fileprivate var isReview: Bool {
        if case .review = self { true } else { false }
    }

    /// Whether the panel brings the card as new, for its first review.
    fileprivate var isNew: Bool {
        if case .new = self { true } else { false }
    }
}
