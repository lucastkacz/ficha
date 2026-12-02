import FichaCore
import Foundation
import Testing

/// The reviews a day's rule (ADR 0046) over generated cases, each from its
/// own seed, so a case that fails comes out the same when it runs again: at
/// 15:00 in Buenos Aires, cards in Lucas's reviews or set aside, some going
/// both ways, imported graduated with their due times, and reviews from
/// yesterday and today, lapses, relearning steps, first reviews and learning
/// steps among them, with a reviews a day of none, 0 to 5 or 20.
struct ReviewsADayRuleTests {
    @Test(
        "in every generated case, review now, the menu's counts and the iPhone's plan bring no more graduated ways a Ficha day than the reviews a day leave, counting every review of a graduated way in the log, and no new way while a graduated way due, either way, waits for another day",
        .bug(id: 460), .timeLimit(.minutes(1)), arguments: 0..<200)
    func theRuleHolds(seed: Int) throws {
        let generated = try GeneratedCase(seed: seed)
        let settings = generated.settings
        let now = generated.now
        let calendar = generated.calendar
        let cards = CardsInReviews(generated.cards, log: generated.log)
        let left = settings.reviewsADay.map { max(0, $0 - generated.graduatedReviewsToday) } ?? Int.max
        let graduatedDue = try generated.graduatedDue(by: now)
        let expectedDue = try generated.stepsDue(by: now) + min(graduatedDue, left)
        let expectedWaiting = max(0, graduatedDue - left)

        let today = try settings.dueToday(cards: cards, now: now, calendar: calendar)
        let picked = try settings.reviewNowCards(cards: cards, now: now, calendar: calendar)
        let plan = try settings.plannedAppearances(
            cards: cards, lastClosing: nil, from: now, calendar: calendar, upTo: 8)

        #expect(today.due == expectedDue, "seed \(seed)")
        #expect(today.waiting == expectedWaiting, "seed \(seed)")
        #expect(picked.reviews.count == min(settings.cardsPerAppearance, expectedDue), "seed \(seed)")
        #expect(try generated.graduated(picked.reviews) <= left, "seed \(seed)")
        #expect(expectedWaiting == 0 || picked.newWay == nil, "seed \(seed)")
        let todayStarted = calendar.startOfFichasDay(for: now, startingAt: settings.dayStartsAtHour)
        for appearance in plan {
            // The plan rates nothing, so a later day starts with no review.
            let isToday =
                calendar.startOfFichasDay(for: appearance.time, startingAt: settings.dayStartsAtHour) == todayStarted
            let leftThen = isToday ? left : settings.reviewsADay ?? Int.max
            let horizon = appearance.time + TimeInterval(settings.lookAhead.components.seconds)
            #expect(try generated.graduated(appearance.cardIDs.reviews) <= leftThen, "seed \(seed)")
            #expect(
                try generated.graduatedDue(by: horizon) <= leftThen || appearance.cardIDs.newWay == nil,
                "seed \(seed)")
        }
    }

    @Test(
        "in every generated case, the review panel's end says the reviews a day and how many graduated ways due, either way, wait for another day only once all of today's were had and some wait",
        .bug(id: 580), .timeLimit(.minutes(1)), arguments: 0..<200)
    func theEndSaysHowManyWait(seed: Int) throws {
        let generated = try GeneratedCase(seed: seed)
        let settings = generated.settings
        let cards = CardsInReviews(generated.cards, log: generated.log)
        // As an appearance's end looks, within its look-ahead.
        let horizon = generated.now + TimeInterval(settings.lookAhead.components.seconds)
        let graduatedDue = try generated.graduatedDue(by: horizon)
        let expected = settings.reviewsADay.flatMap { reviewsADay in
            generated.graduatedReviewsToday >= reviewsADay && graduatedDue > 0 ? [reviewsADay, graduatedDue] : nil
        }

        let waiting = try settings.waitingForAnotherDay(
            cards: cards, dueBy: horizon, now: generated.now, calendar: generated.calendar)

        #expect(waiting.map { [$0.reviewsADay, $0.waiting] } == expected, "seed \(seed)")
    }
}

/// A case the seed makes, with what the test expects of it worked out from
/// how it was made, and from each way's standing alone.
private struct GeneratedCase {
    let calendar: Calendar
    /// 15:00 on the 28th of October 2026, in Buenos Aires: Ficha's day
    /// started at 4:00.
    let now: Date
    let settings: ReviewSettings
    let cards: [(id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date)]
    let log: [ReviewLogEntry]
    /// How many reviews the case wrote today, from 4:00, of ways that stood
    /// graduated before them, lapses included: those the reviews a day count.
    let graduatedReviewsToday: Int

