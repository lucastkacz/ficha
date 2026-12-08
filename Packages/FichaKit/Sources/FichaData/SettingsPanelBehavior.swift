import FichaCore
import Foundation

// The panel's scene as General's and Panel's six settings move it (ADR
// 0062, #709): the strip like the menu bar, with Ficha's icon, and the
// review panel dropping from under it, as Hold appearances back during's
// scripts draw it (`SettingsPanelScene`). Each script plays a few moments
// by the setting's own value: the icon at login, the count beside it,
// which the menu bar's own count gives (`ReviewSettings.dueToday`), the
// app's size a step up and down (`CardSize`), the keyboard as Take the
// keyboard's mode says (`FocusMode.takesKeyboard`), and the panel left
// untouched. The app draws it (`App/SettingAnimationView.swift`).

/// A script of the panel's scene for General's and Panel's settings (ADR
/// 0062, #709).
public enum PanelBehaviorScript: Sendable, Hashable, CaseIterable {
    /// Start at login: the Mac logs in, and the icon is there on its own.
    case startAtLogin
    /// Show how many cards are due in the menu bar: a number beside the
    /// icon; off, the icon alone.
    case dueCount
    /// Size: the panel and its card grow and shrink with ⌘+ and ⌘−.
    case size
    /// Take the keyboard: the panel drops, and the keys go to it as the
    /// mode chosen says, after a click, once typing stops, or at once.
    case takeTheKeyboard
    /// Idle for: typing stops, and after that long the panel takes the
    /// keys.
    case idleFor
    /// Close it when untouched for: nobody touches the panel, it goes back
    /// up, and its card comes back later.
    case closeWhenUntouched
}

/// The panel's scene as General's and Panel's scripts move it, a function
/// of the time in its loop, given to it, never of the clock. In a loop of
/// 6 seconds: the Mac logs in at 1 second and the icon comes at 1.6; three
/// cards fall due at 1, 2.5 and 4 seconds, which stand for minutes; ⌘+ or
/// ⌘− is pressed at 1.5 seconds and the other at 3.5, each showing for 0.6;
/// the panel drops at 1 second while the user types until 3, and the 1
/// second after it stands for Idle for, whatever its length; a click comes
/// at 4.5 seconds; and, untouched, the panel drops at 0.6 seconds and goes
/// back up at 4.8, the 3.6 seconds between standing for Close it when
/// untouched for. These moments are our own, and provisional.
public struct SettingsPanelBehavior: Sendable {
    /// A key that changes the app's size (ADR 0056).
    public enum SizeKey: Sendable, Equatable {
        /// ⌘+.
        case larger
        /// ⌘−.
        case smaller
    }

    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// How far the panel has come down from under the icon: from 0, up
        /// in it, to 1, where it rests.
        public let lowered: Double
        /// Whether the Mac has logged in.
        public let loggedIn: Bool
        /// Whether Ficha's icon shows in the menu bar.
        public let iconShows: Bool
        /// The number beside the icon, or nil for the icon alone.
        public let dueCount: Int?
        /// The size the panel and its card show at.
        public let size: CardSize
        /// The key being pressed, or nil.
        public let pressed: SizeKey?
        /// Whether the user is typing in another app.
        public let typing: Bool
        /// How long the user has been idle since typing stopped, or nil
        /// while the script doesn't show it.
        public let idle: Duration?
        /// Whether the panel has the keyboard.
        public let hasKeyboard: Bool
        /// Whether the user has clicked the panel.
        public let clicked: Bool
        /// How long the panel has left before it closes untouched, or nil
        /// while the script doesn't show it.
        public let untouchedLeft: Duration?
        /// Whether the panel went back up untouched, and its card comes
        /// back later.
        public let comesBackLater: Bool
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 6.0
    /// The script.
    public let script: PanelBehaviorScript
    /// Take the keyboard's mode, which its script plays, or the once-idle
    /// one, which Idle for's plays.
    public let focusMode: FocusMode
    /// Idle for's value, which both keyboard scripts play.
    public let idleBeforeTakingKeyboard: Duration
    /// Close it when untouched for's value.
    public let autoClose: Duration
    /// Reduce Motion's still frame, which tells the script.
    public private(set) var stillFrame: Frame
    /// Whether the app starts at login, and shows how many cards are due.
    private let startsAtLogin: Bool
    private let showsDueCount: Bool
    /// The app's size, and the sizes ⌘+ or ⌘− and then the other show.
    private let sizes: (first: CardSize, second: CardSize, firstKey: SizeKey)
    /// The menu bar's count at each card's due moment, in the loop's order.
    private let dueCounts: [Int]

