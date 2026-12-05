import FichaCore
import Foundation

/// A span rounded to a word, as the Welcome page's step on what each answer
/// does says it (ADR 0056, #664): "4 hours", "5 days", "a month".
public enum RoundedSpan: Sendable, Equatable, Hashable {
    case minutes(Int)
    case hours(Int)
    case days(Int)
    case months(Int)
    case years(Int)

    /// `span` rounded to its word.
    public init(_ span: Duration) {
        self = .minutes(0)
    }
}

/// The Welcome page's step on what each answer does (ADR 0056, #664).
public struct WelcomeAnswers: Sendable, Equatable {
    /// Which line a hop of the card has.
    public enum Line: Sendable, Equatable {
        /// "Got it → back in 4 hours"
        case gotIt
        /// "Got it again → in 5 days"
        case gotItAgain
        /// "And again → in a month"
        case andAgain
        /// "Forgot → back in an hour"
        case forgot
    }

    /// A hop of the card along the line of time: the button pressed, its
    /// line, the span the scheduler gives, rounded to its word, and the stop
    /// it lands on, by its place in `stops`, from 1, since 0 is now.
    public struct Hop: Sendable, Equatable {
        public let button: AnswerButton
        public let line: Line
        public let span: Duration
        public let words: RoundedSpan
        public let stop: Int
    }

    /// The hops, in the loop's order.
    public let hops: [Hop]
    /// The stops after now, shortest first, each once.
    public let stops: [RoundedSpan]

    /// The step as `scheduler` gives its spans.
    public init(scheduler: Scheduler) throws(SchedulingError) {
        hops = []
        stops = []
    }
}
