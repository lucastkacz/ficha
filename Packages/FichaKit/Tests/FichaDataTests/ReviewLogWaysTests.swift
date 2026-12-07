import FichaCore
import Foundation
import Testing

@testable import FichaData

/// Tests on a card's review log in the Cards window's detail, one way at a
/// time for a log that holds entries of both, front first as it opens, each
/// way in parts (#697, ADR 0061). The default scheduler: a first review
/// rated again waits an hour on the first learning step.
struct ReviewLogWaysTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    /// Opens the Cards window and reads Lucas's cards, as the window does
    /// once it listens for the reasons to read them again.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
    }

    // serendipia goes both ways: met front first, then back first ten
    // minutes later, then each answered Got it once due.
    @Test(
        "a review log with entries of both ways offers the two, opens on front first and shows that way's entries alone, in order, each with its interval; back first shows its own; another card returns to front first",
        .bug(id: 697))
    func aLogOfBothWaysShowsOneWayAtATime() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let ubuntu = try newCard("ubuntu", in: engine)
        _ = try engine.setBothWays(true, of: [serendipia.id, ubuntu.id])
        try engine.meet(serendipia)
        time.advance(by: minutes(10))
        try engine.meet(serendipia, way: .backFirst)
        try engine.reviewWhenDue(serendipia, .good, movingForward: time)
        try engine.reviewWhenDue(serendipia, .good, way: .backFirst, movingForward: time)
        try engine.meet(ubuntu)
        try engine.meet(ubuntu, way: .backFirst)
        let wholeLog = try engine.reviewLogRows(of: serendipia.id, with: scheduler)
        var window = openWindow()

        window.select([serendipia.id])
        let opened = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.showReviewLog(of: .backFirst)
        let backFirst = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.select([ubuntu.id])
        let another = window.reviewLogPart
        window.showReviewLog(of: .backFirst)
        window.select([serendipia.id])
        let returned = window.reviewLogPart

        #expect(wholeLog.map(\.entry.way) == [.frontFirst, .backFirst, .frontFirst, .backFirst])
        #expect(opened.part?.way == .frontFirst)
        #expect(opened.rows == wholeLog.filter { $0.entry.way == .frontFirst })
        #expect(opened.part?.total == 2)
        #expect(backFirst.part?.way == .backFirst)
        #expect(backFirst.rows == wholeLog.filter { $0.entry.way == .backFirst })
        #expect(backFirst.part?.total == 2)
        #expect(another?.way == .frontFirst)
        #expect(returned?.way == .frontFirst)
    }

    @Test(
        "a way chosen shows in parts: its latest 20, counted against its own entries, and choosing another way starts it at 20, while choosing the same keeps it",
        .bug(id: 697))
    func aWayChosenShowsInParts() throws {
        let serendipia = try newCard("serendipia", in: engine)
        _ = try engine.setBothWays(true, of: [serendipia.id])
        try engine.logForgotten(serendipia, entries: 3, movingForward: time)
        try engine.logForgotten(serendipia, entries: 25, way: .backFirst, movingForward: time)
        var window = openWindow()

        window.select([serendipia.id])
        let frontFirst = window.reviewLogPart
        window.showReviewLog(of: .backFirst)
        let backFirst = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.showMoreOfReviewLog()
        let more = window.reviewLogPart
        window.showReviewLog(of: .backFirst)
        let sameWayAgain = window.reviewLogPart?.shown
        window.showReviewLog(of: .frontFirst)
        window.showReviewLog(of: .backFirst)
        let anotherWayAndBack = window.reviewLogPart?.shown

        #expect(frontFirst?.total == 3)
        #expect(frontFirst?.isInParts == false)
        #expect(backFirst.rows?.count == 20)
        #expect(backFirst.rows?.map(\.entry.way) == Array(repeating: .backFirst, count: 20))
        #expect(backFirst.part?.total == 25)
        #expect(backFirst.part?.offersMore == true)
        #expect(more?.shown == 25)
        #expect(sameWayAgain == 25)
        #expect(anotherWayAndBack == 20)
    }

    // The condition is the log's, not the card's setting (ADR 0061): ubuntu
    // goes both ways but its back-first way is new, petricor goes one way,
    // and serendipia had both ways switched off once it was met back first.
    @Test(
        "a review log with one way's entries offers no choice, and choosing a way changes nothing, also for a card set to both ways whose back-first way is new; a card switched back to one way keeps its back-first entries' choice",
        .bug(id: 697))
    func aLogOfOneWayOffersNoChoice() throws {
        let ubuntu = try newCard("ubuntu", in: engine)
        let petricor = try newCard("petricor", in: engine)
        let serendipia = try newCard("serendipia", in: engine)
        _ = try engine.setBothWays(true, of: [ubuntu.id, serendipia.id])
        try engine.logForgotten(ubuntu, entries: 2, movingForward: time)
        try engine.logForgotten(petricor, entries: 2, movingForward: time)
        try engine.meet(serendipia)
        try engine.meet(serendipia, way: .backFirst)
        _ = try engine.setBothWays(false, of: [serendipia.id])
        var window = openWindow()

        window.select([ubuntu.id])
        let bothWaysNew = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.select([petricor.id])
        window.showReviewLog(of: .backFirst)
        let oneWay = (part: window.reviewLogPart, rows: try window.shownReviewLogRows())
        window.select([serendipia.id])
        let switchedOff = window.reviewLogPart

        #expect(bothWaysNew.part?.way == nil)
        #expect(bothWaysNew.rows?.count == 2)
        #expect(oneWay.part?.way == nil)
        #expect(oneWay.part?.total == 2)
        #expect(oneWay.rows?.map(\.entry.way) == [.frontFirst, .frontFirst])
        #expect(switchedOff?.way == .frontFirst)
    }
}