    /// When the cards fall due, in seconds into the loop.
    private static let dueAt = [1.0, 2.5, 4.0]
    /// When the Mac logs in, and the icon comes.
    private static let logsIn = 1.0
    private static let iconComes = 1.6
    /// When the keys are pressed, and how long each shows.
    private static let presses = (first: 1.5, second: 3.5, shows: 0.6)
    /// When the panel drops while the user types, how long it takes, when
    /// typing stops, how long stands for Idle for, when the click comes, and
    /// when the panel goes back up.
    private static let drops = 1.0
    private static let drop = 0.6
    private static let typingStops = 3.0
    private static let standsForIdle = 1.0
    private static let clickAt = 4.5
    private static let riseStarts = 5.4
    /// When the untouched panel drops, and goes back up.
    private static let untouchedDrops = 0.6
    private static let untouchedRises = 4.8

    /// The scene for `script` with `values` as they are, by `calendar`; or
    /// throws when the scheduler can't work out the cards' standing.
    public init(_ script: PanelBehaviorScript, values: SettingValues, calendar: Calendar) throws(SchedulingError) {
        self.script = script
        let settings = values.review
        focusMode = script == .idleFor ? .onceIdle : settings.focusMode
        idleBeforeTakingKeyboard = settings.idleBeforeTakingKeyboard
        autoClose = settings.autoClose
        startsAtLogin = values.startsAtLogin
        showsDueCount = values.showsDueCount
        // ⌘+ first, unless the size is the largest, where ⌘− comes first.
        let size = values.size
        sizes =
            size.larger == size
            ? (first: size, second: size.smaller, firstKey: .smaller)
            : (first: size, second: size.larger, firstKey: .larger)
        dueCounts = try script == .dueCount ? Self.dueCounts(settings: settings, calendar: calendar) : []
        // A placeholder, until the frame it stands for is worked out.
        stillFrame = Frame(
            lowered: 0, loggedIn: true, iconShows: true, dueCount: nil, size: size, pressed: nil, typing: false,
            idle: nil, hasKeyboard: false, clicked: false, untouchedLeft: nil, comesBackLater: false)
        let still: Double =
            switch script {
            case .startAtLogin, .closeWhenUntouched: 3
            case .dueCount: 4.5
            case .size: 2.5
            case .takeTheKeyboard, .idleFor: 4.6
            }
        stillFrame = frame(at: still)
    }

    /// How many cards the menu bar counts as each of three cards falls due,
    /// a minute apart, ten minutes into active hours on a made-up day, as
    /// it counts them (`ReviewSettings.dueToday`).
    private static func dueCounts(settings: ReviewSettings, calendar: Calendar) throws(SchedulingError) -> [Int] {
        // A calendar has every hour of that day, so the date it can't make
        // never comes.
        let start =
            calendar.date(
                from: DateComponents(year: 2026, month: 1, day: 6, hour: settings.activeHours.start, minute: 10))
            ?? Date(timeIntervalSinceReferenceDate: 0)
        let dues = dueAt.map { start.addingTimeInterval($0 * 60) }
        let createdAt = start.addingTimeInterval(-30 * 86_400)
        let cards = CardsInReviews(
            dues.indices.map { index in
                (
                    id: Int64(index + 1), standing: CardStanding.inReviews, decks: ["Deck"], bothWays: false,
                    createdAt: createdAt
                )
            },
            log: dues.enumerated().map { index, due in
                // Graduated, with Anki's starting ease, as a placement of a
                // day or more needs one.
                ReviewLogEntry(
                    placing: Int64(index + 1), on: Placement(interval: .seconds(3 * 86_400), due: due, ease: 2.5),
                    at: due.addingTimeInterval(-3 * 86_400))
            })
        var counts: [Int] = []
        for due in dues {
            counts.append(try settings.dueToday(cards: cards, now: due, calendar: calendar).due)
        }
        return counts
    }

