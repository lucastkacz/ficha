import FichaCore
import Foundation

// Settings' six tabs (ADR 0033, ADR 0034, ADR 0041, ADR 0056, #492, #663),
// each row where the desktop mock placed it, which Lucas approved on
// 2026-11-25, with Panel since 2026-12-05: General, with the app's Size and
// About at its foot, Photo credits… among it (ADR 0050); Pace, How fast? and
// the queue new cards come from; Interruptions, when the review panel shows
// up, with the bar of Ficha's day under the active hours and the reviews a
// day under the cards per appearance (ADR 0046), and what holds it back;
// Panel, how the review panel behaves once it's up on its own; Sync; and
// Advanced, Anki's settings, Next day starts at among them, there but out
// of sight, the offer to flag a card forgotten often, the backups and
// Diagnostics. Which tab lists which section, and which section which rows,
// is decided here, and so is how each row says what it does, by a line
// under its name, which the app words, or by its section's footer (ADR
// 0056): the app draws each tab from it, in its order, so no row is lost on
// the way, and none comes without saying what it does. So is which setting
// has an ⓘ, where it sits, the animation and line its popover shows, and
// which popover is open, one at a time (ADR 0062).

/// A tab of the Settings window. Its raw value is how the app's preferences
/// keep the tab Settings was left on, and its tab's identifier, so it never
/// changes.
public enum SettingsTab: String, Sendable, CaseIterable {
    case general
    case pace
    case interruptions
    case panel
    case sync
    case advanced

    /// The tab that holds the rows of the tab `stored` named, as the app's
    /// preferences kept the tab Settings was left on, one of these or of
    /// the seven tabs before #492, so Settings opens where those rows are:
    /// nil for a name no tab had. The Review panel tab's rows went to
    /// Interruptions with #492, and on to Panel with #663.
    public init?(stored: String) {
        switch stored {
        case "appearances": self = .interruptions
        case "reviewPanel": self = .panel
        // Scheduling's was the Ladder tab's, which it replaced (#404).
        case "ladder", "backups": self = .advanced
        case "about": self = .general
        default: self.init(rawValue: stored)
        }
    }

    /// The tabs Settings shows, in their order: Sync only in an app that
    /// syncs.
    public static func shown(syncing: Bool) -> [SettingsTab] {
        allCases.filter { $0 != .sync || syncing }
    }

    /// The tab's sections, in the order it shows them.
    public var sections: [SettingsSection] {
        switch self {
        case .general: [.general, .size, .about]
        case .pace: [.howFast, .upNext]
        case .interruptions: [.whenFichaShowsUp, .holdAppearancesBack]
        case .panel: [.reviewPanel]
        case .sync: [.sync, .decksToSync]
        case .advanced:
            [
                .learningSteps, .relearningSteps, .retention, .nextDay, .forgottenOften, .backups, .copies,
                .diagnostics,
            ]
        }
    }
}

/// A section of a tab of Settings: its rows, under its heading, when it has
/// one, and over its footer, which the app writes.
public enum SettingsSection: Sendable, CaseIterable {
    /// General's first: what the app does around the cards.
    case general
    /// Size, the app's, with the keys that change it from any window under
    /// it (ADR 0056).
    case size
    /// About, at General's foot: which version of the app this is, its
    /// privacy policy, and the credits of the photos in Ficha's decks.
    case about
    /// How fast?: the three paces.
    case howFast
    /// Up next: the queue new cards come from.
    case upNext
    /// When the review panel shows up on its own.
    case whenFichaShowsUp
    /// What holds an appearance back.
    case holdAppearancesBack
    /// How the review panel behaves when it shows up on its own: Panel's
    /// one section (#663).
    case reviewPanel
    /// Sync through iCloud, and which cards sync.
    case sync
    /// The decks to sync, while only the cards in the decks the user chooses
    /// sync.
    case decksToSync
    /// The learning steps.
    case learningSteps
    /// The relearning steps.
    case relearningSteps
    /// The desired retention and the longest interval.
    case retention
    /// The hour Ficha's day starts at, Anki's "Next day starts at"
    /// (ADR 0045).
    case nextDay
    /// The offer to flag a card the user forgets often.
    case forgottenOften
    /// How the app backs up on its own, the last backup, and the folder the
    /// copies are in.
    case backups
    /// The copies of the user's cards, to restore or delete.
    case copies
    /// Diagnostics.
    case diagnostics

