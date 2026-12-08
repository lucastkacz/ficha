import FichaCore
import Foundation

/// A script of the panel's scene (ADR 0062, #701): what holds appearances
/// back, and the wait once it ends.
public enum PanelScript: Sendable, Hashable, CaseIterable {
    case meetings
    case videos
    case fullScreenApps
    case thenWait
}

/// The panel's scene as a script moves it.
public struct SettingsPanelScene: Sendable {
    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// How far the panel has come down from under the icon: from 0, up
        /// in it, to 1, where it rests.
        public let lowered: Double
        /// What holds appearances back in the scene.
        public let suppression: Suppression
        /// Whether it's on.
        public let isOn: Bool
        /// What's left of the wait once it ended, while the scene shows it.
        public let waitLeft: Duration?
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 6.0
    /// The script.
    public let script: PanelScript
    /// What holds appearances back in the scene.
    public let suppression: Suppression
    /// Reduce Motion's still frame.
    public let stillFrame: Frame

    /// The scene for `script` with `settings` as they are, by `calendar`.
    public init(_ script: PanelScript, settings: ReviewSettings, calendar: Calendar) throws(SchedulingError) {
        self.script = script
        suppression = .focus
        stillFrame = Frame(lowered: -1, suppression: .focus, isOn: false, waitLeft: nil)
    }

    /// The frame `seconds` into the loop.
    public func frame(at seconds: Double) -> Frame {
        stillFrame
    }
}