    /// The frame `seconds` into the loop, which a time past it, or before
    /// it, wraps into.
    public func frame(at seconds: Double) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: Self.loop)
        // To a thousandth of a second, so a time and the same time a loop
        // later make the same frame.
        let time = ((remainder < 0 ? remainder + Self.loop : remainder) * 1000).rounded() / 1000
        switch script {
        case .startAtLogin:
            return frame(loggedIn: time >= Self.logsIn, iconShows: startsAtLogin && time >= Self.iconComes)
        case .dueCount:
            let count = Self.dueAt.indices.last { Self.dueAt[$0] <= time }.map { dueCounts[$0] } ?? 0
            return frame(dueCount: showsDueCount ? count : nil)
        case .size:
            return sizeFrame(at: time)
        case .takeTheKeyboard, .idleFor:
            return keyboardFrame(at: time)
        case .closeWhenUntouched:
            return untouchedFrame(at: time)
        }
    }

    /// The frame at `time` for Size: the panel resting, at the app's size,
    /// then a step up or down after the first key, and back after the other.
    private func sizeFrame(at time: Double) -> Frame {
        let second = sizes.firstKey == .larger ? SizeKey.smaller : .larger
        let pressed: SizeKey? =
            if time >= Self.presses.first, time < Self.presses.first + Self.presses.shows {
                sizes.firstKey
            } else if time >= Self.presses.second, time < Self.presses.second + Self.presses.shows {
                second
            } else {
                nil
            }
        let size = time >= Self.presses.first && time < Self.presses.second ? sizes.second : sizes.first
        return frame(lowered: 1, size: size, pressed: pressed)
    }

    /// The frame at `time` for the keyboard's scripts: the panel drops while
    /// the user types; once typing stops, the idle time grows, the second
    /// after it standing for Idle for; and the panel takes the keys as its
    /// mode says, or once the click comes.
    private func keyboardFrame(at time: Double) -> Frame {
        let lowered = Self.lowered(at: time, drops: Self.drops, rises: Self.riseStarts)
        let typing = time < Self.typingStops
        let idle: Duration? =
            typing ? nil : idleBeforeTakingKeyboard * ((time - Self.typingStops) / Self.standsForIdle)
        let clicked = focusMode == .never && time >= Self.clickAt
        let isDown = time >= Self.drops + Self.drop
        let takes = focusMode.takesKeyboard(idle: idle ?? .zero, after: idleBeforeTakingKeyboard)
        return frame(
            lowered: lowered, typing: typing, idle: idle, hasKeyboard: isDown && (takes || clicked), clicked: clicked)
    }

    /// The frame at `time` for Close it when untouched for: the panel drops,
    /// waits untouched as long as the setting says, goes back up, and its
    /// card comes back later.
    private func untouchedFrame(at time: Double) -> Frame {
        let lowered = Self.lowered(at: time, drops: Self.untouchedDrops, rises: Self.untouchedRises)
        let waits = Self.untouchedDrops + Self.drop
        let left: Duration? =
            time >= waits && time < Self.untouchedRises
            ? autoClose * (1 - (time - waits) / (Self.untouchedRises - waits)) : nil
        return frame(
            lowered: lowered, untouchedLeft: left, comesBackLater: time >= Self.untouchedRises + Self.drop)
    }

    /// How far down the panel is at `time`, dropping from `drops` and going
    /// back up from `rises`, each over `drop`.
    private static func lowered(at time: Double, drops: Double, rises: Double) -> Double {
        let down = eased(min(1, max(0, (time - drops) / drop)))
        return down * (1 - eased(min(1, max(0, (time - rises) / drop))))
    }

    /// A frame of the scene: the Mac logged in with Ficha's icon, the panel
    /// up, at the app's size, but for what's given.
    private func frame(
        lowered: Double = 0, loggedIn: Bool = true, iconShows: Bool = true, dueCount: Int? = nil,
        size: CardSize? = nil, pressed: SizeKey? = nil, typing: Bool = false, idle: Duration? = nil,
        hasKeyboard: Bool = false, clicked: Bool = false, untouchedLeft: Duration? = nil,
        comesBackLater: Bool = false
    ) -> Frame {
        Frame(
            lowered: lowered, loggedIn: loggedIn, iconShows: iconShows, dueCount: dueCount,
            size: size ?? sizes.first, pressed: pressed, typing: typing, idle: idle, hasKeyboard: hasKeyboard,
            clicked: clicked, untouchedLeft: untouchedLeft, comesBackLater: comesBackLater)
    }

    /// `progress`, from 0 to 1, eased in and out, as smoothstep eases it,
    /// as the Welcome page's animation does.
    private static func eased(_ progress: Double) -> Double {
        progress * progress * (3 - 2 * progress)
    }
}
