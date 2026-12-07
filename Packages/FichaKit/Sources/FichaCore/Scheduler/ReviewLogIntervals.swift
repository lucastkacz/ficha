import Foundation
import Synchronization

/// Counts the work of a read of a card's review log: how many ways it
/// replayed and how many entries, over all of them, so that a test holds
/// the read to one replay of each way, never to a time (#696).
public final class ReplayWork: Sendable {
    private let counts = Mutex((ways: 0, entries: 0))

    public init() {}

    /// How many ways' replays started.
    public var waysReplayed: Int {
        counts.withLock { $0.ways }
    }

    /// How many entries were replayed, over every way.
    public var entriesReplayed: Int {
        counts.withLock { $0.entries }
    }
}

extension ReplayWork {
    /// Counts a way's replay started.
    fileprivate func countWay() {
        counts.withLock { $0.ways += 1 }
    }

    /// Counts an entry replayed.
    fileprivate func countEntry() {
        counts.withLock { $0.entries += 1 }
    }
}

extension Scheduler {
    /// The interval each of a card's `entries`, of either way, left its way
    /// waiting, in their order, as a card's review log shows it: the
    /// interval `standing(after:)` gives the entry's way after that way's
    /// entries up to this one, or nil where that left the way new, which the
    /// scheduler never does after an entry. `entries` come in the order
    /// they're replayed, `ReviewLogEntry.precedes(_:)`'s, as the engine
    /// sorts them. One replay of each way, entry by entry, so the work grows
    /// with the log, not with its square (#696), which `work`, when given,
    /// counts.
    ///
    /// Throws as `standing(after:)` does, and when `entries` come in another
    /// order.
    public func intervals(afterEachOf entries: [ReviewLogEntry], countingWork work: ReplayWork? = nil)
        throws(SchedulingError) -> [Duration?]
    {
        var replays: [Way: WayReplay] = [:]
        var intervals: [Duration?] = []
        intervals.reserveCapacity(entries.count)
        for entry in entries {
            if replays[entry.way] == nil {
                replays[entry.way] = try WayReplay(of: [], with: self)
                work?.countWay()
            }
            // In place, so the replay's entries aren't copied for each one.
            try replays[entry.way]?.replay(entry)
            work?.countEntry()
            intervals.append(replays[entry.way]?.standing.interval)
        }
        return intervals
    }
}
