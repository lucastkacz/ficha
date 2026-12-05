internal import FichaFSRS
import Foundation

extension Scheduler {
    /// The span a new card waits after each of `ratings`, in turn, each
    /// answered the moment the card falls due, with these settings, before
    /// the fuzz, so the same for every card: what the Welcome page's step on
    /// what each answer does shows (ADR 0056, #664). Each answer moves the
    /// card as a review does (`stageAndInterval(rating:from:lastInterval:intervals:)`),
    /// and fsrs-rs works out its memory after the days of the span before
    /// it, rounded to the nearest whole day, as the review log's replay
    /// counts them. Throws when fsrs-rs fails.
    public func spans(ofANewCardAnswered ratings: [Rating]) throws(SchedulingError) -> [Duration] {
        let model = try callingFSRS { () throws(FSRSError) in try self.fsrs() }
        var stage: WayStanding.Stage?
        var interval = Duration.zero
        var memory: MemoryState?
        var spans: [Duration] = []
        for rating in ratings {
            let days = memory == nil ? 0 : Int(interval.inDays.rounded())
            let next = try callingFSRS { () throws(FSRSError) in
                try model.nextStates(from: memory, desiredRetention: Float(desiredRetention), daysElapsed: days)
            }
            let unfuzzed = GraduatedIntervals(next: next, fuzzFactor: nil, longestIntervalInDays: longestIntervalInDays)
            let moved = stageAndInterval(rating: rating, from: stage, lastInterval: interval, intervals: unfuzzed)
            stage = moved.stage
            interval = moved.interval
            memory = next[rating].memoryState
            spans.append(interval)
        }
        return spans
    }
}
