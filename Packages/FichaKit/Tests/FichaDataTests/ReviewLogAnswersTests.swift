import FichaCore
import Foundation
import Testing

@testable import FichaData

/// Tests on what a card's review log in the Cards window names each entry,
/// and what the key under its chart lists (ADR 0059): the review panel's
/// three answers, Forgot, Kind of and Got it, never Anki's four. They start
/// at 9 in the morning of Wednesday the 14th of October 2026 in Buenos Aires.
struct ReviewLogAnswersTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // serendipia is met, then rated good, hard and easy, each when it's due,
    // as Ficha Dev's iPhone can still record easy from a card notification.
    @Test(
        "the review log the Cards window shows names each review by the panel's answer: Forgot for again, Kind of for hard, and Got it for good and for a stored easy",
        .bug(id: 687))
    func theLogNamesEachReviewByThePanelsAnswer() throws {
        let serendipia = try newCard("serendipia", in: engine)
        try engine.meet(serendipia)
        for rating in [Rating.good, .hard, .easy] {
            try engine.reviewWhenDue(serendipia, rating, movingForward: time)
        }
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.select([serendipia.id])

        guard case .card(_, let reviewLog?) = window.detail else {
            Issue.record("The detail shows no card with its review log: \(window.detail)")
            return
        }
        let answers = try reviewLog.get().map { $0.entry.kind.answer }
        let ratingsAnswers = Rating.allCases.map { ReviewLogAnswer($0) }

        #expect(answers == [.forgot, .gotIt, .kindOf, .gotIt])
        #expect(ratingsAnswers == [.forgot, .kindOf, .gotIt, .gotIt])
    }

    // A placement an import gave a card holds no answer: the key names it
    // Imported, first, and only for a card that has one.
    @Test(
        "the review log's key lists the three answers for any card, even those it hasn't had, and Imported first only for a card with a placement",
        .bug(id: 687))
    func theKeyListsTheThreeAnswers() throws {
        let met = ReviewLogRow(
            entry: ReviewLogEntry(
                cardID: 1, kind: .review(.good), answeredAt: time.now, responseTime: .seconds(3),
                trigger: .reviewNow),
            interval: .seconds(hours(1)))
        let placed = ReviewLogRow(
            entry: ReviewLogEntry(
                placing: 1, on: Placement(interval: .seconds(days(3)), due: time.now + days(3)),
                at: time.now - days(1)),
            interval: .seconds(days(3)))
        let three: [ReviewLogKeyItem] = [.answer(.forgot), .answer(.kindOf), .answer(.gotIt)]

        #expect(ReviewLogKeyItem.items(of: [met]) == three)
        #expect(ReviewLogKeyItem.items(of: [placed, met]) == [.imported] + three)
        #expect(placed.entry.kind.answer == nil)
    }
}
