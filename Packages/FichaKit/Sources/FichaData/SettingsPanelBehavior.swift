import FichaCore
import Foundation

/// A script of the panel's scene for General's and Panel's settings (ADR
/// 0062, #709).
public enum PanelBehaviorScript: Sendable, Hashable, CaseIterable {
    case startAtLogin
    case dueCount
    case size
    case takeTheKeyboard
    case idleFor
    case closeWhenUntouched
}

/// The panel's scene as General's and Panel's scripts move it.
public struct SettingsPanelBehavior: Sendable {
    /// A key that changes the app's size.
    public enum SizeKey: Sendable, Equatable {
        case larger
        case smaller
    }

    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        public let lowered: Double
        public let loggedIn: Bool
        public let iconShows: Bool
        public let dueCount: Int?
        public let size: CardSize
        public let pressed: SizeKey?
        public let typing: Bool
        public let idle: Duration?
        public let hasKeyboard: Bool
        public let clicked: Bool
        public let untouchedLeft: Duration?
        public let comesBackLater: Bool
    }

    public static let loop = 6.0
    public let script: PanelBehaviorScript
    public let idleBeforeTakingKeyboard: Duration
    public private(set) var stillFrame: Frame

    public init(_ script: PanelBehaviorScript, values: SettingValues, calendar: Calendar) throws(SchedulingError) {
        self.script = script
        idleBeforeTakingKeyboard = .zero
        stillFrame = Frame(
            lowered: 0, loggedIn: false, iconShows: false, dueCount: nil, size: values.size, pressed: nil,
            typing: false, idle: nil, hasKeyboard: false, clicked: false, untouchedLeft: nil, comesBackLater: false)
    }

    public func frame(at seconds: Double) -> Frame {
        stillFrame
    }
}
