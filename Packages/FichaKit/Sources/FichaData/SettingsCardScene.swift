import FichaCore
import Foundation

// The card over time's scene and its six scripts (ADR 0062, #710): a card's
// intervals as steps that grow, as the review log's chart draws them. Each
// script answers a made-up new card, and takes every interval from the
// scheduler itself, with the setting's value
// (`Scheduler.spans(ofANewCardAnswered:)`), as the Welcome page's step on
// what each answer does takes its own (`WelcomeAnswers`), and the offer to
// flag from the forgotten-often count's own rule
// (`ReviewSettings.forgottenOften(after:editedAt:)`), so the scene never
// copies FSRS's rules. The app draws it (`App/SettingAnimationView.swift`).

/// A script of the card over time's scene (ADR 0062, #710).
public enum CardScript: Sendable, Hashable, CaseIterable {
    /// Learning steps: a new card's Got its hop along the steps, then to
    /// days.
    case learningSteps
    /// Relearning steps: a forgotten card comes back at the relearning
    /// step, then to days again.
    case relearningSteps
    /// Desired retention: higher, shorter intervals and more reviews;
    /// lower, longer intervals.
    case desiredRetention
    /// Longest interval: the intervals grow up to the limit, and stay
    /// there.
    case longestInterval
    /// Offer to flag a card you forget often: a card forgotten again and
    /// again, and Ficha offers to flag it.
    case offerToFlag
    /// After forgetting it this many times: the lapses count up to the
    /// number, and the offer comes at it.
    case forgottenOftenAfter
}

/// The card over time's scene as a script moves it, a function of the time
/// in its loop, given to it, never of the clock: in an 8-second loop, the
/// card's hops come in turn, evenly, from 0.3 seconds to 6.8, and stay
/// until the loop ends, as the day's scene's line sweeps. The answers each
/// script plays are our own, and provisional.
public struct SettingsCardScene: Sendable {
    /// Where the card stands after a hop.
    public enum Stage: Sendable, Equatable {
        /// In its learning steps.
        case learning
        /// In its relearning steps, after a lapse.
        case relearning
        /// Graduated, waiting days.
        case graduated
    }

    /// An answer to the card, and the interval it gets.
    public struct Hop: Sendable, Equatable {
        /// The answer.
        public let rating: Rating
        /// The interval the scheduler gives it.
        public let span: Duration
        /// Where it leaves the card.
        public let stage: Stage
        /// How many lapses the card had by then.
        public let lapses: Int
        /// Whether Ficha offers to flag the card as it comes.
        public let offersToFlag: Bool
    }

    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// How many of the hops came.
        public let shown: Int
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 8.0
    public let script: CardScript
    /// The hops, in order.
    public let hops: [Hop]
    /// The desired retention the hops are at.
    public let retention: Double
    /// For Desired retention, the same answers at another retention, a step
    /// higher, or lower at the top; none for the others.
    public let compared: [Hop]
    /// That other retention, or nil.
    public let comparedRetention: Double?
    /// For Longest interval, the limit the hops reach; nil at No limit, and
    /// for the others.
    public let longest: Duration?
    /// For the offer to flag, the lapses it comes at, or nil while it's
    /// off; nil for the others.
    public let flagsAfter: Int?
    /// Reduce Motion's still frame: every hop come.
    public private(set) var stillFrame: Frame

    /// How long the hops wait to start, and take to come, in seconds.
    private static let rests = 0.3
    private static let sweeps = 6.5
    /// How far Desired retention's other one is: our own.
    private static let retentionStep = 0.05
    /// How many lapses the offer to flag plays while it's off.
    private static let lapsesWhileOff = 4
    /// The most Got its Longest interval plays after the card graduates,
    /// looking for its limit: our own, as many as the scene has room for.
    private static let mostGotIts = 12
    /// How many Got its it plays at No limit, where the intervals just grow:
    /// our own, short of the scheduler's own cap of 100 years.
    private static let gotItsAtNoLimit = 6

