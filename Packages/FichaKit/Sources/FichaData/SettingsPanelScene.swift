import FichaCore
import Foundation

// The panel's scene and Hold appearances back during's four scripts (ADR
// 0062, #701): the strip like the menu bar with Ficha's icon, and the review
// panel, which drops from under it once the planner says an appearance
// shows up. Each script plays a few minutes of a made-up day, by the
// settings' own values, and asks the planner, `ReviewSettings.appearance`,
// at each moment of its loop, so the scene never copies its rules. The
// app draws it (`App/SettingAnimationView.swift`), and keeps the texts.

/// A script of the panel's scene (ADR 0062, #701): what holds appearances
/// back, and the wait once it ends.
public enum PanelScript: Sendable, Hashable, CaseIterable {
    /// Meetings: a meeting holds the panel back while it's on.
    case meetings
    /// Videos: a video does.
    case videos
    /// Full-screen apps: a full-screen app does.
    case fullScreenApps
    /// Then wait: once what held it back ends, the panel waits that long.
    case thenWait
}

/// The panel's scene as a script moves it, a function of the time in its
/// loop, given to it, never of the clock. In a loop of 6 seconds, what holds
/// appearances back is on until 3 seconds, which stand for its 10 minutes;
/// from 3 to 4 seconds stand for Then wait, whatever its length; and from 4
/// seconds on, for two minutes past it. A card is due all along. The panel
/// drops over 0.6 seconds from the first moment the planner says the
/// appearance shows up, and goes back up into the icon from 5.4 seconds, as
/// if answered. These moments are our own, and provisional.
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
        /// What's left of Then wait once what held it back ended, while
        /// Then wait's script shows it, or nil.
        public let waitLeft: Duration?
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 6.0
    /// The script.
    public let script: PanelScript
    /// What holds appearances back in the scene: its script's, or, for Then
    /// wait, the first of Meetings, Videos and Full-screen apps that's on,
    /// or a Focus, which always is.
    public let suppression: Suppression
    /// Reduce Motion's still frame, which tells the script: what holds it
    /// back on, or, for Then wait, its wait half gone.
    public private(set) var stillFrame: Frame
    /// When the planner first says the appearance shows up, in seconds into
    /// the loop, or nil when it never does, as when active hours are too
    /// short for the wait.
    private let showsFrom: Double?
    /// The wait once what held it back ends, and when the appearance may
    /// come, as the planner says them, by the moment of the loop, in 20ths
    /// of a second.
    private let waits: [Int: Duration]
    /// Then wait's value, which its script shows.
    public let wait: Duration
    /// The made-up day: when its loop starts, ten minutes into active
    /// hours, and when what holds it back ends.
    private let start: Date
    private let ended: Date

    /// When what holds it back goes off, and when the two minutes past the
    /// wait start, in seconds into the loop.
    private static let ends = 3.0
    private static let waitEnds = 4.0
    /// How long the panel takes to drop, and when it goes back up.
    private static let drop = 0.6
    private static let riseStarts = 5.4
    /// The samples of the loop the planner is asked at, a second's worth.
    private static let samplesASecond = 20

    /// The scene for `script` with `settings` as they are, by `calendar`;
    /// or throws when the scheduler can't work out the card's standing.
    public init(_ script: PanelScript, settings: ReviewSettings, calendar: Calendar) throws(SchedulingError) {
        self.script = script
        let suppression: Suppression =
            switch script {
            case .meetings: .meeting
            case .videos: .video
            case .fullScreenApps: .fullScreen
            case .thenWait:
                [Suppression.meeting, .video, .fullScreen].first(where: settings.suppressionsThatApply.contains)
                    ?? .focus
            }
        self.suppression = suppression
        // Ten minutes into active hours, on a day with no change of the
        // clock, a card due an hour before. A calendar has every hour of
        // that day, so the date it can't make never comes.
        let start =
            calendar.date(
                from: DateComponents(year: 2026, month: 1, day: 6, hour: settings.activeHours.start, minute: 10))
            ?? Date(timeIntervalSinceReferenceDate: 0)
        let ended = start.addingTimeInterval(10 * 60)
        let due = start.addingTimeInterval(-60 * 60)
        let createdAt = due.addingTimeInterval(-30 * 86_400)
        let cards = CardsInReviews(
            [(id: 1, standing: .inReviews, decks: ["Deck"], bothWays: false, createdAt: createdAt)],
            log: [
                // Graduated, with Anki's starting ease, as a placement of a day or
                // more needs one.
                ReviewLogEntry(
                    placing: 1, on: Placement(interval: .seconds(3 * 86_400), due: due, ease: 2.5),
                    at: due.addingTimeInterval(-3 * 86_400))
            ])
        let wait = settings.waitAfterSuppression
        self.start = start
        self.ended = ended
        self.wait = wait
        var showsFrom: Double?
        var waits: [Int: Duration] = [:]
        for sample in 0..<Int(Self.loop) * Self.samplesASecond {
            let seconds = Double(sample) / Double(Self.samplesASecond)
            let now = Self.moment(seconds, start: start, ended: ended, wait: wait)
            let signals = SceneSignals(
                suppressions: seconds < Self.ends ? [suppression] : [],
                suppressionEnds: seconds < Self.ends ? [:] : [suppression: ended])
            switch try settings.appearance(
                cards: cards, lastClosing: nil, signals: signals, now: now, calendar: calendar)
            {
            case .show:
                showsFrom = showsFrom ?? seconds
            case .notNow(.tooSoonAfterSuppression(let until)):
                waits[sample] = .seconds(until.timeIntervalSince(now))
            case .notNow:
                break
            }
        }
        self.showsFrom = showsFrom
        self.waits = waits
        // A placeholder, until the frame it stands for is worked out.
        stillFrame = Frame(lowered: 0, suppression: suppression, isOn: true, waitLeft: nil)
        stillFrame = frame(at: script == .thenWait ? 3.5 : 1.5)
    }

    /// The moment of the made-up day `seconds` into the loop stands for:
    /// from `start`, ten minutes until what holds it back ends, at `ended`;
    /// then `wait`, whatever its length; then two minutes past it.
    private static func moment(_ seconds: Double, start: Date, ended: Date, wait: Duration) -> Date {
        if seconds < ends {
            return start.addingTimeInterval(seconds / ends * 10 * 60)
        }
        if seconds < waitEnds {
            return ended.addingTimeInterval((seconds - ends) * wait.timeInterval)
        }
        return ended.adding(wait).addingTimeInterval((seconds - waitEnds) * 60)
    }

    /// The frame `seconds` into the loop, which a time past it, or before
    /// it, wraps into.
    public func frame(at seconds: Double) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: Self.loop)
        let time = remainder < 0 ? remainder + Self.loop : remainder
        var lowered = 0.0
        if let showsFrom, time >= showsFrom {
            lowered = Self.eased(min(1, (time - showsFrom) / Self.drop))
            if time >= Self.riseStarts {
                lowered *= 1 - Self.eased(min(1, (time - Self.riseStarts) / (Self.loop - Self.riseStarts)))
            }
        }
        // The wait the planner said at the sample before, less the time
        // since it.
        var waitLeft: Duration?
        if script == .thenWait {
            let sample = Int((time * Double(Self.samplesASecond)).rounded(.down))
            if let left = waits[sample] {
                let sampled = Self.moment(
                    Double(sample) / Double(Self.samplesASecond), start: start, ended: ended, wait: wait)
                let since = Self.moment(time, start: start, ended: ended, wait: wait).timeIntervalSince(sampled)
                waitLeft = .seconds(max(0, left.timeInterval - since))
            }
        }
        return Frame(lowered: lowered, suppression: suppression, isOn: time < Self.ends, waitLeft: waitLeft)
    }

    /// `progress`, from 0 to 1, eased in and out, as smoothstep eases it,
    /// as the Welcome page's animation does.
    private static func eased(_ progress: Double) -> Double {
        progress * progress * (3 - 2 * progress)
    }
}

/// What the Mac tells the scenes' planner: awake, and what holds
/// appearances back, as a script plays it.
struct SceneSignals: DeviceSignals {
    var isAsleep = false
    var lastWake: Date?
    let idleTime: Duration? = nil
    var suppressions: Set<Suppression> = []
    var suppressionEnds: [Suppression: Date] = [:]
}