    /// The section's rows, in the order it shows them.
    public var rows: [SettingsRow] {
        switch self {
        case .general: [.startAtLogin, .dueCountInMenuBar]
        case .size: [.size]
        case .about: [.version, .privacyPolicy, .photoCredits]
        case .howFast: [.pace]
        case .upNext: [.queue]
        case .whenFichaShowsUp:
            [
                .activeHoursStart, .activeHoursEnd, .fichasDay, .separation, .cardsPerAppearance, .reviewsADay,
                .lookAhead, .waitAfterWaking,
            ]
        case .holdAppearancesBack: [.meetings, .videos, .fullScreenApps, .waitAfterSuppression]
        case .reviewPanel: [.takeTheKeyboard, .idleBeforeTakingTheKeyboard, .closeWhenUntouched]
        case .sync: [.syncWithICloud, .cardsToSync]
        case .decksToSync: [.decksToSync]
        case .learningSteps: [.learningSteps]
        case .relearningSteps: [.relearningSteps]
        case .retention: [.desiredRetention, .longestInterval]
        case .nextDay: [.nextDayStartsAt]
        case .forgottenOften: [.offerToFlag, .forgottenOftenAfter]
        case .backups: [.backupFrequency, .backupsKept, .lastBackup, .backupsFolder]
        case .copies: [.copies]
        case .diagnostics: [.diagnostics]
        }
    }
}

/// A row of Settings: a setting the user changes, or what a row says or does.
public enum SettingsRow: Sendable, CaseIterable {
    /// Whether the app starts at login.
    case startAtLogin
    /// Whether the menu bar shows how many cards are due.
    case dueCountInMenuBar
    /// The app's one size: how large its text, rows and cards show, in
    /// every window (ADR 0056).
    case size
    /// Which version of the app this is.
    case version
    /// The link to Ficha's privacy policy.
    case privacyPolicy
    /// Photo credits…, which lists every photo of Ficha's decks with its
    /// author, its license and their links (`PhotoCredits`, #610).
    case photoCredits
    /// How fast?: the pace, the new cards a day for every deck together,
    /// which the Appearances tab's New cards per day set before.
    case pace
    /// The queue new cards come from, with Put it first.
    case queue
    /// The hour active hours start at.
    case activeHoursStart
    /// The hour active hours end at, which comes before the one they start
    /// at when they cross midnight (ADR 0045).
    case activeHoursEnd
    /// The bar of Ficha's day, with the active hours inside it, and, while
    /// they pass its start, the warning and the button that starts the day
    /// where they end (`FichasDayBar`).
    case fichasDay
    /// The least time between two appearances.
    case separation
    /// How many cards an appearance brings.
    case cardsPerAppearance
    /// How many reviews of graduated cards a day brings at most, or no limit:
    /// the reviews a day (ADR 0046).
    case reviewsADay
    /// How soon a card due later may come along.
    case lookAhead
    /// How long an appearance waits once the Mac wakes.
    case waitAfterWaking
    /// Whether a meeting holds appearances back.
    case meetings
    /// Whether a video holds appearances back.
    case videos
    /// Whether a full-screen app holds appearances back.
    case fullScreenApps
    /// How long an appearance waits once what held it back ends.
    case waitAfterSuppression
    /// When the review panel takes the keyboard as it shows up on its own.
    case takeTheKeyboard
    /// How long the user is idle before the panel takes the keyboard.
    case idleBeforeTakingTheKeyboard
    /// How long the panel stays open untouched.
    case closeWhenUntouched
    /// Whether cards sync through iCloud.
    case syncWithICloud
    /// Whether every card syncs, or only those in the decks the user chooses.
    case cardsToSync
    /// The decks to choose, while only their cards sync.
    case decksToSync
    /// The learning steps.
    case learningSteps
    /// The relearning steps.
    case relearningSteps
    /// The desired retention.
    case desiredRetention
    /// The longest interval.
    case longestInterval
    /// The hour Ficha's day starts at, which syncs.
    case nextDayStartsAt
    /// Whether the panel offers to flag a card the user forgets often.
    case offerToFlag
    /// After how many lapses the panel offers it.
    case forgottenOftenAfter
    /// The folder the copies are in, with Show in Finder.
    case backupsFolder
    /// How often the app backs up on its own.
    case backupFrequency
    /// How many backups it keeps.
    case backupsKept
    /// When the last backup was saved, with Back Up Now.
    case lastBackup
    /// Every copy, with Restore… and Delete….
    case copies
    /// The button that opens the Diagnostics window.
    case diagnostics
}

