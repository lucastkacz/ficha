import FichaCore
import FichaData
import Foundation
import SwiftUI
import os

/// The settings' log, which says when a stored setting can't be read.
private let logger = Logger(subsystem: "com.lucastkacz.ficha", category: "settings")

/// Where the app keeps what Lucas changes in Settings, the deck he last
/// added a card to in the Cards window and the widths he dragged the card
/// chosen in Statistics to: its preferences, which are its own
/// for each app (`AppVariant`), so Ficha Dev's never touch the real Ficha's.
/// Versions before #536 kept the Cards window's table's order and columns
/// there too, and versions before #540 a shortcut of their own, which stay
/// as they were, read no more. Only what differs from a default is stored, so a
/// setting Lucas never changed follows its default. A stored value the app
/// can't read, as when it was edited by hand, goes into `unreadable`, for the
/// app to say so: a setting reads as its default meanwhile. The settings
/// that decide a card's progress sync, so the engine keeps them in the
/// database instead (#315): the preferences keep them as they were before,
/// for the engine to move them in. A scratch run of Ficha Dev keeps its
/// own, in a domain of its own (`StartingOver.preferencesDomain(of:in:)`),
/// so it starts at a new install's settings, and `make try` removes them as
/// it starts the run over, leaving Ficha Dev's alone (#646).
enum Preferences {
    /// Where the settings are stored: the app's own preferences, or a scratch
    /// run's, as `StartingOver.preferencesDomain(for:in:)` says. A scratch
    /// name that can't name one gets a domain of its own too, never the
    /// app's, though the app's data folder fails on it and the app doesn't
    /// open.
    private static let store: UserDefaults = {
        let appDomain = AppVariant.current.bundleIdentifier
        let domain: String?
        do {
            domain = StartingOver.preferencesDomain(for: try AppVariant.current.scratchName, in: appDomain)
        } catch {
            domain = "\(appDomain).scratch-unusable"
        }
        guard let domain else {
            return .standard
        }
        // Only the app's own domain and the global one make no suite, and
        // these are neither.
        guard let store = UserDefaults(suiteName: domain) else {
            logger.error("Couldn't open the preferences \(domain, privacy: .public): using the app's own")
            return .standard
        }
        return store
    }()

    /// The names of the stored settings that couldn't be read so far.
    private(set) static var unreadable: Set<String> = []

    /// The settings the engine decides with: this device's own, as Lucas
    /// left them, and `progress`, the settings that decide a card's
    /// progress, as the database holds them.
    static func reviewSettings(with progress: ProgressSettings) -> ReviewSettings {
        var settings = ReviewSettings.defaults
        settings.progress = progress
        settings.cardsPerAppearance =
            read(.cardsPerAppearance, as: Int.self) { $0 >= 1 ? $0 : nil } ?? settings.cardsPerAppearance
        settings.reviewsADay = StoredReviewsADay.reviewsADay(
            kept: read(.reviewsADay, as: Int.self, StoredReviewsADay.init(stored:)))
        settings.lookAhead = read(.lookAhead, as: Int.self, minutesFrom: 0) ?? settings.lookAhead
        settings.activeHours = read(.activeHours, as: [Int].self, ActiveHours.init(stored:)) ?? settings.activeHours
        settings.separation = read(.separation, as: Int.self, minutesFrom: 0) ?? settings.separation
        settings.waitAfterWaking = read(.waitAfterWaking, as: Int.self, minutesFrom: 0) ?? settings.waitAfterWaking
        settings.waitAfterSuppression =
            read(.waitAfterSuppression, as: Int.self, minutesFrom: 0) ?? settings.waitAfterSuppression
        settings.suppressionsThatApply =
            read(.suppressionsThatApply, as: [String].self, suppressions) ?? settings.suppressionsThatApply
        settings.autoClose = read(.autoClose, as: Int.self, minutesFrom: 1) ?? settings.autoClose
        settings.focusMode = read(.focusMode, as: String.self, FocusMode.init(rawValue:)) ?? settings.focusMode
        settings.idleBeforeTakingKeyboard =
            read(.idleBeforeTakingKeyboard, as: Int.self) { (0...longest).contains($0) ? .seconds($0) : nil }
            ?? settings.idleBeforeTakingKeyboard
        return settings
    }

    /// The settings that decide a card's progress as the preferences kept
    /// them before they synced, which no version writes since, for the engine
    /// to move them into the database: the ladder they kept went with it
    /// (#407), so the scheduler's settings are Ficha's.
    static func progressSettingsBeforeSync() -> ProgressSettings {
        var settings = ReviewSettings.defaults.progress
        settings.newCardsPerDay = read(.newCardsPerDay, as: Int.self) { $0 >= 0 ? $0 : nil } ?? settings.newCardsPerDay
        if let offer = read(.forgottenOftenAfter, as: Int.self, StoredOffer.init(stored:)) {
            settings.forgottenOftenAfter = offer.timesForgotten
        }
        return settings
    }

