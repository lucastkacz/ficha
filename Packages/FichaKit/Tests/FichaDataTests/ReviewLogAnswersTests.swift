import FichaCore
import Foundation
import GRDB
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
    // Imported, first, and only for a card that has one. ojalá came in with
    // the progress an import from Anki placed it with, now;
    // serendipia is only met.
    @Test(
        "the review log's key in the Cards window lists the three answers for any card, even those it hasn't had, and Imported first only for a card with a placement",
        .bug(id: 687))
    func theKeyListsTheThreeAnswers() throws {
        let ojala = try newCard("ojalá", in: engine)
        let serendipia = try newCard("serendipia", in: engine)
        let placement = ReviewLogEntry(
            placing: ojala.id, on: Placement(interval: .seconds(days(3)), due: time.now + days(2), ease: 2.5),
            at: time.now)
        try engine.write { db in try insert(placement, ids: engine.ids, in: db) }
        try engine.meet(serendipia)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        let three: [ReviewLogKeyItem] = [.answer(.forgot), .answer(.kindOf), .answer(.gotIt)]

        window.select([serendipia.id])

        #expect(window.reviewLogKey == three)

        window.select([ojala.id])
        guard case .card(_, let reviewLog?) = window.detail, case .success(let rows) = reviewLog else {
            Issue.record("The detail shows no review log of ojalá: \(window.detail)")
            return
        }

        #expect(rows.count == 1)
        #expect(window.reviewLogKey == [.imported] + three)
        #expect(placement.kind.answer == nil)
        #expect(placement.kind.keyItem == .imported)
    }
}