/// How a row of Settings says what it does (ADR 0056, #663).
public enum SettingsRowExplanation: Sendable, Hashable {
    /// A line under its name, at most about fourteen words, which
    /// `SettingsRow.line(with:)` picks and the app words.
    case line
    /// Its own line under its name, from before #663, whose words it keeps:
    /// Meetings', Videos' and Diagnostics'.
    case itsOwnLine
    /// Its section's footer, which says it: Size, How fast?, Up next, the
    /// learning and relearning steps, the offer to flag a card forgotten
    /// often with its count, and Decks to sync's ticks.
    case itsSectionsFooter
    /// It holds no setting: what it says or does is all it is, such as the
    /// version, the bar of Ficha's day or the copies.
    case holdsNoSetting
}

/// The line under a row's name that says what its setting does, which the
/// app words, from its String Catalog (ADR 0056, #663).
public enum SettingsLine: Sendable, Hashable {
    /// The row's one line, whatever its setting holds.
    case of(SettingsRow)
    /// Take the keyboard's line, which says what the option chosen does.
    case takeTheKeyboard(FocusMode)
}

extension SettingsRow {
    /// How the row says what it does.
    public var explanation: SettingsRowExplanation {
        switch self {
        case .meetings, .videos, .diagnostics: .itsOwnLine
        case .size, .pace, .queue, .learningSteps, .relearningSteps, .offerToFlag, .forgottenOftenAfter, .decksToSync:
            .itsSectionsFooter
        case .version, .privacyPolicy, .photoCredits, .fichasDay, .backupsFolder, .lastBackup, .copies:
            .holdsNoSetting
        case .startAtLogin, .dueCountInMenuBar, .activeHoursStart, .activeHoursEnd, .separation,
            .cardsPerAppearance, .reviewsADay, .lookAhead, .waitAfterWaking, .fullScreenApps,
            .waitAfterSuppression, .takeTheKeyboard, .idleBeforeTakingTheKeyboard, .closeWhenUntouched,
            .syncWithICloud, .cardsToSync, .desiredRetention, .longestInterval, .nextDayStartsAt,
            .backupFrequency, .backupsKept:
            .line
        }
    }

    /// The line under the row's name, with `settings` as they are, or nil
    /// for a row that says what it does otherwise, or holds no setting:
    /// Take the keyboard's says what its option chosen does.
    public func line(with settings: ReviewSettings) -> SettingsLine? {
        guard explanation == .line else { return nil }
        return self == .takeTheKeyboard ? .takeTheKeyboard(settings.focusMode) : .of(self)
    }
}

