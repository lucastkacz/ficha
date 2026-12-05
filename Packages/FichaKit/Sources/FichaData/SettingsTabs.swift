import FichaCore
import Foundation

// Settings' five tabs (ADR 0033, ADR 0034, ADR 0041, #492), each row where the
// desktop mock placed it, which Lucas approved on 2026-11-25: General, with
// About at its foot, Photo credits… among it (ADR 0050); Pace, How fast? and
// the queue new cards come from; Interruptions, when the review panel shows
// up, with the bar of Ficha's day under the active hours and the reviews a
// day under the cards per appearance (ADR 0046), what holds it back and how
// it behaves once it's up; Sync; and Advanced, Anki's settings, Next day
// starts at among them, there but out of sight, the offer to flag a card
// forgotten often, the backups and Diagnostics. Which tab lists which
// section, and which section which rows, is decided here, and the app draws
// each tab from it, in its order, so no row is lost on the way.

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
    /// nil for a name no tab had.
    public init?(stored: String) {
        switch stored {
        case "appearances", "reviewPanel": self = .interruptions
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
        case .interruptions: [.whenFichaShowsUp, .holdAppearancesBack, .reviewPanel]
        case .panel: []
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
    /// How the review panel behaves when it shows up on its own.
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
    /// A line under its name, `SettingsLine`, which the app words.
    case line
    /// Its own line under its name, from before #663.
    case itsOwnLine
    /// Its section's footer.
    case itsSectionsFooter
    /// It holds no setting.
    case holdsNoSetting
}

/// The line under a row's name that says what its setting does, which the
/// app words (ADR 0056, #663).
public enum SettingsLine: Sendable, Hashable {
    /// The row's one line.
    case of(SettingsRow)
    /// Take the keyboard's line, which says what the option chosen does.
    case takeTheKeyboard(FocusMode)
}

extension SettingsRow {
    /// How the row says what it does. A stub until #663 is built.
    public var explanation: SettingsRowExplanation { .holdsNoSetting }

    /// The line under the row's name. A stub until #663 is built.
    public func line(with settings: ReviewSettings) -> SettingsLine? { nil }
}