    /// Keeps `settings`, as Lucas changed them in Settings: this device's
    /// own, since the engine keeps the settings that decide a card's
    /// progress.
    static func save(_ settings: ReviewSettings) {
        let defaults = ReviewSettings.defaults
        write(settings.cardsPerAppearance, for: .cardsPerAppearance, unless: defaults.cardsPerAppearance)
        write(
            StoredReviewsADay(settings.reviewsADay).stored, for: .reviewsADay,
            unless: StoredReviewsADay(defaults.reviewsADay).stored)
        write(wholeMinutes(settings.lookAhead), for: .lookAhead, unless: wholeMinutes(defaults.lookAhead))
        write(settings.activeHours.stored, for: .activeHours, unless: defaults.activeHours.stored)
        write(wholeMinutes(settings.separation), for: .separation, unless: wholeMinutes(defaults.separation))
        write(
            wholeMinutes(settings.waitAfterWaking), for: .waitAfterWaking,
            unless: wholeMinutes(defaults.waitAfterWaking))
        write(
            wholeMinutes(settings.waitAfterSuppression), for: .waitAfterSuppression,
            unless: wholeMinutes(defaults.waitAfterSuppression))
        let inSettings = Suppression.allCases.filter(\.isInSettings)
        write(
            inSettings.filter(settings.suppressionsThatApply.contains).map(\.rawValue),
            for: .suppressionsThatApply, unless: inSettings.map(\.rawValue))
        write(wholeMinutes(settings.autoClose), for: .autoClose, unless: wholeMinutes(defaults.autoClose))
        write(settings.focusMode.rawValue, for: .focusMode, unless: defaults.focusMode.rawValue)
        write(
            settings.idleBeforeTakingKeyboard.components.seconds, for: .idleBeforeTakingKeyboard,
            unless: defaults.idleBeforeTakingKeyboard.components.seconds)
    }

    /// How often Ficha backs up on its own, and how many backups it keeps, as
    /// Lucas left them in Settings.
    static func backupSettings() -> BackupSettings {
        var settings = BackupSettings.defaults
        settings.frequency =
            read(.backupFrequency, as: String.self, BackupSettings.Frequency.init(rawValue:)) ?? settings.frequency
        return read(.backupsKept, as: Int.self) { BackupSettings(frequency: settings.frequency, kept: $0) } ?? settings
    }

    /// Keeps `settings`, as Lucas changed them in Settings' Backups.
    static func save(_ settings: BackupSettings) {
        let defaults = BackupSettings.defaults
        write(settings.frequency.rawValue, for: .backupFrequency, unless: defaults.frequency.rawValue)
        write(settings.keptCount, for: .backupsKept, unless: defaults.keptCount)
    }

    /// Whether the menu-bar icon shows how many cards are due: off by
    /// default, so Ficha doesn't pressure Lucas.
    static var showsDueCount: Bool {
        get { read(.showsDueCount, as: Bool.self) { $0 } ?? false }
        set { write(newValue, for: .showsDueCount, unless: false) }
    }

    /// The app's one size, its text, rows and cards in every window (ADR
    /// 0056), as this Mac kept it: 100% by default, stored as its percent.
    /// On the first run of a build with one size, it starts at the review
    /// panel's card size an older build kept, as FichaKit decides
    /// (`AppSize.opening(from:)`), and opening keeps what that says: the
    /// review panel's older key is read once, the Cards window's goes
    /// unread, and both go. Once the app's own key is kept, it alone says the
    /// size, even when it can't be read. A key reads as the card size did
    /// before #661, so a stored percent that isn't a step is unreadable, for
    /// the app to say so: the app's own stays as it was until a size is
    /// chosen, or ⌘0 pressed, and meanwhile the app shows at 100%.
    static func appSize() -> AppSize {
        // The review panel's older key is read only while FichaKit would
        // use it, so the launch's alert never names one it doesn't.
        let keepsApp = store.object(forKey: Key.size.rawValue) != nil
        let app = read(.size, as: Int.self, CardSize.init(percent:))?.percent
        let reviewPanel = keepsApp ? nil : read(.reviewPanelCardSize, as: Int.self, CardSize.init(percent:))?.percent
        let opened = AppSize.opening(from: KeptSizes(app: app, keepsApp: keepsApp, reviewPanel: reviewPanel))
        if !unreadable.contains(Key.size.rawValue) {
            if let app = opened.kept.app {
                store.set(app, forKey: Key.size.rawValue)
            } else {
                store.removeObject(forKey: Key.size.rawValue)
            }
        }
        store.removeObject(forKey: Key.reviewPanelCardSize.rawValue)
        store.removeObject(forKey: Key.cardsWindowCardSize.rawValue)
        return opened.appSize
    }