    init(seed: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 15)))
        let dayStart = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 4)))
        var random = SeededGenerator(seed: seed)
        var settings = ReviewSettings.defaults
        let reviewsADay: [Int?] = [nil, 0, 1, 2, 3, 4, 5, 20]
        settings.reviewsADay = reviewsADay[Int.random(in: 0..<reviewsADay.count, using: &random)]
        if Bool.random(using: &random) {
            settings.activeHours = try #require(ActiveHours(from: 0, to: 24))
        }
        var made = 0
        /// An ID of the case's own, the same in every run.
        func newID() -> UUID {
            made += 1
            return fixedID(at: Date(timeIntervalSince1970: TimeInterval(made)), kind: seed)
        }
        /// A time today, from 4:00 to a minute before now.
        func timeToday() -> Date {
            dayStart + TimeInterval.random(in: 0...(now.timeIntervalSince(dayStart) - minute), using: &random)
        }
        var cards: [(id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date)] = []
        var log: [ReviewLogEntry] = []
        var counted = 0
        for id in Int64(1)...Int64.random(in: 1...25, using: &random) {
            let isInReviews = Int.random(in: 0..<10, using: &random) < 8
            let standing: CardStanding = isInReviews ? .inReviews : .setAside(by: ["Arte"])
            let bothWays = Int.random(in: 0..<10, using: &random) < 3
            cards.append(
                (
                    id: id, standing: standing, decks: [id.isMultiple(of: 2) ? "Arte" : "Flores"], bothWays: bothWays,
                    createdAt: Date(timeIntervalSince1970: TimeInterval(id))
                ))
            guard Int.random(in: 0..<10, using: &random) < 8 else {
                // A new card, met today or not, maybe with its next step.
                guard Bool.random(using: &random) else {
                    continue
                }
                let met = review(.good, at: timeToday(), cardID: id, uuid: newID())
                log.append(met)
                // Good on a new card waits for the second step, 4 hours.
                let step = met.answeredAt + 4 * hour
                if Bool.random(using: &random), step < now {
                    log.append(review(.good, at: step, cardID: id, answering: met.uuid, uuid: newID()))
                }
                continue
            }
            for way in bothWays ? [Way.frontFirst, .backFirst] : [.frontFirst] {
                let interval = Duration.days(Int64.random(in: 1...30, using: &random))
                let due = now + TimeInterval.random(in: (-20 * day)...(3 * hour), using: &random)
                var last = ReviewLogEntry(
                    placing: id, way: way, on: Placement(interval: interval, due: due, ease: 2.5),
                    at: now - 60 * day, uuid: newID())
                log.append(last)
                if Int.random(in: 0..<10, using: &random) < 2 {
                    let yesterday = dayStart - TimeInterval.random(in: minute...(20 * hour), using: &random)
                    last = review(.good, at: yesterday, cardID: id, way: way, answering: last.uuid, uuid: newID())
                    log.append(last)
                }
                guard Int.random(in: 0..<10, using: &random) < 4 else {
                    continue
                }
                // Today's review of the graduated way, a lapse one time in
                // four, which waits an hour for its relearning step.
                let rating: Rating = Int.random(in: 0..<4, using: &random) == 0 ? .again : .good
                let today = review(rating, at: timeToday(), cardID: id, way: way, answering: last.uuid, uuid: newID())
                log.append(today)
                counted += 1
                let step = today.answeredAt + hour
                if rating == .again, Bool.random(using: &random), step < now {
                    log.append(review(.good, at: step, cardID: id, way: way, answering: today.uuid, uuid: newID()))
                }
            }
        }
        self.calendar = calendar
        self.now = now
        self.settings = settings
        self.cards = cards
        self.log = log
        graduatedReviewsToday = counted
    }

    /// Where each way in Lucas's reviews stands, worked out from its own
    /// entries alone: a card's front-first way, and its back-first way when
    /// it goes both ways and its front-first way has an entry.
    func standingsInReviews() throws -> [CardWay: WayStanding] {
        let entries = Dictionary(grouping: log) { CardWay(cardID: $0.cardID, way: $0.way) }
        var standings: [CardWay: WayStanding] = [:]
        for card in cards where card.standing == .inReviews {
            let frontFirst = CardWay(cardID: card.id, way: .frontFirst)
            let backFirst = CardWay(cardID: card.id, way: .backFirst)
            for way in card.bothWays && entries[frontFirst] != nil ? [frontFirst, backFirst] : [frontFirst] {
                standings[way] = try settings.scheduler.standing(after: entries[way] ?? [])
            }
        }
        return standings
    }

    /// How many graduated ways in Lucas's reviews, either way, are due by
    /// `time`.
    func graduatedDue(by time: Date) throws -> Int {
        try standingsInReviews().values.count { $0.stage == .graduated && $0.isDue(at: time) }
    }

    /// How many ways in Lucas's reviews in their learning or relearning
    /// steps are due by `time`.
    func stepsDue(by time: Date) throws -> Int {
        try standingsInReviews().values.count { $0.stage != nil && $0.stage != .graduated && $0.isDue(at: time) }
    }

    /// How many of `ways` stand graduated.
    func graduated(_ ways: [CardWay]) throws -> Int {
        let standings = try standingsInReviews()
        return ways.count { standings[$0]?.stage == .graduated }
    }
}

/// SplitMix64: numbers that look random, the same for the same seed in
/// every run.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}
