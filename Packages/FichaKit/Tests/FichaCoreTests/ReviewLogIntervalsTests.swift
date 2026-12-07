import FichaCore
import Foundation
import Testing

/// Tests on the interval each entry of a card's review log left its way
/// waiting, as the Cards window's detail shows it, worked out in one replay
/// of each way (#696).
struct ReviewLogIntervalsTests {
    // Front first: the graduated placement, then a lapse and a good; back
    // first, between them, a first review and a good.
    @Test(
        "each entry's interval is the way's after its own entries up to it, in one replay of each way, counted",
        .bug(id: 696))
    func eachIntervalIsTheWaysAfterItsEntriesUpToIt() throws {
        let entries = [
            graduated, review(.again, at: start), review(.again, at: start + minute, way: .backFirst),
            review(.good, at: start + hour), review(.good, at: start + 2 * hour, way: .backFirst),
        ]
        let todays = try entries.indices.map { end in
            try Scheduler.standard.standing(after: entries[...end].filter { $0.way == entries[end].way }).interval
        }
        let work = ReplayWork()

        let intervals = try Scheduler.standard.intervals(afterEachOf: entries, countingWork: work)

        #expect(intervals == todays)
        #expect(work.waysReplayed == 2)
        #expect(work.entriesReplayed == 5)
    }

    @Test(
        "entries out of the order they're replayed in, or the same entry twice, can't be followed", .bug(id: 696))
    func entriesOutOfOrderCantBeFollowed() throws {
        let unexpected = SchedulingError.unexpectedReviewLog(cardID: 1)
        let good = review(.good, at: start)

        #expect(throws: unexpected) {
            try Scheduler.standard.intervals(afterEachOf: [review(.good, at: start + hour), good])
        }
        #expect(throws: unexpected) {
            try Scheduler.standard.intervals(afterEachOf: [good, good])
        }
    }
}