    /// Keeps the app's size, `size`, as Lucas changed it with the keys or in
    /// Settings.
    static func save(_ size: CardSize) {
        write(size.percent, for: .size, unless: CardSize.normal.percent)
    }

    /// The tab Settings opens on: the one Lucas left it on last, or, for one
    /// of the seven tabs before the five (#492), the one that took its rows;
    /// and at first General. One that can't be read is only logged, with no
    /// alert: Settings opens on General, and the next tab Lucas picks
    /// replaces it.
    static var settingsTab: SettingsTab {
        get { read(.settingsTab, as: String.self, SettingsTab.init(stored:)) ?? .general }
        set { write(newValue.rawValue, for: .settingsTab, unless: SettingsTab.general.rawValue) }
    }

    /// The height Lucas dragged Settings to, in points, which caps every
    /// tab on this Mac (`SettingsHeight`, #603): nil until he drags it, or
    /// when what's stored can't be read.
    static var settingsHeight: Int? {
        get { read(.settingsHeight, as: Int.self) { $0 > 0 ? $0 : nil } }
        set {
            if let newValue {
                write(newValue, for: .settingsHeight, unless: 0)
            } else {
                store.removeObject(forKey: Key.settingsHeight.rawValue)
            }
        }
    }

    /// The deck Lucas last added a card to in the Cards window's card form,
    /// by its whole name, which a new card's form starts in while the
    /// sidebar chose no deck, as Anki's Add window does (ADR 0024): this
    /// Mac's own, never synced, and at first Default. One that can't be read
    /// is only logged, as the tab Settings opens on: the form starts in
    /// Default, and the next card Lucas adds replaces it.
    static var lastDeckAddedTo: String {
        get { read(.lastDeckAddedTo, as: String.self) { $0 } ?? Deck.defaultName }
        set { write(newValue, for: .lastDeckAddedTo, unless: Deck.defaultName) }
    }

