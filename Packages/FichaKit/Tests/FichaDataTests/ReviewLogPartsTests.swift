import FichaCore
import Foundation
import GRDB
import Testing

@testable import FichaData

/// Tests on a card's review log in the Cards window's detail, under Details,
/// and in Statistics', which shows the same detail for its chosen card
/// (ADR 0060): in parts, its latest 20 entries first, with Show More adding
/// the 20 before them, read in one replay of each way (#696, ADR 0061). The
/// default scheduler: a first review rated again waits an hour on the first
/// learning step, and so does each again after it, so each card's log grows
/// an hour an entry.
struct ReviewLogPartsTests {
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

    @Test(
        "the review log shows a card's latest 20 entries, and how many it holds; Show More adds 20, then what's left, and then offers no more",
        .bug(id: 696))
    func theLogShowsItsLatest20AndShowMoreAdds20() throws {
        let serendipia = try newCard("serendipia", in: engine)
        try engine.logForgotten(serendipia, entries: 45, movingForward: time)
        let wholeLog = try engine.reviewLogRows(of: serendipia.id, with: scheduler)
        var window = openWindow()

        window.select([serendipia.id])
        let first = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.showMoreOfReviewLog()
        let second = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.showMoreOfReviewLog()
        let third = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.showMoreOfReviewLog()
        let fourth = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)