/// A setting's animation (ADR 0062, #701): the scene it's drawn on, with
/// the setting's script, which says what moves in it and when.
public enum SettingAnimation: Sendable, Hashable {
    /// The panel's scene: the strip like the menu bar, with Ficha's icon,
    /// and the review panel dropping from under it.
    case panel(PanelScript)
    /// The panel's scene, as General's and Panel's settings move it: the
    /// icon at login, the count beside it, the panel's size, the keyboard
    /// and the panel left untouched (#709).
    case panelBehavior(PanelBehaviorScript)
    /// The day's scene: a line of Ficha's day, with the active hours on it
    /// and appearances as marks, each with its cards.
    case day(DayScript)
    /// The day's scene over days: the new cards each day brings, by the
    /// pace, and the decks met in turn (#709).
    case newCards(NewCardsScript)
    /// A card over time: its intervals as steps that grow (#710).
    case card(CardScript)
    /// Backups: a pile of backups, the newest on top (#710).
    case backups(BackupsScript)
    /// iCloud: two devices and the cards between them (#711).
    case iCloud(ICloudScript)
}

/// Whether a row of Settings has an animation, which an ⓘ opens.
public enum SettingsRowAnimation: Sendable, Hashable {
    /// Its animation: the row shows its ⓘ.
    case animation(SettingAnimation)
    /// None yet: the row holds a setting, whose animation a later issue
    /// builds, and shows no ⓘ until then (ADR 0062).
    case notYet
    /// None ever: the row holds no setting.
    case holdsNoSetting
}

/// Where a row's ⓘ sits (ADR 0062, provisional).
public enum SettingsInfoPlace: Sendable, Hashable {
    /// After the setting's name, on its row.
    case afterItsName
    /// On its section's heading, for a setting with no name on a row of its
    /// own.
    case onItsSectionsHeading
}

/// The line an ⓘ's popover shows under the animation: the one that says
/// what the setting does, under its name or in its section's footer.
public enum SettingsPopoverLine: Sendable, Hashable {
    /// The line under its name, as `SettingsRow.line(with:)` picks it.
    case line(SettingsLine)
    /// Its own line under its name, from before #663: Meetings' and Videos'.
    case itsOwnLine(SettingsRow)
    /// Its section's footer.
    case sectionsFooter(SettingsSection)
}

extension SettingsRow {
    /// The row's animation, none yet, or none ever: a row that holds no
    /// setting has none, and a setting shows no ⓘ until its animation is
    /// built, by tab, Interruptions first (ADR 0062).
    public var animation: SettingsRowAnimation {
        switch self {
        case .version, .privacyPolicy, .photoCredits, .fichasDay, .backupsFolder, .lastBackup, .copies, .diagnostics:
            .holdsNoSetting
        case .meetings: .animation(.panel(.meetings))
        case .videos: .animation(.panel(.videos))
        case .fullScreenApps: .animation(.panel(.fullScreenApps))
        case .waitAfterSuppression: .animation(.panel(.thenWait))
        case .activeHoursStart: .animation(.day(.startAt))
        case .activeHoursEnd: .animation(.day(.endAt))
        case .separation: .animation(.day(.apart))
        case .cardsPerAppearance: .animation(.day(.cardsPerAppearance))
        case .reviewsADay: .animation(.day(.reviewsADay))
        case .lookAhead: .animation(.day(.bringAlong))
        case .waitAfterWaking: .animation(.day(.afterWaking))
        case .startAtLogin: .animation(.panelBehavior(.startAtLogin))
        case .dueCountInMenuBar: .animation(.panelBehavior(.dueCount))
        case .size: .animation(.panelBehavior(.size))
        case .pace: .animation(.newCards(.howFast))
        case .queue: .animation(.newCards(.upNext))
        case .takeTheKeyboard: .animation(.panelBehavior(.takeTheKeyboard))
        case .idleBeforeTakingTheKeyboard: .animation(.panelBehavior(.idleFor))
        case .closeWhenUntouched: .animation(.panelBehavior(.closeWhenUntouched))
        case .learningSteps: .animation(.card(.learningSteps))
        case .relearningSteps: .animation(.card(.relearningSteps))
        case .desiredRetention: .animation(.card(.desiredRetention))
        case .longestInterval: .animation(.card(.longestInterval))
        case .nextDayStartsAt: .animation(.day(.nextDayStartsAt))
        case .offerToFlag: .animation(.card(.offerToFlag))
        case .forgottenOftenAfter: .animation(.card(.forgottenOftenAfter))
        case .backupFrequency: .animation(.backups(.backUp))
        case .backupsKept: .animation(.backups(.backupsToKeep))
        case .syncWithICloud, .cardsToSync, .decksToSync:
            .notYet
        }
    }

