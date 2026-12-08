import FichaCore
import Foundation

// The backups' scene and its two scripts (ADR 0062, #710): a pile of
// backups, the newest on top. Each script walks a made-up stretch of time
// with the Mac in use, and a backup lands whenever the backups' own rule
// says one is due (`BackupSettings.isBackupDue(at:savedAt:calendar:)`); the
// pile keeps the newest, as many as the setting says, as each backup saved
// drops the oldest beyond them (`Engine.backUpNow`). The app draws it
// (`App/SettingAnimationView.swift`).

/// A script of the backups' scene (ADR 0062, #710).
public enum BackupsScript: Sendable, Hashable, CaseIterable {
    /// Back up: a backup lands on the pile each time.
    case backUp
    /// Backups to keep: the pile reaches the number, a new one comes, and
    /// the oldest goes.
    case backupsToKeep
}

/// The backups' scene as a script moves it, a function of the time in its
/// loop, given to it, never of the clock: in an 8-second loop, the backups
/// land in turn, evenly, from 0.3 seconds to 6.8, each taking the oldest
/// beyond the number kept off the pile for 0.6 seconds as it lands. Back up
/// plays four hours, days or weeks, as often as it saves; Backups to keep,
/// two backups more than it keeps, daily. These numbers are our own, and
/// provisional.
public struct SettingsBackupsScene: Sendable {
    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// How many backups landed so far.
        public let saved: Int
        /// The backups on the pile, by the order they were saved in, from
        /// 1, the newest first.
        public let pile: [Int]
        /// The backup going off the pile, or nil.
        public let going: Int?
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 8.0
    public let script: BackupsScript
    /// How often the app backs up, which Back up plays.
    public let frequency: BackupSettings.Frequency
    /// How many backups the pile keeps.
    public let kept: Int
    /// When each backup is saved, in order.
    public let saves: [Date]
    /// Reduce Motion's still frame: every backup landed, the pile as it
    /// ends.
    public private(set) var stillFrame: Frame

    /// How long the backups wait to start, take to land, and the one going
    /// shows, in seconds.
    private static let rests = 0.3
    private static let sweeps = 6.5
    private static let goes = 0.6
    /// How many periods Back up plays.
    private static let periods = 4

    /// The scene for `script` with `backups` as they are, by `calendar`.
    public init(_ script: BackupsScript, backups: BackupSettings, calendar: Calendar) {
        self.script = script
        frequency = script == .backUp ? backups.frequency : .daily
        kept = backups.keptCount
        let period: TimeInterval =
            switch frequency {
            case .hourly: 3_600
            case .daily: 86_400
            case .weekly: 604_800
            }
        let count = script == .backUp ? Self.periods : kept + 2
        // From the start of a Monday, the Mac used every third of a period,
        // a backup saved whenever one is due. A calendar has every hour of
        // that day, so the date it can't make never comes.
        let start =
            calendar.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 0))
            ?? Date(timeIntervalSinceReferenceDate: 0)
        var saves: [Date] = []
        var step = 0
        while saves.count < count, step < count * 3 + 3 {
            let now = start.addingTimeInterval(Double(step) * period / 3)
            if backups.with(frequency).isBackupDue(at: now, savedAt: saves, calendar: calendar) {
                saves.append(now)
            }
            step += 1
        }
        self.saves = saves
        // A placeholder, until the frame it stands for is worked out.
        stillFrame = Frame(saved: 0, pile: [], going: nil)
        stillFrame = frame(swept: 1)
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

    /// The frame `progress` of the way, from 0 to 1, through the backups:
    /// each lands halfway through its share of the sweep.
    private func frame(swept progress: Double) -> Frame {
        let count = Double(saves.count)
        let lands = saves.indices.map { (Double($0) + 0.5) / count }
        let saved = progress == 1 ? saves.count : lands.count { $0 <= progress }
        let pile = Array((max(1, saved - kept + 1)...max(1, saved)).reversed()).filter { $0 <= saved }
        var going: Int?
        if saved > kept, progress < 1, (progress - lands[saved - 1]) * Self.sweeps < Self.goes {
            going = saved - kept
        }
        return Frame(saved: saved, pile: pile, going: going)
    }
}

extension BackupSettings {
    /// These settings, backing up as often as `frequency` says.
    fileprivate func with(_ frequency: Frequency) -> BackupSettings {
        var settings = self
        settings.frequency = frequency
        return settings
    }
}
