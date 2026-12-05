import FichaCore
import Foundation

/// A span rounded to a word, as the Welcome page's step on what each answer
/// does says it (ADR 0056, #664): "4 hours", "5 days", "a month". It rounds
/// to minutes under an hour, a minute at least, to hours under a day, to
/// days under a month, to months under a year, and to years from then, each
/// count rounded to the nearest, and a unit its rounded count reaches going
/// to the next: 23 hours and 40 minutes is a day. A month is a twelfth of a
/// year of 365 days, as Anki counts it. The rounding is our own.
public enum RoundedSpan: Sendable, Equatable, Hashable {
    case minutes(Int)
    case hours(Int)
    case days(Int)
    case months(Int)
    case years(Int)

    /// `span` rounded to its word.
    public init(_ span: Duration) {
        let seconds = span.timeInterval
        let minutes = Int((seconds / 60).rounded())
        let hours = Int((seconds / 3_600).rounded())
        let days = Int((seconds / 86_400).rounded())
        let months = Int((seconds / 86_400 / Self.daysInAMonth).rounded())
        if minutes < 60 {
            self = .minutes(max(1, minutes))
        } else if hours < 24 {
            self = .hours(hours)
        } else if days < 30 {
            self = .days(days)
        } else if months < 12 {
            self = .months(max(1, months))
        } else {
            self = .years(max(1, Int((seconds / 86_400 / 365).rounded())))
        }
    }

    /// Anki's month, a twelfth of its year of 365 days, in days.
    private static let daysInAMonth = 365.0 / 12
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

    /// What the step answers, in its order, and each hop's line: Got it
    /// three times, then Forgot (ADR 0056). Kind of gets no hop of its own.
    static let answered: [(button: AnswerButton, line: Line)] = [
        (.gotIt, .gotIt), (.gotIt, .gotItAgain), (.gotIt, .andAgain), (.forgot, .forgot),
    ]

    /// The step as `scheduler` gives its spans, for a new card answered as
    /// `answered` says, each the moment it falls due, before the fuzz
    /// (`Scheduler.spans(ofANewCardAnswered:)`), so the step shows everyone
    /// the same; or throws when the scheduler can't work them out.
    public init(scheduler: Scheduler) throws(SchedulingError) {
        let spans = try scheduler.spans(ofANewCardAnswered: Self.answered.map(\.button.rating))
        var stops: [RoundedSpan] = []
        for span in spans.sorted() where !stops.contains(RoundedSpan(span)) {
            stops.append(RoundedSpan(span))
        }
        self.stops = stops
        hops = zip(Self.answered, spans).map { answered, span in
            let words = RoundedSpan(span)
            return Hop(
                button: answered.button, line: answered.line, span: span, words: words,
                stop: (stops.firstIndex(of: words) ?? 0) + 1)
        }
    }
}
