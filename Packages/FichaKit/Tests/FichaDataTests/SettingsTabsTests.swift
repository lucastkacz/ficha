import FichaCore
import FichaData
import Testing

/// Tests on Settings' tabs, five (#492), then six, with Panel (#663): which
/// tab lists which section, and which section which rows, as the app draws
/// them, against the seven tabs Settings had before, each row as the app
/// titled it there, and how each row says what it does (ADR 0056).
struct SettingsTabsTests {
    /// Each row of the seven tabs Settings had before #492, by its tab and
    /// its title there, with the row of the five it became: New cards per
    /// day became How fast?'s pace. The Language row went before, with
    /// #488 (ADR 0036), and the Capture shortcut row after, with Capture
    /// (#540).
    static let rowsBefore: [(tab: String, title: String, row: SettingsRow)] = [
        ("General", "Start at login", .startAtLogin),
        ("General", "Show how many cards are due in the menu bar", .dueCountInMenuBar),
        ("General", "Card size", .size),
        ("Appearances", "Start at", .activeHoursStart),
        ("Appearances", "End at", .activeHoursEnd),
        ("Appearances", "At least this long apart", .separation),
        ("Appearances", "Cards per appearance", .cardsPerAppearance),
        ("Appearances", "New cards per day", .pace),
        ("Appearances", "Bring along cards due within", .lookAhead),
        ("Appearances", "After the Mac wakes, wait", .waitAfterWaking),
        ("Appearances", "Meetings", .meetings),
        ("Appearances", "Videos", .videos),
        ("Appearances", "Full-screen apps", .fullScreenApps),
        ("Appearances", "Then wait", .waitAfterSuppression),
        ("Review panel", "Take the keyboard", .takeTheKeyboard),
        ("Review panel", "Idle for", .idleBeforeTakingTheKeyboard),
        ("Review panel", "Close it when untouched for", .closeWhenUntouched),
        ("Review panel", "Offer to flag a card you forget often", .offerToFlag),
        ("Review panel", "After forgetting it 8 times", .forgottenOftenAfter),
        ("Scheduling", "Learning steps", .learningSteps),
        ("Scheduling", "Relearning steps", .relearningSteps),
        ("Scheduling", "Desired retention", .desiredRetention),
        ("Scheduling", "Longest interval", .longestInterval),
        ("Backups", "Folder", .backupsFolder),
        ("Backups", "Back up", .backupFrequency),
        ("Backups", "Backups to keep", .backupsKept),
        ("Backups", "Last backup", .lastBackup),
        ("Backups", "The copies, with Restore… and Delete…", .copies),
        ("Sync", "Sync with iCloud", .syncWithICloud),
        ("Sync", "Cards to sync", .cardsToSync),
        ("Sync", "Decks to sync", .decksToSync),
        ("About", "Version", .version),
        ("About", "Privacy Policy", .privacyPolicy),
    ]

    @Test(
        "every row of Settings' seven tabs before is in one of today's, once, and so is every row of today's",
        .bug(id: 492))
    func everyRowIsInOneTab() {
        let rows = SettingsTab.allCases.flatMap { $0.sections.flatMap(\.rows) }

        for before in Self.rowsBefore {
            #expect(rows.count { $0 == before.row } == 1, "\(before.tab)'s \(before.title)")
        }
        for row in SettingsRow.allCases {
            #expect(rows.count { $0 == row } == 1, "\(row)")
        }
        #expect(SettingsTab.allCases.flatMap(\.sections).count == SettingsSection.allCases.count)
    }

    @Test(
        "General's Size row, in a section of its own, sets the app's one size, where the Card size row set the review panel's",
        .bug(id: 661))
    func theSizeRowIsTheApps() {
        #expect(SettingsTab.general.sections == [.general, .size, .about])
        #expect(SettingsSection.size.rows == [.size])
    }

    @Test(
        "Settings has five tabs, General, Pace, Interruptions, Sync and Advanced: General ends with About, Pace shows How fast? and the queue of decks, and Advanced the learning and relearning steps, the desired retention, the longest interval and Diagnostics",
        .bug(id: 492))
    func eachTabShowsWhatTheIssueAsks() {
        let advanced = SettingsTab.advanced.sections.flatMap(\.rows)

        #expect(SettingsTab.general.sections.last == .about)
        #expect(SettingsTab.pace.sections.flatMap(\.rows) == [.pace, .queue])
        for row in [SettingsRow.learningSteps, .relearningSteps, .desiredRetention, .longestInterval, .diagnostics] {
            #expect(advanced.contains(row), "\(row)")
        }
    }

    @Test(
        "Interruptions' When Ficha shows up has the reviews a day right after the cards per appearance",
        .bug(id: 581))
    func theReviewsADayFollowTheCardsPerAppearance() throws {
        let rows = SettingsSection.whenFichaShowsUp.rows
        let cardsPerAppearance = try #require(rows.firstIndex(of: .cardsPerAppearance))
        let next = rows.dropFirst(cardsPerAppearance + 1).first

        #expect(SettingsTab.interruptions.sections.first == .whenFichaShowsUp)
        #expect(next == .reviewsADay)
    }

