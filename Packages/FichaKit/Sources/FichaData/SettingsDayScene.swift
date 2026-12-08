import FichaCore
import Foundation

/// A script of the day's scene (ADR 0062, #708): one of When Ficha shows
/// up's seven settings.
public enum DayScript: Sendable, Hashable, CaseIterable {
    case startAt
    case endAt
    case apart
    case cardsPerAppearance
    case reviewsADay
    case bringAlong
    case afterWaking
}

/// The day's scene as a script moves it.
public struct SettingsDayScene: Sendable {
    /// An appearance in the scene's day.
    public struct Appearance: Sendable, Equatable {
        /// When it comes, as a share of Ficha's day, from 0 at its start to
        /// 1 at the next day's.
        public let at: Double
        /// How many cards it brings.
        public let cards: Int
        /// How many reviews the day had with it.
        public let reviews: Int
    }

    /// What the script points at, over the day.
    public enum Callout: Sendable, Equatable {
        /// An hour, active hours' start or end, at its share of the day.
        case hour(Int, at: Double)
        /// A span of the day, as long as the setting's value.
        case span(from: Double, to: Double, length: Duration)
        /// The cards an appearance brings at most, over the first.
        case cards(Int, at: Double)
        /// The reviews the day had so far, and its limit, or nil for none.
        case reviews(limit: Int?)
    }

    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// Where the line sweeping the day is, as a share of the day.
        public let now: Double
        /// How many of the appearances it passed.
        public let shown: Int
        /// The reviews the appearances it passed brought.
        public let reviews: Int
        /// Whether it says how many cards wait for the next day.
        public let showsWaiting: Bool

        public init(now: Double, shown: Int, reviews: Int, showsWaiting: Bool) {
            self.now = now
            self.shown = shown
            self.reviews = reviews
            self.showsWaiting = showsWaiting
        }
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 8.0
    public let script: DayScript
    /// The bar of Ficha's day, with the active hours.
    public let bar: FichasDayBar
    /// The day's appearances, earliest first.
    public let appearances: [Appearance]
    /// How many of the script's cards due that day wait for the next.
    public let waitingForNextDay: Int
    /// When the Mac sleeps, as shares of the day, for After the Mac wakes.
    public let asleep: ClosedRange<Double>?
    public let callout: Callout
    /// The stretch of the day the scene shows, as shares of it.
    public let shows: ClosedRange<Double>
    /// Reduce Motion's still frame.
    public let stillFrame: Frame

    /// The scene for `script` with `settings` as they are, by `calendar`.
    public init(_ script: DayScript, settings: ReviewSettings, calendar: Calendar) throws(SchedulingError) {
        self.script = script
        bar = FichasDayBar(settings)
        appearances = []
        waitingForNextDay = -1
        asleep = nil
        callout = .reviews(limit: nil)
        shows = 0...1
        stillFrame = Frame(now: -1, shown: -1, reviews: -1, showsWaiting: false)
    }

    /// The frame `seconds` into the loop.
    public func frame(at seconds: Double) -> Frame {
        stillFrame
    }
}