    /// The scene for `script` with `settings` as they are; or throws when
    /// the scheduler can't work out the card's intervals.
    public init(_ script: CardScript, settings: ReviewSettings) throws(SchedulingError) {
        self.script = script
        let scheduler = settings.scheduler
        retention = scheduler.desiredRetention
        let graduates = Array(repeating: Rating.good, count: scheduler.learningSteps.count + 1)
        let relearns = Array(repeating: Rating.good, count: scheduler.relearningSteps.count + 1)
        let ratings: [Rating] =
            switch script {
            case .learningSteps: graduates + [.good]
            case .relearningSteps: graduates + [.good, .again] + relearns + [.good]
            case .desiredRetention: graduates + Array(repeating: .good, count: 4)
            case .longestInterval: try Self.upToTheLongest(after: graduates, scheduler: scheduler)
            case .offerToFlag, .forgottenOftenAfter:
                graduates
                    + (1...(settings.forgottenOftenAfter ?? Self.lapsesWhileOff)).flatMap { lapse in
                        lapse == 1 ? [Rating.again] : relearns + [.again]
                    }
            }
        hops = try Self.hops(ratings, scheduler: scheduler, settings: settings)
        if script == .desiredRetention {
            let other =
                retention + Self.retentionStep <= Scheduler.desiredRetentions.upperBound
                ? retention + Self.retentionStep : retention - Self.retentionStep
            let changed = scheduler.changingDesiredRetention(to: (other * 100).rounded() / 100)
            comparedRetention = changed?.desiredRetention
            if let changed {
                compared = try Self.hops(ratings, scheduler: changed, settings: settings)
            } else {
                compared = []
            }
        } else {
            comparedRetention = nil
            compared = []
        }
        let limit = Duration.seconds(Int64(scheduler.longestIntervalInDays) * 86_400)
        let reaches =
            scheduler.longestIntervalInDays < Scheduler.longestIntervalsInDays.upperBound
            && (hops.last?.span ?? .zero) >= limit
        longest = script == .longestInterval && reaches ? limit : nil
        flagsAfter = [.offerToFlag, .forgottenOftenAfter].contains(script) ? settings.forgottenOftenAfter : nil
        // A placeholder, until the frame it stands for is worked out.
        stillFrame = Frame(shown: 0)
        stillFrame = frame(swept: 1)
    }

    /// Longest interval's answers: `graduates`, then Got its until two in a
    /// row come back at the limit, as the scheduler gives them, or the most
    /// the scene plays, when the limit is past them; at No limit, a few
    /// Got its that grow.
    private static func upToTheLongest(
        after graduates: [Rating], scheduler: Scheduler
    ) throws(SchedulingError) -> [Rating] {
        if scheduler.longestIntervalInDays == Scheduler.longestIntervalsInDays.upperBound {
            return graduates + Array(repeating: Rating.good, count: gotItsAtNoLimit)
        }
        let limit = Duration.seconds(Int64(scheduler.longestIntervalInDays) * 86_400)
        for gotIts in 2...mostGotIts {
            let ratings = graduates + Array(repeating: Rating.good, count: gotIts)
            let spans = try scheduler.spans(ofANewCardAnswered: ratings)
            if spans.suffix(2).allSatisfy({ $0 >= limit }) {
                return ratings
            }
        }
        return graduates + Array(repeating: Rating.good, count: mostGotIts)
    }

    /// Whether `hop` came back at Longest interval's limit, which the
    /// intervals don't pass; false for the others' hops.
    public func isAtTheLongest(_ hop: Hop) -> Bool {
        longest.map { hop.span >= $0 } ?? false
    }

    /// The hops `ratings` make of a new card, with `scheduler`'s intervals,
    /// each answered the moment it falls due, and the offer to flag as
    /// `settings` say it comes.
    private static func hops(
        _ ratings: [Rating], scheduler: Scheduler, settings: ReviewSettings
    ) throws(SchedulingError) -> [Hop] {
        let spans = try scheduler.spans(ofANewCardAnswered: ratings)
        var offering = settings
        offering.scheduler = scheduler
        var log: [ReviewLogEntry] = []
        var time = Date(timeIntervalSinceReferenceDate: 0)
        var hops: [Hop] = []
        var lapses = 0
        var lapsed = false
        for (rating, span) in zip(ratings, spans) {
            let graduated = hops.last?.stage == .graduated
            log.append(
                ReviewLogEntry(
                    cardID: 1, way: .frontFirst, kind: .review(rating), answeredAt: time, responseTime: .seconds(3),
                    trigger: .appearance))
            if rating == .again, graduated {
                lapses += 1
                lapsed = true
            }
            let isStep = span < .seconds(86_400)
            let stage: Stage = !isStep ? .graduated : lapsed ? .relearning : .learning
            let offers = try offering.forgottenOften(after: log, editedAt: nil) != nil
            hops.append(Hop(rating: rating, span: span, stage: stage, lapses: lapses, offersToFlag: offers))
            time = time.adding(span)
        }
        return hops
    }

    /// The frame `seconds` into the loop, which a time past it, or before
    /// it, wraps into.
    public func frame(at seconds: Double) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: Self.loop)
        // To a thousandth of a second, so a time and the same time a loop
        // later make the same frame.
        let time = ((remainder < 0 ? remainder + Self.loop : remainder) * 1000).rounded() / 1000
        return frame(swept: min(1, max(0, (time - Self.rests) / Self.sweeps)))
    }

    /// The frame `progress` of the way, from 0 to 1, through the hops: each
    /// comes halfway through its share of the sweep.
    private func frame(swept progress: Double) -> Frame {
        let count = Double(hops.count)
        return Frame(shown: progress == 1 ? hops.count : hops.indices.count { (Double($0) + 0.5) / count <= progress })
    }
}