    // "Last backup failed" opens Advanced scrolled to its foot, which shows
    // Backups only while Backups, the copies and Diagnostics end the tab.
    @Test("Advanced ends with Backups, the copies and Diagnostics, which its foot shows", .bug(id: 492))
    func advancedEndsWithBackups() {
        #expect(Array(SettingsTab.advanced.sections.suffix(3)) == [.backups, .copies, .diagnostics])
    }

    @Test("Settings shows its Sync tab only in an app that syncs", .bug(id: 492), .bug(id: 663))
    func itShowsSyncOnlyWhileSyncing() {
        #expect(SettingsTab.shown(syncing: true) == [.general, .pace, .interruptions, .panel, .sync, .advanced])
        #expect(SettingsTab.shown(syncing: false) == [.general, .pace, .interruptions, .panel, .advanced])
    }

    // The raw values the app's preferences kept for the seven tabs before
    // #492, and for the five after it: Scheduling's was the Ladder tab's it
    // replaced (#404). The Review panel tab's rows went to Interruptions
    // with #492, and to Panel with #663.
    @Test("Settings opens on the tab that took the rows of the tab it was left on", .bug(id: 492), .bug(id: 663))
    func itOpensWhereTheRowsWent() {
        let stored: [String: SettingsTab] = [
            "general": .general, "appearances": .interruptions, "reviewPanel": .panel,
            "ladder": .advanced, "backups": .advanced, "sync": .sync, "about": .general, "pace": .pace,
            "interruptions": .interruptions, "panel": .panel, "advanced": .advanced,
        ]

        for (name, tab) in stored {
            #expect(SettingsTab(stored: name) == tab, "\(name)")
        }
        #expect(SettingsTab(stored: "language") == nil)
    }

    @Test(
        "Settings has six tabs, General, Pace, Interruptions, Panel, Sync and Advanced: Panel holds The review panel's three rows, and Interruptions keeps When Ficha shows up and Hold appearances back during",
        .bug(id: 663))
    func panelHoldsTheReviewPanel() {
        #expect(SettingsTab.allCases == [.general, .pace, .interruptions, .panel, .sync, .advanced])
        #expect(SettingsTab.interruptions.sections == [.whenFichaShowsUp, .holdAppearancesBack])
        #expect(SettingsTab.panel.sections == [.reviewPanel])
        #expect(
            SettingsSection.reviewPanel.rows == [.takeTheKeyboard, .idleBeforeTakingTheKeyboard, .closeWhenUntouched])
        #expect(SettingsTab.interruptions.sections.flatMap(\.rows).count == 12)
    }

    /// The rows that already said what they do before #663, and get no new
    /// line (ADR 0056): Meetings', Videos' and Diagnostics' own lines, and
    /// the rows whose section's footer says it. Decks to sync is a list of
    /// ticks under its footer, which says what a tick does.
    static let saidAlready: [SettingsRow: SettingsRowExplanation] = [
        .meetings: .itsOwnLine, .videos: .itsOwnLine, .diagnostics: .itsOwnLine,
        .size: .itsSectionsFooter, .pace: .itsSectionsFooter, .queue: .itsSectionsFooter,
        .learningSteps: .itsSectionsFooter, .relearningSteps: .itsSectionsFooter,
        .offerToFlag: .itsSectionsFooter, .forgottenOftenAfter: .itsSectionsFooter,
        .decksToSync: .itsSectionsFooter,
    ]

    /// The rows that hold no setting: what they say or do is all they are.
    static let noSetting: Set<SettingsRow> = [
        .version, .privacyPolicy, .photoCredits, .fichasDay, .backupsFolder, .lastBackup, .copies,
    ]

    // A new row gets a line, unless the list of those that already say what
    // they do, or of those that hold no setting, names it here.
    @Test(
        "every row of Settings that holds a setting has a line under its name, or already says what it does",
        .bug(id: 663))
    func everySettingSaysWhatItDoes() {
        let settings = ReviewSettings.defaults

        for row in SettingsRow.allCases {
            if let said = Self.saidAlready[row] {
                #expect(row.explanation == said, "\(row)")
                #expect(row.line(with: settings) == nil, "\(row)")
            } else if Self.noSetting.contains(row) {
                #expect(row.explanation == .holdsNoSetting, "\(row)")
                #expect(row.line(with: settings) == nil, "\(row)")
            } else {
                #expect(row.explanation == .line, "\(row)")
                #expect(row.line(with: settings) != nil, "\(row)")
            }
        }
    }

    @Test("Take the keyboard's line says what the option chosen does, for each of its three", .bug(id: 663))
    func takeTheKeyboardsLineFollowsItsOption() {
        for mode in [FocusMode.never, .onceIdle, .always] {
            var settings = ReviewSettings.defaults
            settings.focusMode = mode

            #expect(SettingsRow.takeTheKeyboard.line(with: settings) == .takeTheKeyboard(mode), "\(mode)")
        }
        #expect(SettingsRow.closeWhenUntouched.line(with: .defaults) == .of(.closeWhenUntouched))
    }
}