    /// Where the row's ⓘ sits once its animation is built, or nil for a row
    /// that holds no setting: on its section's heading for a setting with
    /// no name on a row of its own, the paces, the queue, the learning and
    /// relearning steps and the decks to sync, and after its name for the
    /// rest (ADR 0062, provisional).
    public var infoPlace: SettingsInfoPlace? {
        switch self {
        case .pace, .queue, .learningSteps, .relearningSteps, .decksToSync: .onItsSectionsHeading
        default: animation == .holdsNoSetting ? nil : .afterItsName
        }
    }

    /// Whether the row shows an ⓘ after its name: its animation is built,
    /// and its ⓘ sits there.
    public var hasInfoAfterItsName: Bool {
        guard case .animation = animation else { return false }
        return infoPlace == .afterItsName
    }

    /// Whether the row shows an ⓘ on its section's heading: its animation is
    /// built, and its ⓘ sits there.
    public var hasInfoOnItsSectionsHeading: Bool {
        guard case .animation = animation else { return false }
        return infoPlace == .onItsSectionsHeading
    }

    /// The line the row's popover shows under its animation, with
    /// `settings` as they are, the one that says what its setting does, or
    /// nil for a row that holds no setting.
    public func popoverLine(with settings: ReviewSettings) -> SettingsPopoverLine? {
        guard animation != .holdsNoSetting else { return nil }
        switch explanation {
        case .line: return line(with: settings).map(SettingsPopoverLine.line)
        case .itsOwnLine: return .itsOwnLine(self)
        case .itsSectionsFooter: return section.map(SettingsPopoverLine.sectionsFooter)
        case .holdsNoSetting: return nil
        }
    }

    /// The section that holds the row.
    public var section: SettingsSection? {
        SettingsSection.allCases.first { $0.rows.contains(self) }
    }
}

/// Which ⓘ of Settings has its popover open: one at a time, as Apple's
/// popovers are (ADR 0062, provisional).
public struct SettingsInfoPopover: Sendable, Equatable {
    /// The row whose popover is open, or nil.
    public private(set) var open: SettingsRow?
    /// The row whose popover a click outside it, or Escape, last closed, and
    /// when.
    private var dismissed: SettingsRow?
    private var dismissedAt: Date?

    /// How soon after a click outside the popover closes it a click on its
    /// own ⓘ counts as that click: our own.
    public static let sameClick = Duration.milliseconds(300)

    public init() {}

    /// A click on `row`'s ⓘ at `time`: opens its popover, in place of any
    /// other, or closes it while it's open. A click on the ⓘ of the open
    /// popover closes it first, as a click outside a transient popover does,
    /// before the ⓘ hears it, so that click, coming within `sameClick` of
    /// the close, only closes it.
    public mutating func click(_ row: SettingsRow, at time: Date) {
        defer {
            dismissed = nil
            dismissedAt = nil
        }
        if dismissed == row, let dismissedAt, time < dismissedAt.adding(Self.sameClick) {
            return
        }
        open = open == row ? nil : row
    }

    /// A click outside the popover, or Escape, at `time`: closes it.
    public mutating func dismiss(at time: Date) {
        dismissed = open
        dismissedAt = time
        open = nil
    }

    /// Settings closing, or its tab changing: closes the popover.
    public mutating func close() {
        open = nil
        dismissed = nil
        dismissedAt = nil
    }
}
