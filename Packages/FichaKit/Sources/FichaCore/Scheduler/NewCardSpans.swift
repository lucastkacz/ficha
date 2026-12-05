import Foundation

extension Scheduler {
    /// The span a new card waits after each of `ratings`, in turn, each
    /// answered the moment the card falls due, with these settings, before
    /// the fuzz, so the same for every card: what the Welcome page's step on
    /// what each answer does shows (ADR 0056, #664).
    public func spans(ofANewCardAnswered ratings: [Rating]) throws(SchedulingError) -> [Duration] {
        []
    }
}
