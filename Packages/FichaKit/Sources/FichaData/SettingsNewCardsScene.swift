import FichaCore
import Foundation

/// A script of How fast? and Up next (ADR 0062, #709).
public enum NewCardsScript: Sendable, Hashable, CaseIterable {
    case howFast
    case upNext
}

/// The days new cards come in, on the line of the day's scene.
public struct SettingsNewCardsScene: Sendable {
    public struct Deck: Sendable, Equatable {
        public let newCards: Int
        public let metOnDay: Int?
    }

    public struct Day: Sendable, Equatable {
        public let index: Int
        public let cards: [Int]
    }

    public struct Frame: Sendable, Equatable {
        public let now: Double
        public let shown: Int
        public let met: Int
    }

    public static let loop = 8.0
    public let script: NewCardsScript
    public let newCardsPerDay: Int
    public let decks: [Deck]
    public let days: [Day]
    public let shows: Int
    public private(set) var stillFrame: Frame

    public init(_ script: NewCardsScript, settings: ReviewSettings, calendar: Calendar) {
        self.script = script
        newCardsPerDay = 0
        decks = []
        days = []
        shows = 0
        stillFrame = Frame(now: 0, shown: 0, met: 0)
    }

    public func frame(at seconds: Double) -> Frame {
        stillFrame
    }
}