    /// The widths Lucas dragged the card chosen in Statistics to, beside
    /// Hardest cards and beside Show All's list, in points (#700): this
    /// Mac's own, never synced, and none until he drags. A width beside
    /// something this build doesn't know is skipped, and goes at the next
    /// drag; one that isn't a width, such as a negative one, the state
    /// leaves out (`StatisticsCardPlace.init(given:)`), keeping the other.
    /// What isn't a dictionary of numbers is only logged, as the deck he
    /// last added a card to: the card's place takes its first share, and
    /// the next drag replaces it.
    static var statisticsCardWidths: [StatisticsCardPlace.Neighbor: Double] {
        get {
            read(.statisticsCardWidths, as: [String: Double].self) {
                (stored: [String: Double]) -> [StatisticsCardPlace.Neighbor: Double]? in
                var widths: [StatisticsCardPlace.Neighbor: Double] = [:]
                for (name, width) in stored {
                    guard let neighbor = StatisticsCardPlace.Neighbor(rawValue: name) else { continue }
                    widths[neighbor] = width
                }
                return widths
            } ?? [:]
        }
        set {
            let stored = Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.rawValue, $0.value) })
            write(stored, for: .statisticsCardWidths, unless: [:])
        }
    }

    /// Whether start at login is set up: the user answered the real Ficha's
    /// Welcome page, which asks whether it opens at login (`AppOpening`), as
    /// soon as they answered, also while Shall we begin? still followed,
    /// answered the alert that asked before the page, or, before it asked, it
    /// turned start at login on at its first launch. From then on, it's as the
    /// user leaves it, and the page never shows again.
    static var startsAtLoginIsSetUp: Bool {
        get { read(.startsAtLoginIsSetUp, as: Bool.self) { $0 } ?? false }
        set { write(newValue, for: .startsAtLoginIsSetUp, unless: false) }
    }

    /// Each setting's name in the preferences. Spans of time are stored in
    /// whole minutes, but the idle time, in whole seconds. The new cards a
    /// day and the forgotten-often count are as versions before #315 left
    /// them, only to be moved into the database.
    private enum Key: String {
        case cardsPerAppearance = "CardsPerAppearance"
        /// The reviews a day, or 0 for no limit (`StoredReviewsADay`).
        case reviewsADay = "ReviewsADay"
        case newCardsPerDay = "NewCardsPerDay"
        case lookAhead = "LookAheadMinutes"
        /// The first hour and the hour after the last one, as two numbers,
        /// the second before the first when they cross midnight
        /// (`ActiveHours.stored`).
        case activeHours = "ActiveHours"
        case separation = "SeparationMinutes"
        case waitAfterWaking = "WaitAfterWakingMinutes"
        case waitAfterSuppression = "WaitAfterSuppressionMinutes"
        /// The raw values of the suppressions in Settings that apply.
        case suppressionsThatApply = "SuppressionsThatApply"
        case autoClose = "AutoCloseMinutes"
        case focusMode = "FocusMode"
        case idleBeforeTakingKeyboard = "IdleBeforeTakingKeyboardSeconds"
        /// How many lapses of one of a card's ways make it forgotten often,
        /// or 0 when the review panel never offers to flag it.
        case forgottenOftenAfter = "ForgottenOftenAfter"
        /// The raw value of how often Ficha backs up on its own.
        case backupFrequency = "BackupFrequency"
        case backupsKept = "BackupsKept"
        case showsDueCount = "ShowsDueCount"
        /// The app's one size (ADR 0056).
        case size = "SizePercent"
        /// The review panel's and the Cards window's card sizes, an older
        /// build's (#605): the review panel's is read once, for the app's size
        /// to move from, and both go.
        case reviewPanelCardSize = "CardSizePercent"
        case cardsWindowCardSize = "CardsWindowCardSizePercent"
        case startsAtLoginIsSetUp = "StartsAtLoginIsSetUp"
        /// The raw value of the tab Settings opens on.
        case settingsTab = "SettingsTab"
        /// The height Settings was dragged to, in whole points.
        case settingsHeight = "SettingsHeight"
        /// The whole name of the deck the last card was added to in the
        /// Cards window's card form.
        case lastDeckAddedTo = "LastDeckAddedTo"
        /// The widths the card chosen in Statistics was dragged to, in
        /// points, by the raw value of what it was beside.
        case statisticsCardWidths = "StatisticsCardWidths"
    }

    /// The setting stored for `key`, as `make` makes it out of the stored
    /// value, or nil when none is stored, or when the stored value can't be
    /// made into one: then it goes into `unreadable`, and the log says so.
    private static func read<Stored, Value>(_ key: Key, as stored: Stored.Type, _ make: (Stored) -> Value?) -> Value? {
        guard let object = store.object(forKey: key.rawValue) else {
            return nil
        }
        guard let stored = object as? Stored, let value = make(stored) else {
            logger.error(
                "Couldn't read the setting \(key.rawValue, privacy: .public): \(String(describing: object), privacy: .public)"
            )
            unreadable.insert(key.rawValue)
            return nil
        }
        return value
    }

    /// The span of time stored for `key` in whole minutes, from `least` up
    /// to a year.
    private static func read(_ key: Key, as stored: Int.Type, minutesFrom least: Int) -> Duration? {
        read(key, as: stored) { (least...longest).contains($0) ? .minutes($0) : nil }
    }

    /// Stores `value` for `key`, unless it's the default, `defaultValue`:
    /// then it removes what's stored, so the setting follows its default.
    private static func write<Value: Equatable>(_ value: Value, for key: Key, unless defaultValue: Value) {
        if value == defaultValue {
            store.removeObject(forKey: key.rawValue)
        } else {
            store.set(value, forKey: key.rawValue)
        }
    }
}

extension Duration {
    /// A span of whole minutes.
    nonisolated static func minutes(_ count: Int) -> Duration {
        .seconds(count * 60)
    }
}

/// The most minutes or seconds a stored span of time may hold: a year's
/// minutes, far beyond any setting's, and too few for the span to overflow.
private let longest = 366 * 24 * 60

/// A span of time in whole minutes, leaving out any seconds.
private func wholeMinutes(_ duration: Duration) -> Int64 {
    duration.components.seconds / 60
}

/// The suppressions stored by their raw values, or nil when one isn't known.
private func suppressions(_ stored: [String]) -> Set<Suppression>? {
    let known = stored.compactMap(Suppression.init(rawValue:))
    return known.count == stored.count ? Set(known) : nil
}

/// The offer to flag a card forgotten often, as the preferences stored it
/// before it synced: the number of lapses of one of a card's ways that
/// brings it, or 0 when it's off.
private struct StoredOffer {
    /// How many lapses of one of a card's ways bring the offer, or nil when
    /// it's off.
    let timesForgotten: Int?

    /// The offer `stored` says, or nil unless it's 0 or a number from 1 up.
    init?(stored: Int) {
        switch stored {
        case 0: timesForgotten = nil
        case 1...: timesForgotten = stored
        default: return nil
        }
    }
}
