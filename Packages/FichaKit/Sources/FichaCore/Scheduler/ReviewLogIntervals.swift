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
