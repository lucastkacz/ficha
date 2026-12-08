import FichaCore
import Foundation

/// A script of the backups' scene (ADR 0062, #710).
public enum BackupsScript: Sendable, Hashable, CaseIterable {
    case backUp
    case backupsToKeep
}

/// The backups' scene as a script moves it.
public struct SettingsBackupsScene: Sendable {
    public struct Frame: Sendable, Equatable {
        public let saved: Int
        public let pile: [Int]
        public let going: Int?
    }

    public static let loop = 8.0
    public let script: BackupsScript
    public let frequency: BackupSettings.Frequency
    public let kept: Int
    public let saves: [Date]
    public private(set) var stillFrame: Frame

    public init(_ script: BackupsScript, backups: BackupSettings, calendar: Calendar) {
        self.script = script
        frequency = backups.frequency
        kept = 0
        saves = []
        stillFrame = Frame(saved: 0, pile: [], going: nil)
    }

    public func frame(at seconds: Double) -> Frame {
        stillFrame
    }
}
