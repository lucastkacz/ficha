import FichaCore
import Foundation

/// A script of the card over time's scene (ADR 0062, #710).
public enum CardScript: Sendable, Hashable, CaseIterable {
    case learningSteps
    case relearningSteps
    case desiredRetention
    case longestInterval
    case offerToFlag
    case forgottenOftenAfter
}

/// The card over time's scene as a script moves it.
public struct SettingsCardScene: Sendable {
    public enum Stage: Sendable, Equatable {
        case learning
        case relearning
        case graduated
    }

    public struct Hop: Sendable, Equatable {
        public let rating: Rating
        public let span: Duration
        public let stage: Stage
        public let lapses: Int
        public let offersToFlag: Bool
    }

    public struct Frame: Sendable, Equatable {
        public let shown: Int
    }

    public static let loop = 8.0
    public let script: CardScript
    public let hops: [Hop]
    public let retention: Double
    public let compared: [Hop]
    public let comparedRetention: Double?
    public let longest: Duration?
    public let flagsAfter: Int?
    public private(set) var stillFrame: Frame

    public init(_ script: CardScript, settings: ReviewSettings) throws(SchedulingError) {
        self.script = script
        hops = []
        retention = 0
        compared = []
        comparedRetention = nil
        longest = nil
        flagsAfter = nil
        stillFrame = Frame(shown: 0)
    }

    public func frame(at seconds: Double) -> Frame {
        stillFrame
    }
}