        #expect(wholeLog.count == 45)
        #expect(first.rows == Array(wholeLog.suffix(20)))
        #expect(first.part?.shown == 20)
        #expect(first.part?.total == 45)
        #expect(first.part?.offersMore == true)
        #expect(first.part?.isInParts == true)
        #expect(second.rows == Array(wholeLog.suffix(40)))
        #expect(second.part?.offersMore == true)
        #expect(third.rows == wholeLog)
        #expect(third.part?.shown == 45)
        #expect(third.part?.offersMore == false)
        #expect(fourth.rows == wholeLog)
    }

    @Test("a review log of 20 entries or fewer shows them all and offers no more", .bug(id: 696))
    func aLogOf20OrFewerOffersNoMore() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.logForgotten(serendipia, entries: 20, movingForward: time)
        try engine.logForgotten(ubuntu, entries: 3, movingForward: time)
        var window = openWindow()

        window.select([serendipia.id])
        let twenty = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)
        window.select([ubuntu.id])
        let three = (rows: try window.shownReviewLogRows(), part: window.reviewLogPart)

        #expect(twenty.rows?.count == 20)
        #expect(twenty.part?.total == 20)
        #expect(twenty.part?.offersMore == false)
        #expect(twenty.part?.isInParts == false)
        #expect(three.rows?.count == 3)
        #expect(three.part?.offersMore == false)
        #expect(three.part?.isInParts == false)
    }

    @Test(
        "choosing another card shows its latest 20, in the Cards view and in Statistics, and Show More keeps across a read of the same card",
        .bug(id: 696))
    func anotherCardStartsAt20() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.logForgotten(serendipia, entries: 45, movingForward: time)
        try engine.logForgotten(ubuntu, entries: 30, movingForward: time)
        var window = openWindow()

        window.select([serendipia.id])
        window.showMoreOfReviewLog()
        window.read(with: scheduler)
        let keptAcrossARead = window.reviewLogPart?.shown
        window.select([ubuntu.id])
        let other = window.reviewLogPart?.shown
        window.select([serendipia.id])
        let back = window.reviewLogPart?.shown
        window.show(.statistics)
        window.chooseInStatistics(ubuntu.id)
        window.showMoreOfReviewLog()
        let moreInStatistics = window.reviewLogPart?.shown
        window.chooseInStatistics(serendipia.id)
        let otherInStatistics = window.reviewLogPart?.shown

        #expect(keptAcrossARead == 40)
        #expect(other == 20)
        #expect(back == 20)
        #expect(moreInStatistics == 30)
        #expect(otherInStatistics == 20)
    }

    // ojalá came in with the progress an import from Anki placed it with,
    // and was then forgotten 24 times, so its placement is past its latest
    // 20 entries.
    @Test(
        "the key under the review log's chart names Imported for a card with a placement, also while the entries shown hold none",
        .bug(id: 696))
    func theKeyKeepsImportedPastTheEntriesShown() throws {
        let ojala = try newCard("ojalá", in: engine)
        let placement = ReviewLogEntry(
            placing: ojala.id, on: Placement(interval: .seconds(days(3)), due: time.now + days(2), ease: 2.5),
            at: time.now)
        try engine.write { db in try insert(placement, ids: engine.ids, in: db) }
        for _ in 0..<24 {
            try engine.reviewWhenDue(ojala, .again, movingForward: time)
        }
        var window = openWindow()

        window.select([ojala.id])
        let placementsShown = try #require(try window.shownReviewLogRows()).filter(\.entry.isPlacement)

        #expect(placementsShown.isEmpty)
        #expect(window.reviewLogPart?.total == 25)
        #expect(window.reviewLogKey == [.imported, .answer(.forgot), .answer(.kindOf), .answer(.gotIt)])
    }

    // petricor's log holds an import's placement it can't follow, with an
    // interval below none.
    @Test(
        "the review log shows no part while two cards are selected, nor for a log that can't be read, and Show More then does nothing",
        .bug(id: 696))
    func noPartForSeveralCardsOrALogThatCantBeRead() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let petricor = try newCard("petricor", in: engine)
        try engine.logForgotten(serendipia, entries: 30, movingForward: time)
        let unfollowable = ReviewLogEntry(
            placing: petricor.id, on: Placement(interval: .seconds(-1), due: time.now, ease: 2.5), at: time.now)
        try engine.write { db in try insert(unfollowable, ids: engine.ids, in: db) }
        var window = openWindow()

        window.select([serendipia.id, petricor.id])
        let several = window.reviewLogPart
        window.showMoreOfReviewLog()
        window.select([serendipia.id])
        let afterShowMoreOnSeveral = window.reviewLogPart?.shown
        window.select([petricor.id])
        let unreadable = (part: window.reviewLogPart, detail: window.detail)
        window.showMoreOfReviewLog()

        #expect(several == nil)
        #expect(afterShowMoreOnSeveral == 20)
        #expect(unreadable.part == nil)
        guard case .card(_, .some(.failure)) = unreadable.detail else {
            Issue.record("The detail doesn't say petricor's log couldn't be read: \(unreadable.detail)")
            return
        }
        #expect(window.reviewLogPart == nil)
        #expect(window.reviewLogKey == [.answer(.forgot), .answer(.kindOf), .answer(.gotIt)])
    }

    // Lucas's simulated reviews forgot a card 342 times; this one is
    // forgotten 349 times after it was met.
    @Test(
        "a card with 350 entries gives the views its latest 20 alone, read in one replay of its way, each with today's interval",
        .bug(id: 696))
    func a350EntryLogIsReadInOneReplayOfItsWay() throws {
        let serendipia = try newCard("serendipia", in: engine)
        try engine.logForgotten(serendipia, entries: 350, movingForward: time)
        let entries = try engine.reviewLog().filter { $0.cardID == serendipia.id }.sorted { $0.precedes($1) }
        // Today's intervals: the way's standing after its entries up to each.
        let todaysIntervals = try entries.indices.map { end in
            try scheduler.standing(after: entries[...end].filter { $0.way == entries[end].way }).interval
        }
        let work = ReplayWork()

        let read = try engine.reviewLogRows(of: serendipia.id, with: scheduler, countingWork: work)
        var window = openWindow()
        window.select([serendipia.id])

        #expect(read.map(\.entry) == entries)
        #expect(read.map(\.interval) == todaysIntervals.compactMap { $0 })
        #expect(work.waysReplayed == 1)
        #expect(work.entriesReplayed == 350)
        #expect(try window.shownReviewLogRows() == Array(read.suffix(20)))
        #expect(window.reviewLogPart?.total == 350)
    }

    @Test(
        "a card's review log with entries of both ways is read in one replay of each way, each with today's interval",
        .bug(id: 696))
    func aLogOfBothWaysIsReadInOneReplayOfEach() throws {
        let serendipia = try newCard("serendipia", in: engine)
        _ = try engine.setBothWays(true, of: [serendipia.id])
        try engine.logForgotten(serendipia, entries: 5, movingForward: time)
        try engine.logForgotten(serendipia, entries: 4, way: .backFirst, movingForward: time)
        let entries = try engine.reviewLog().filter { $0.cardID == serendipia.id }.sorted { $0.precedes($1) }
        let todaysIntervals = try entries.indices.map { end in
            try scheduler.standing(after: entries[...end].filter { $0.way == entries[end].way }).interval
        }
        let work = ReplayWork()

        let read = try engine.reviewLogRows(of: serendipia.id, with: scheduler, countingWork: work)

        #expect(read.map(\.interval) == todaysIntervals.compactMap { $0 })
        #expect(read.count == 9)
        #expect(work.waysReplayed == 2)
        #expect(work.entriesReplayed == 9)
    }

    // Not a check: the measure #696 asks for before the read changes, the
    // time a read of a card with 350 entries takes, and a read of the window
    // that shows it, which a round's log on GitHub's Macs keeps. Tests never
    // hold a read to a time.
    @Test(
        "measure: how long a card's review log of 350 entries takes to read, alone and with the window", .bug(id: 696))
    func measureTheReadOfA350EntryLog() throws {
        let serendipia = try newCard("serendipia", in: engine)
        try engine.logForgotten(serendipia, entries: 350, movingForward: time)
        var window = openWindow()
        window.select([serendipia.id])
        let clock = ContinuousClock()

        let alone = try clock.measure {
            _ = try engine.reviewLogRows(of: serendipia.id, with: scheduler)
        }
        let withTheWindow = clock.measure {
            window.read(with: scheduler)
        }

        let inMilliseconds = Duration.UnitsFormatStyle(allowedUnits: [.milliseconds], width: .narrow)
        FileHandle.standardError.write(
            Data(
                """
                Measure (#696): a review log of 350 entries read in \(alone.formatted(inMilliseconds)); the Cards \
                window's read showing it in \(withTheWindow.formatted(inMilliseconds)).

                """.utf8))
        #expect(window.reviewLogPart?.total == 350)
    }
}

extension Engine {
    /// Gives `card`'s way, front first unless the test says otherwise,
    /// `count` entries, moving `time` forward: meets it, and then answers it
    /// Forgot each time it's due, as Lucas's simulated reviews forgot two
    /// cards hundreds of times. The default scheduler keeps each again an
    /// hour on the first step.
    func logForgotten(_ card: Card, entries count: Int, way: Way = .frontFirst, movingForward time: ManualTimeSource)
        throws
    {
        try meet(card, way: way)
        for _ in 1..<count {
            try reviewWhenDue(card, .again, way: way, movingForward: time)
        }
    }
}

extension CardsWindowState {
    /// The entries the detail shows of the card it shows, oldest first, or
    /// nil when it shows no card's read review log.
    func shownReviewLogRows() throws -> [ReviewLogRow]? {
        guard case .card(_, let reviewLog?) = detail else {
            return nil
        }
        return try reviewLog.get()
    }
}
