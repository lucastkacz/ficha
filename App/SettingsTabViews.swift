import AppKit
import FichaCore
import FichaData
import ServiceManagement
import SwiftUI

/// A tab of Settings, as `SettingsTab` lays it out (#492): a grouped form
/// with the tab's sections, in their order, each with its rows, in theirs,
/// under its heading and over its footer, as the desktop mock draws them. It
/// scrolls to its foot as Settings is asked to show one of its sections,
/// once each time it's asked, and says what Lucas did there that couldn't
/// be done.
struct SettingsTabContent: View {
    let tab: SettingsTab
    @Bindable var model: AppModel
    /// How wide the tab is, as wide as Settings at the app's size, which
    /// Advanced's table of copies fits.
    let width: SettingsTabsWidth
    /// Closes the review panel, if it's open, before a restore.
    let closeReviewPanel: () -> Void
    /// Opens the Diagnostics window.
    let openDiagnostics: () -> Void
    /// Where Settings was asked to scroll to.
    let scroll: SettingsScroll
    /// How many of `scroll`'s requests the tab followed, so it follows each
    /// once, and not again each time Lucas picks the tab.
    @State private var followedRequests = 0
    /// Where the form is scrolled to.
    @State private var position = ScrollPosition()

    var body: some View {
        Form {
            ForEach(tab.sections, id: \.self) { section in
                SettingsSectionView(
                    section: section, model: model, width: width.points, openDiagnostics: openDiagnostics)
            }
        }
        .formStyle(.grouped)
        .scrollPosition($position)
        .onChange(of: scroll.requests, initial: true) {
            follow(scroll)
        }
        .settingsTabActions(tab, model: model, closeReviewPanel: closeReviewPanel)
        .frame(width: width.points)
        .sizedAsTheApp(model.size)
    }

    /// Scrolls to the form's foot when `scroll` asked last for one of the
    /// tab's sections, unless the tab followed that request already. In a
    /// tab taller than Settings' cap, which scrolls (#603), the foot shows
    /// the section only when it's one of its last, Backups, the copies or
    /// Diagnostics; Settings is asked only for Advanced's Backups and
    /// Diagnostics, which its foot shows. Our own: the foot in place of the
    /// section, since a grouped form on macOS 26 scrolls to no row's or
    /// section's `id`, with `ScrollViewReader` or `ScrollPosition`, as `make
    /// render`'s pictures showed, though it scrolls to an edge.
    private func follow(_ scroll: SettingsScroll) {
        guard scroll.requests > followedRequests else { return }
        followedRequests = scroll.requests
        guard let section = scroll.section, tab.sections.contains(section) else { return }
        // A turn later, once the form has its rows: as Settings opens, the
        // form is first asked only for its size, before it has any. The
        // toolbar, as it comes in, moves the form's offset, which undid a
        // scroll to a y in `make render`, but not one to an edge.
        Task {
            position.scrollTo(edge: .bottom)
        }
    }
}

extension View {
    /// What the form of `tab` says and asks over it, and reads as it shows:
    /// Pace and Advanced say when a change to a setting that decides a card's
    /// progress couldn't be kept; Pace, when Put it first failed; Sync,
    /// what its switch couldn't do; and Advanced asks before a restore or a
    /// deletion of copies, closing the review panel with `closeReviewPanel`
    /// before a restore.
    @ViewBuilder
    fileprivate func settingsTabActions(
        _ tab: SettingsTab, model: AppModel, closeReviewPanel: @escaping () -> Void
    ) -> some View {
        switch tab {
        case .general, .interruptions, .panel:
            self
        case .pace:
            failureAlert(progressSettingsFailure(of: model))
                .failureAlert(putItFirstFailure(of: model))
                .onAppear {
                    model.pace.read(model.settings)
                }
        case .sync:
            syncActions(model: model)
        case .advanced:
            failureAlert(progressSettingsFailure(of: model))
                .backupsActions(model: model, closeReviewPanel: closeReviewPanel)
        }
    }
}

/// Why the last change to a setting that decides a card's progress couldn't
/// be kept, as an alert says it, which closing it clears.
private func progressSettingsFailure(of model: AppModel) -> Binding<Failure?> {
    Binding {
        model.progressSettingsFailure.map { error in
            Failure(
                title: LocalizedStringResource(
                    "Couldn't save the change",
                    comment: """
                        An alert's title in Settings, when a change to the pace, the scheduling settings or the \
                        forgotten-often count couldn't be saved; the alert says why under it.
                        """),
                error: error)
        }
    } set: {
        if $0 == nil {
            model.progressSettingsFailure = nil
        }
    }
}

/// Why Put it first, in the Pace tab, failed, as an alert says it, which
/// closing it clears.
private func putItFirstFailure(of model: AppModel) -> Binding<Failure?> {
    Binding {
        model.pace.failure.map { failure in
            Failure(
                title: LocalizedStringResource(
                    "Couldn't put \(Deck.shownName(failure.deck)) first in the queue",
                    comment: """
                        An alert's title in Settings' Pace tab, with the name of the deck Put it first was for; the \
                        alert says why under it.
                        """),
                error: failure.error)
        }
    } set: {
        if $0 == nil {
            model.pace.dismissFailure()
        }
    }
}

/// A section of a tab of Settings: its rows, as `SettingsSection` lists them,
/// under its heading and over its footer, as the desktop mock draws them.
/// Decks to sync shows only while only the cards in the decks Lucas chooses
/// sync.
private struct SettingsSectionView: View {
    let section: SettingsSection
    @Bindable var model: AppModel
    let width: CGFloat
    let openDiagnostics: () -> Void

    var body: some View {
        switch section {
        case .size:
            Section {
                rows
            } footer: {
                Text(
                    "Text, rows and cards, in every window. ⌘+ and ⌘− change it from any of them, and ⌘0 brings it back.",
                    comment: """
                        Under the Size row of Settings, which sets the app's one size: what it grows, and the keys \
                        that change it from any of the app's windows. ⌘+, ⌘− and ⌘0 stay as they are.
                        """
                )
            }
        case .general, .about, .diagnostics:
            Section {
                rows
            }
        case .howFast:
            Section {
                rows
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    SettingHeading(
                        row: .pace, model: model,
                        name: Text(
                            "How fast?",
                            comment: "A heading of Settings' Pace tab, over the paces: how fast new cards come."))
                    Text(
                        "One pace for all your decks. You'll see this same choice when you add a deck.",
                        comment: """
                            Settings, under How fast?, in the Pace tab, over the paces: the pace is the same for every \
                            deck, and How fast? asks it again as a deck with cards comes in.
                            """
                    )
                    .scaledFont(.callout, weight: .regular)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            } footer: {
                HowFastFooter(pace: model.pace)
            }
        case .upNext:
            Section {
                rows
            } header: {
                SettingHeading(
                    row: .queue, model: model,
                    name: Text(
                        "Up next",
                        comment: "A heading of Settings' Pace tab, over the queue of decks new cards come from."))
            } footer: {
                Text(
                    """
                    New cards come from the first deck until you've met them all, then from the next. Cards you've \
                    met keep coming from every deck.
                    """,
                    comment: "Settings, under Up next, in the Pace tab: below the queue of decks.")
            }
        case .whenFichaShowsUp:
            Section {
                rows
            } header: {
                Text(
                    "When \(AppVariant.current.name) shows up",
                    comment: """
                        A heading of Settings' Interruptions tab, with the app's name: over the active hours and the \
                        bar of the app's day, how often the review panel shows up on its own and with how many cards.
                        """)
            }
        case .holdAppearancesBack:
            Section {
                rows
            } header: {
                Text("Hold appearances back during")
            }
        case .reviewPanel:
            Section {
                rows
            } header: {
                Text(
                    "The review panel",
                    comment: """
                        A heading of Settings' Panel tab: over how the review panel behaves when it shows up on its \
                        own.
                        """)
            } footer: {
                Text("When it shows up on its own. Opened with Review now, it takes the keyboard at once.")
            }
        case .sync:
            Section {
                rows
            } footer: {
                SyncSection.footer
            }
        case .decksToSync:
            if model.sync?.onlyChosenDecks == true {
                Section {
                    rows
                } header: {
                    SettingHeading(row: .decksToSync, model: model, name: SyncSection.decksHeader)
                } footer: {
                    SyncSection.decksFooter
                }
            }
        case .learningSteps:
            Section {
                rows
            } header: {
                SettingHeading(
                    row: .learningSteps, model: model,
                    name: Text(
                        "Learning steps", comment: "Settings, under Advanced: the header of the learning steps."))
            } footer: {
                Text(
                    "A new card waits each step in turn before it graduates. With none, its first review graduates it.",
                    comment: "Settings, under Advanced: below the learning steps.")
            }
        case .relearningSteps:
            Section {
                rows
            } header: {
                SettingHeading(
                    row: .relearningSteps, model: model,
                    name: Text(
                        "Relearning steps", comment: "Settings, under Advanced: the header of the relearning steps."))
            } footer: {
                Text(
                    """
                    A card you forget waits each step in turn before it graduates again. With none, it gets FSRS's \
                    interval at once.
                    """,
                    comment: "Settings, under Advanced: below the relearning steps; a card forgotten is a lapse.")
            }
        case .retention:
            Section {
                rows
            } footer: {
                Text(
                    """
                    A higher retention means shorter intervals and more reviews a day. A change applies from each \
                    card's next review.
                    """,
                    comment: """
                        Settings, under Advanced: below the desired retention and the longest interval, as Anki's \
                        manual says it; a change never moves a card's due time.
                        """)
            }
        case .nextDay:
            Section {
                rows
            } footer: {
                Text(
                    """
                    \(AppVariant.current.name)'s day runs from this hour to the same hour the next day, and your new \
                    cards a day count by it.
                    """,
                    comment: """
                        Settings, under Advanced: below Next day starts at, Anki's setting, with the app's name. The \
                        new cards a day are the pace's.
                        """)
            }
        case .forgottenOften:
            Section {
                rows
            } footer: {
                Text(
                    """
                    Each “Forgot” to a card out of its learning and relearning steps counts, since the card's front \
                    or back last changed. If you don't flag it, the panel offers again after half as many more.
                    """,
                    comment: """
                        Settings, under Advanced: below the offer to flag a card forgotten often, which counts \
                        Anki's lapses. “Forgot” is the review panel's button that records Anki's Again, also on key \
                        1.
                        """)
            }
        case .backups:
            Section {
                rows
            } header: {
                BackupsSection.header
            } footer: {
                BackupsSection.footer
            }
        case .copies:
            Section {
                rows
            } footer: {
                CopiesFooter(model: model)
            }
        }
    }

    /// The section's rows, in their order.
    private var rows: some View {
        ForEach(section.rows, id: \.self) { row in
            SettingsRowView(row: row, model: model, width: width, openDiagnostics: openDiagnostics)
        }
    }
}

/// A row of Settings, as `SettingsRow` names it: a setting Lucas changes, or
/// what a row says or does. A row with nothing to show, as the number of
/// times a card is forgotten before the offer to flag it, while the offer is
/// off, shows nothing. A row with a line that says what its setting does,
/// as FichaData picks it, shows it under its name, and VoiceOver reads it as
/// the row's help (ADR 0056, #663).
private struct SettingsRowView: View {
    let row: SettingsRow
    @Bindable var model: AppModel
    let width: CGFloat
    let openDiagnostics: () -> Void

    var body: some View {
        let line = row.line(with: model.settings)?.text
        content(line: line)
            // Start at login gives its line as help itself, only where it
            // draws it: Ficha Dev's says it never starts at login instead.
            .settingsLineHelp(row == .startAtLogin ? nil : line)
    }

    /// The row, with `line` under its name.
    @ViewBuilder
    private func content(line: Text?) -> some View {
        switch row {
        case .startAtLogin:
            StartAtLoginRow(model: model, line: line)
        case .dueCountInMenuBar:
            Toggle(isOn: $model.showsDueCount) {
                SettingName(
                    row: .dueCountInMenuBar, model: model,
                    name: Text(
                        "Show how many cards are due in the menu bar",
                        comment: """
                            Settings, in General: whether the menu bar shows how many cards are due beside the icon.
                            """))
                line
            }
        case .size:
            size
        case .version:
            VersionRow()
        case .privacyPolicy:
            PrivacyPolicyRow()
        case .photoCredits:
            PhotoCreditsRow(model: model)
        case .pace:
            PaceRows(model: model)
        case .queue:
            QueueRows(model: model)
        case .activeHoursStart: InterruptionRow(setting: .activeHoursStart, model: model, line: line)
        case .activeHoursEnd: InterruptionRow(setting: .activeHoursEnd, model: model, line: line)
        case .fichasDay: FichasDayBarRow(settings: $model.settings)
        case .separation: InterruptionRow(setting: .separation, model: model, line: line)
        case .cardsPerAppearance: InterruptionRow(setting: .cardsPerAppearance, model: model, line: line)
        case .reviewsADay: InterruptionRow(setting: .reviewsADay, model: model, line: line)
        case .lookAhead: InterruptionRow(setting: .lookAhead, model: model, line: line)
        case .waitAfterWaking: InterruptionRow(setting: .waitAfterWaking, model: model, line: line)
        case .meetings: InterruptionRow(setting: .meetings, model: model, line: line)
        case .videos: InterruptionRow(setting: .videos, model: model, line: line)
        case .fullScreenApps: InterruptionRow(setting: .fullScreenApps, model: model, line: line)
        case .waitAfterSuppression: InterruptionRow(setting: .waitAfterSuppression, model: model, line: line)
        case .takeTheKeyboard: ReviewPanelRow(setting: .takeTheKeyboard, model: model, line: line)
        case .idleBeforeTakingTheKeyboard:
            ReviewPanelRow(setting: .idleBeforeTakingTheKeyboard, model: model, line: line)
        case .closeWhenUntouched: ReviewPanelRow(setting: .closeWhenUntouched, model: model, line: line)
        case .syncWithICloud:
            SyncSwitchRow(model: model, line: line)
        case .cardsToSync:
            CardsToSyncRow(model: model, line: line)
        case .decksToSync:
            DecksToSyncRows(model: model)
        case .learningSteps:
            StepsSettings(list: .learning, scheduler: $model.settings.scheduler)
        case .relearningSteps:
            StepsSettings(list: .relearning, scheduler: $model.settings.scheduler)
        case .desiredRetention:
            DesiredRetentionRow(model: model, scheduler: $model.settings.scheduler, line: line)
        case .longestInterval:
            LongestIntervalRow(model: model, scheduler: $model.settings.scheduler, line: line)
        case .nextDayStartsAt:
            NextDayStartsAtRow(model: model, dayStartsAtHour: $model.settings.dayStartsAtHour, line: line)
        case .offerToFlag: ForgottenOftenRow(setting: .offerToFlag, model: model)
        case .forgottenOftenAfter: ForgottenOftenRow(setting: .forgottenOftenAfter, model: model)
        case .backupsFolder:
            BackupsFolderRow(model: model)
        case .backupFrequency:
            BackupFrequencyRow(model: model, line: line)
        case .backupsKept:
            BackupsKeptRow(model: model, line: line)
        case .lastBackup:
            LastBackupRow(model: model)
        case .copies:
            CopiesTable(model: model, width: width)
        case .diagnostics:
            diagnostics
        }
    }

    /// The app's one size (ADR 0056), as the Mac's locale writes a percent,
    /// which follows the keys while Settings is open. Ficha has no View menu,
    /// so this is what says the size can change, and the footer which keys
    /// change it.
    private var size: some View {
        Picker(selection: Binding(get: { model.appSize.size }, set: { model.appSize.choose($0) })) {
            ForEach(CardSize.steps, id: \.percent) { size in
                Text(size.percent.formatted(.percent)).tag(size)
            }
        } label: {
            SettingName(
                row: .size, model: model,
                name: Text(
                    "Size",
                    comment: """
                        A row of Settings, in General, that picks the app's one size, from 80% to 200%: its text, \
                        rows and cards in every window.
                        """))
        }
    }

    /// The button that opens the Diagnostics window, which the menu opens
    /// too, until #541 takes it out of the menu (ADR 0041).
    private var diagnostics: some View {
        LabeledContent {
            Button(action: openDiagnostics) {
                Text("Open Diagnostics", comment: "Settings, under Advanced: opens the Diagnostics window.")
            }
        } label: {
            Text("Diagnostics")
            Text(
                "What each detector sees right now, and the latest appearances.",
                comment: "Settings, under Advanced: below Diagnostics, what its window shows.")
        }
    }
}

/// Whether the app starts at login, which only the real Ficha does, with
/// what the system says when it waits for Lucas's OK in System Settings.
private struct StartAtLoginRow: View {
    let model: AppModel
    /// What it does, under its name.
    let line: Text?
    /// Whether the system starts the app at login, as it said last.
    @State private var startAtLogin = StartAtLogin.status

    var body: some View {
        Group {
            if StartAtLogin.isAvailable {
                Toggle(isOn: Binding(get: { startAtLogin.startsAtLogin }, set: { turnStartAtLogin(on: $0) })) {
                    SettingName(row: .startAtLogin, model: model, name: Text("Start at login"))
                    line
                    if startAtLogin == .requiresApproval {
                        Text("Allow it in System Settings, in Login Items.")
                    }
                }
                .settingsLineHelp(line)
                if startAtLogin == .requiresApproval {
                    Button("Open Login Items", action: StartAtLogin.openLoginItems)
                }
            } else {
                Toggle(isOn: .constant(false)) {
                    Text("Start at login")
                    Text("\(AppVariant.current.name) never does, so it doesn't get in the real Ficha's way.")
                }
                .disabled(true)
            }
        }
        // Lucas may change it in System Settings meanwhile, even before he
        // first picks this tab.
        .onAppear { startAtLogin = StartAtLogin.status }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            startAtLogin = StartAtLogin.status
        }
    }

    /// Turns starting at login on or off, which says why when macOS refuses,
    /// and shows what the system says then.
    private func turnStartAtLogin(on: Bool) {
        StartAtLogin.turn(on: on)
        startAtLogin = StartAtLogin.status
    }
}

/// Which version of the app this is, at General's foot, as macOS's About
/// panel says it: beside the app's icon, its name, its version, "Version",
/// the release version, then the build in parentheses, and its copyright
/// line, from its Info.plist. Lucas can select the text, to copy it. The
/// icon grows with the app's size, as the text beside it.
private struct VersionRow: View {
    @Environment(\.appSize) private var appSize

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: CGFloat(appSize.scaled(40)), height: CGFloat(appSize.scaled(40)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: AppVariant.current.name)
                    .scaledFont(.headline)
                Text(versionLine)
                if let copyright = infoPlistValue("NSHumanReadableCopyright") {
                    Text(verbatim: copyright)
                        .scaledFont(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }

    /// The release version, then the build in parentheses.
    private var versionLine: String {
        guard let version = infoPlistValue("CFBundleShortVersionString"), let build = infoPlistValue("CFBundleVersion")
        else {
            return String(
                localized: "Unknown version", comment: "Settings, at the foot of General, when the build doesn't say.")
        }
        return String(
            localized: "Version \(version) (\(build))",
            comment: "Settings, at the foot of General: the release version, then the build number in parentheses.")
    }

    /// The app's Info.plist value for `key`, which the build sets.
    private func infoPlistValue(_ key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }
}

/// A link that opens Ficha's privacy policy in the browser, at General's
/// foot.
private struct PrivacyPolicyRow: View {
    /// Where Ficha's privacy policy is published: `site/privacy.md`, which
    /// GitHub Pages publishes through `.github/workflows/pages.yml`.
    private static let address = "https://lucastkacz.github.io/ficha/privacy/"

    var body: some View {
        if let url = URL(string: Self.address) {
            Link("Privacy Policy", destination: url)
        } else {
            // A written-out address always makes a URL. Were it not to, the
            // address shows instead, for the user to copy.
            Text(verbatim: Self.address)
                .textSelection(.enabled)
        }
    }
}

/// How fast?'s paces, in the Pace tab, each a row a click picks, as the mock
/// draws them: its name, and under it its new cards a day and when every
/// deck in the queue is all met at it, with its radio at the trailing side.
/// Picking one sets Lucas's new cards a day for every deck together, which
/// syncs as the other settings that decide a card's progress do.
private struct PaceRows: View {
    @Bindable var model: AppModel

    var body: some View {
        ForEach(model.pace.paces, id: \.pace) { option in
            let isChosen = option.pace == model.pace.pace
            Button {
                model.settings.newCardsPerDay = option.pace.newCardsPerDay
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: option.pace.name)
                        Text(verbatim: line(option))
                            .scaledFont(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    PaceRadio(isChosen: isChosen)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isChosen ? [.isSelected] : [])
        }
    }

    /// What a pace's row says under its name: "2 new a day · queue met by
    /// mid-December", or its new cards a day alone while no deck waits for
    /// new cards.
    private func line(_ option: PaceTabState.PaceOption) -> String {
        let newCardsADay = option.pace.newCardsADay
        guard let wording = option.wording else { return newCardsADay }
        return wording.startsToday
            ? String(
                localized: "\(newCardsADay) · queue met \(wording.text)",
                comment: """
                    Settings, under How fast?, in the Pace tab: below a pace's name, its new cards a day, then when \
                    every deck in the queue is all met at it, starting with today, as in “queue met today or \
                    tomorrow”.
                    """)
            : String(
                localized: "\(newCardsADay) · queue met by \(wording.text)",
                comment: """
                    Settings, under How fast?, in the Pace tab: below a pace's name, its new cards a day, then when \
                    every deck in the queue is all met at it, as a day or a month.
                    """)
    }
}

/// What How fast? says under its paces: when every deck in the queue is all
/// met at Lucas's pace, or that no deck waits for new cards; nothing while
/// the queue can't be read, as Up next says why, or with no new cards a day.
private struct HowFastFooter: View {
    let pace: PaceTabState

    var body: some View {
        if pace.unreadable == nil {
            if pace.queue.isEmpty {
                Text(
                    "No deck waits for new cards.",
                    comment: "Settings, under How fast?, in the Pace tab: no deck in the queue has new cards.")
            } else if let wording = pace.queueMet {
                wording.startsToday
                    ? Text(
                        "At this pace, you'll have met every deck in your queue \(wording.text).",
                        comment: """
                            Settings, under How fast?, in the Pace tab: when the last deck in the queue is all met, \
                            starting with today, as in “today or tomorrow”.
                            """)
                    : Text(
                        "At this pace, you'll have met every deck in your queue by \(wording.text).",
                        comment: """
                            Settings, under How fast?, in the Pace tab: when the last deck in the queue is all met, \
                            as a day or a month.
                            """)
            }
        }
    }
}

/// Up next's rows, in the Pace tab: each deck in the queue new cards come
/// from, in its order, with its emoji and name, and under them whether its
/// new cards come now or next, how many it has to meet and when they're all
/// met, with Put it first while it would pass a deck, as the mock draws it;
/// or that no deck waits, or why the queue couldn't be read.
private struct QueueRows: View {
    @Bindable var model: AppModel
    @Environment(\.appSize) private var appSize

    var body: some View {
        if let error = model.pace.unreadable {
            Text(error.localizedDescription)
                .foregroundStyle(.secondary)
        } else if model.pace.queue.isEmpty {
            Text(
                "No deck waits. Add one from the Cards window.",
                comment: "Settings, under Up next, in the Pace tab, while no deck has new cards."
            )
            .foregroundStyle(.secondary)
        } else {
            ForEach(model.pace.queue) { deck in
                HStack(spacing: 10) {
                    Group {
                        if let emoji = deck.deck.shownEmoji {
                            Text(verbatim: emoji)
                        } else {
                            Image(systemName: CardGroup.deck(Deck.defaultName).symbol)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: CGFloat(appSize.scaled(22)))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: Deck.shownName(deck.deck.name))
                        Text(verbatim: line(deck))
                            .scaledFont(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if deck.offersPutItFirst {
                        Button {
                            model.pace.putFirst(deck.deck.name, with: model.settings)
                        } label: {
                            Text(
                                "Put it first",
                                comment: """
                                    A button of Settings' Pace tab, beside a deck in the queue: its new cards come \
                                    first.
                                    """)
                        }
                    }
                }
            }
        }
    }

    /// What a deck's row says under its name: "Now · 12 cards to meet · on
    /// track for mid-December", "Next · …", without when they're all met
    /// while Lucas meets no new card a day.
    private func line(_ deck: PaceTabState.QueueRow) -> String {
        let count = deck.newCards
        return switch (deck.isNow, deck.wording) {
        case (true, let wording?):
            String(
                localized: "Now · \(count) cards to meet · on track for \(wording.text)",
                comment: """
                    Settings, under Up next, in the Pace tab: below the name of the deck new cards come from now, how \
                    many of its new cards are still to meet, and when they'll all be.
                    """)
        case (true, nil):
            String(
                localized: "Now · \(count) cards to meet",
                comment: """
                    Settings, under Up next, in the Pace tab: below the name of the deck new cards come from now, how \
                    many of its new cards are still to meet.
                    """)
        case (false, let wording?):
            String(
                localized: "Next · \(count) cards to meet · on track for \(wording.text)",
                comment: """
                    Settings, under Up next, in the Pace tab: below the name of a deck that waits its turn, how many \
                    of its new cards are still to meet, and when they'll all be.
                    """)
        case (false, nil):
            String(
                localized: "Next · \(count) cards to meet",
                comment: """
                    Settings, under Up next, in the Pace tab: below the name of a deck that waits its turn, how many \
                    of its new cards are still to meet.
                    """)
        }
    }
}

/// A row of Interruptions' When Ficha shows up and Hold appearances back
/// during: when the review panel shows up on its own, and what holds it
/// back.
private struct InterruptionRow: View {
    /// The rows it draws, each named by its `SettingsRow`, so a row sent
    /// here that it doesn't draw fails to compile, not to show.
    enum Setting {
        case activeHoursStart, activeHoursEnd, separation, cardsPerAppearance, reviewsADay, lookAhead,
            waitAfterWaking, meetings, videos, fullScreenApps, waitAfterSuppression
    }

    let setting: Setting
    @Bindable var model: AppModel
    /// What its setting does, under its name, as `SettingsLine` picks it:
    /// none for Meetings and Videos, which say theirs.
    let line: Text?

    var body: some View {
        switch setting {
        case .activeHoursStart:
            Picker(selection: activeHoursStart) {
                ForEach(menus.starts, id: \.self) { hour in
                    Text(hourOfDay(hour)).tag(hour)
                }
            } label: {
                SettingName(
                    row: .activeHoursStart, model: model,
                    name: Text("Start at", comment: "Settings, under Interruptions: the hour active hours start at."))
                line
            }
        case .activeHoursEnd:
            Picker(selection: activeHoursEnd) {
                ForEach(menus.ends, id: \.hour) { end in
                    if end.nextDay {
                        Text(
                            "\(hourOfDay(end.hour)) next day",
                            comment: """
                                Settings, under Interruptions: an hour active hours may end at, the next day, since \
                                it comes before the hour they start at, as in “3:00 next day”.
                                """
                        )
                        .tag(end.hour)
                    } else {
                        Text(hourOfDay(end.hour)).tag(end.hour)
                    }
                }
            } label: {
                SettingName(
                    row: .activeHoursEnd, model: model,
                    name: Text("End at", comment: "Settings, under Interruptions: the hour active hours end at."))
                line
            }
        case .separation:
            Picker(selection: $model.settings.separation) {
                spans(separations, including: model.settings.separation)
            } label: {
                SettingName(
                    row: .separation, model: model,
                    name: Text(
                        "At least this long apart",
                        comment: "Settings, under Interruptions: the least time between two appearances."))
                line
            }
        case .cardsPerAppearance:
            Picker(selection: $model.settings.cardsPerAppearance) {
                counts(1...10, including: model.settings.cardsPerAppearance)
            } label: {
                SettingName(
                    row: .cardsPerAppearance, model: model,
                    name: Text(
                        "Cards per appearance",
                        comment:
                            "Settings, under Interruptions: how many cards the review panel brings each time."))
                line
            }
        case .reviewsADay:
            Picker(selection: $model.settings.reviewsADay) {
                ForEach(ReviewsADayMenu(model.settings.reviewsADay).choices, id: \.self) { choice in
                    if let count = choice {
                        Text(count, format: .number).tag(choice)
                    } else {
                        Text(noLimit).tag(choice)
                    }
                }
            } label: {
                SettingName(
                    row: .reviewsADay, model: model,
                    name: Text(
                        "Reviews a day, at most",
                        comment: """
                            Settings, under Interruptions: the reviews a day, how many reviews of graduated cards a \
                            day brings at most; the due cards past them come in the next days.
                            """))
                line
            }
        case .lookAhead:
            Picker(selection: $model.settings.lookAhead) {
                spans(lookAheads, including: model.settings.lookAhead)
            } label: {
                SettingName(
                    row: .lookAhead, model: model,
                    name: Text(
                        "Bring along cards due within",
                        comment:
                            "Settings, under Interruptions: the look-ahead, how soon a card due later may come along."))
                line
            }
        case .waitAfterWaking:
            Picker(selection: $model.settings.waitAfterWaking) {
                spans(waitsAfterWaking, including: model.settings.waitAfterWaking)
            } label: {
                SettingName(
                    row: .waitAfterWaking, model: model,
                    name: Text(
                        "After the Mac wakes, wait",
                        comment: "Settings, under Interruptions: how long an appearance waits once the Mac wakes."))
                line
            }
        case .meetings:
            Toggle(isOn: applies(.meeting)) {
                SettingName(row: .meetings, model: model, name: Text("Meetings"))
                SettingsRow.meetings.ownLineText
            }
        case .videos:
            Toggle(isOn: applies(.video)) {
                SettingName(row: .videos, model: model, name: Text("Videos"))
                SettingsRow.videos.ownLineText
            }
        case .fullScreenApps:
            Toggle(isOn: applies(.fullScreen)) {
                SettingName(
                    row: .fullScreenApps, model: model,
                    name: Text(
                        "Full-screen apps",
                        comment:
                            "Settings, under Hold appearances back during: whether a full-screen app holds them back."))
                line
            }
        case .waitAfterSuppression:
            Picker(selection: $model.settings.waitAfterSuppression) {
                spans(waitsAfterSuppression, including: model.settings.waitAfterSuppression)
            } label: {
                SettingName(
                    row: .waitAfterSuppression, model: model,
                    name: Text(
                        "Then wait",
                        comment:
                            "Settings, under Hold appearances back during: how long an appearance waits once a meeting, a video, a full-screen app or a Focus ends."
                    ))
                line
            }
        }
    }

    /// What Start at and End at offer: every hour but the other's, so active
    /// hours may cross midnight (ADR 0045).
    private var menus: ActiveHoursMenus {
        ActiveHoursMenus(model.settings.activeHours)
    }

    /// The hour active hours start at, any but the one they end at.
    private var activeHoursStart: Binding<Int> {
        Binding(
            get: { model.settings.activeHours.start },
            set: { start in
                if let hours = ActiveHours(from: start, to: model.settings.activeHours.end) {
                    model.settings.activeHours = hours
                }
            })
    }

    /// The hour active hours end at, any but the one they start at: those
    /// before it are the next day's.
    private var activeHoursEnd: Binding<Int> {
        Binding(
            get: { model.settings.activeHours.end },
            set: { end in
                if let hours = ActiveHours(from: model.settings.activeHours.start, to: end) {
                    model.settings.activeHours = hours
                }
            })
    }

    /// Whether `suppression` holds appearances back.
    private func applies(_ suppression: Suppression) -> Binding<Bool> {
        Binding(
            get: { model.settings.suppressionsThatApply.contains(suppression) },
            set: { applies in
                if applies {
                    model.settings.suppressionsThatApply.insert(suppression)
                } else {
                    model.settings.suppressionsThatApply.remove(suppression)
                }
            })
    }
}

/// The bar of Ficha's day under Interruptions' menus, as `FichasDayBar`
/// lays it out (ADR 0045): the day from the hour it starts at to the same
/// hour the next day, with the active hours inside it, and, while they pass
/// the day's start, a warning with the button that starts the day where they
/// end.
private struct FichasDayBarRow: View {
    @Binding var settings: ReviewSettings

    var body: some View {
        let bar = FichasDayBar(settings)
        VStack(alignment: .leading, spacing: 6) {
            Text(
                "\(AppVariant.current.name)'s day",
                comment: """
                    Settings, under Interruptions, with the app's name: over the bar of the app's day, from the hour \
                    it starts at to the same hour the next day, with the active hours inside it.
                    """)
            DayBar(bar: bar)
            hours(of: bar)
            if let hour = bar.offeredDayStart {
                warning(startingTheDayAt: hour, bar: bar)
            }
        }
    }

    /// The hours that mark the bar, under it, spread from end to end.
    private func hours(of bar: FichasDayBar) -> some View {
        HStack {
            ForEach(Array(bar.marks.enumerated()), id: \.offset) { place, hour in
                if place > 0 {
                    Spacer()
                }
                Text(hourOfDay(hour))
            }
        }
        .scaledFont(.caption)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    /// That the active hours pass the start of Ficha's day, with the button
    /// that starts it at `hour`, where they end.
    private func warning(startingTheDayAt hour: Int, bar: FichasDayBar) -> some View {
        HStack {
            Label {
                Text(
                    "Your hours pass the start of \(AppVariant.current.name)'s day.",
                    comment: """
                        Settings, under Interruptions, with the app's name: under the bar of the app's day, when \
                        the active hours hold the hour it starts at, so the bar shows them split at its ends.
                        """)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
            }
            Spacer()
            Button {
                settings = bar.startingTheDay(settings)
            } label: {
                Text(
                    "Start the day at \(hourOfDay(hour))",
                    comment: """
                        Settings, under Interruptions: the button under the bar of the app's day that starts the day \
                        at the hour the active hours end at, as Advanced's Next day starts at does.
                        """)
            }
            // The button's title fits whole, and the warning wraps instead.
            .fixedSize()
        }
    }
}

/// The bar itself: the day as a track, from its start on the leading side,
/// as the layout reads, with the active hours filled in.
private struct DayBar: View {
    let bar: FichasDayBar

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(Array(bar.stretches.enumerated()), id: \.offset) { _, stretch in
                    Group {
                        if stretch.filled {
                            Rectangle().fill(.tint)
                        } else {
                            Rectangle().fill(.quaternary)
                        }
                    }
                    .frame(width: geometry.size.width * CGFloat(stretch.hours) / 24)
                }
            }
        }
        .scaledFrame(height: 14)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .accessibilityElement()
        .accessibilityLabel(
            Text(
                "\(AppVariant.current.name)'s day, from \(hourOfDay(bar.dayStartsAtHour)) to the same hour the next day",
                comment: """
                    The bar of the app's day in Settings, for VoiceOver, with the app's name and the hour the day \
                    starts at; the menus above it say the active hours.
                    """))
    }
}

/// Advanced's Next day starts at, Anki's setting (ADR 0045): the hour
/// Ficha's day starts at, which syncs, as the settings that decide a card's
/// progress do.
private struct NextDayStartsAtRow: View {
    let model: AppModel
    @Binding var dayStartsAtHour: Int
    /// What it does, under its name.
    let line: Text?

    var body: some View {
        Picker(selection: $dayStartsAtHour) {
            ForEach(0...23, id: \.self) { hour in
                Text(hourOfDay(hour)).tag(hour)
            }
        } label: {
            SettingName(
                row: .nextDayStartsAt, model: model,
                name: Text(
                    "Next day starts at",
                    comment: """
                        Settings, under Advanced: Anki's setting, the hour the app's day starts at, by the Mac's clock.
                        """))
            line
        }
    }
}

/// A row of Panel's The review panel: how the panel behaves when it shows up
/// on its own.
private struct ReviewPanelRow: View {
    /// The rows it draws, each named by its `SettingsRow`, as
    /// `InterruptionRow`'s are.
    enum Setting {
        case takeTheKeyboard, idleBeforeTakingTheKeyboard, closeWhenUntouched
    }

    let setting: Setting
    @Bindable var model: AppModel
    /// What its setting does, under its name: Take the keyboard's, what its
    /// option chosen does.
    let line: Text?

    var body: some View {
        switch setting {
        case .takeTheKeyboard:
            Picker(selection: $model.settings.focusMode) {
                Text("Never", comment: "Settings: the review panel never takes the keyboard on its own.")
                    .tag(FocusMode.never)
                Text(
                    "Once you're idle", comment: "Settings: the review panel takes the keyboard once Lucas is idle."
                )
                .tag(FocusMode.onceIdle)
                Text("Always", comment: "Settings: the review panel takes the keyboard as it shows up.")
                    .tag(FocusMode.always)
            } label: {
                SettingName(
                    row: .takeTheKeyboard, model: model,
                    name: Text(
                        "Take the keyboard",
                        comment: """
                            Settings, in the Panel tab: when the review panel takes the keyboard as it shows up on \
                            its own.
                            """))
                line
            }
        case .idleBeforeTakingTheKeyboard:
            Picker(selection: $model.settings.idleBeforeTakingKeyboard) {
                spans(idleTimes, including: model.settings.idleBeforeTakingKeyboard, in: [.seconds])
            } label: {
                SettingName(
                    row: .idleBeforeTakingTheKeyboard, model: model,
                    name: Text(
                        "Idle for",
                        comment: """
                            Settings, in the Panel tab: how long Lucas must be idle before the review panel takes \
                            the keyboard, in the "Once you're idle" focus mode.
                            """))
                line
            }
            .disabled(model.settings.focusMode != .onceIdle)
        case .closeWhenUntouched:
            Picker(selection: $model.settings.autoClose) {
                spans(autoCloses, including: model.settings.autoClose)
            } label: {
                SettingName(
                    row: .closeWhenUntouched, model: model,
                    name: Text(
                        "Close it when untouched for",
                        comment: """
                            Settings, in the Panel tab: how long the review panel stays open untouched before it \
                            closes on its own.
                            """))
                line
            }
        }
    }
}

/// A row of Advanced's offer to flag a card forgotten often: whether the
/// panel offers to flag it, and, while it does, after how many lapses, each
/// a “Forgot”, Anki's Again, while the card is out of its learning and
/// relearning steps.
private struct ForgottenOftenRow: View {
    /// The rows it draws, each named by its `SettingsRow`, as
    /// `InterruptionRow`'s are.
    enum Setting {
        case offerToFlag, forgottenOftenAfter
    }

    let setting: Setting
    @Bindable var model: AppModel

    var body: some View {
        switch setting {
        case .offerToFlag:
            Toggle(isOn: offersToFlag) {
                SettingName(
                    row: .offerToFlag, model: model,
                    name: Text(
                        "Offer to flag a card you forget often",
                        comment:
                            "Settings, under Advanced: whether the review panel offers to flag a card the user keeps answering “Forgot”, Anki's Again, to while it's out of its learning and relearning steps, so it gets fixed."
                    ))
                Text(
                    "So it gets fixed. Ficha never flags a card on its own.",
                    comment: "Settings, under Advanced: below the offer to flag a card forgotten often.")
            }
        case .forgottenOftenAfter:
            // While the offer is on.
            if let number = Binding($model.settings.forgottenOftenAfter) {
                Stepper(value: number, in: 4...20) {
                    SettingName(
                        row: .forgottenOftenAfter, model: model,
                        name: Text(
                            "After forgetting it \(number.wrappedValue) times",
                            comment:
                                "Settings, under Advanced: how many “Forgot” answers, Anki's Again, to one of a card's ways while it was out of its learning and relearning steps, Anki's lapses, since its front or back last changed, bring the offer to flag it."
                        ))
                }
            }
        }
    }

    /// Whether the panel offers to flag a card forgotten often: turned on,
    /// it offers after the default number.
    private var offersToFlag: Binding<Bool> {
        Binding(
            get: { model.settings.forgottenOftenAfter != nil },
            set: { offers in
                model.settings.forgottenOftenAfter = offers ? ReviewSettings.defaults.forgottenOftenAfter : nil
            })
    }
}

extension FocusedValues {
    /// Whether the keyboard is in Advanced's Longest interval field, where
    /// ⌘⌫ deletes what's before the insertion point, not Backups' copies.
    @Entry var isEditingLongestInterval: Bool?
}

/// Advanced's desired retention, which Settings steps a percent at a time,
/// within what the scheduler takes, as `Scheduler`'s changes decide.
private struct DesiredRetentionRow: View {
    let model: AppModel
    @Binding var scheduler: Scheduler
    /// What it does, under its name, above its range.
    let line: Text?

    var body: some View {
        LabeledContent {
            HStack {
                Text(scheduler.desiredRetention, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
                Stepper(value: retention, in: Scheduler.desiredRetentions, step: 0.01) {
                    name
                }
                .labelsHidden()
                .accessibilityValue(Text(scheduler.desiredRetention, format: .percent))
            }
        } label: {
            SettingName(row: .desiredRetention, model: model, name: name)
            line
            Text(
                "From \(Scheduler.desiredRetentions.lowerBound, format: .percent) to \(Scheduler.desiredRetentions.upperBound, format: .percent)",
                comment: "Settings, under Advanced: below the desired retention, the least and the most it can be.")
        }
    }

    /// The desired retention's name.
    private var name: Text {
        Text(
            "Desired retention",
            comment: "Settings, under Advanced: how likely the user wants to be to remember a card when it's due.")
    }

    /// The desired retention, which Settings steps a percent at a time.
    private var retention: Binding<Double> {
        Binding(
            get: { scheduler.desiredRetention },
            set: { retention in change(&scheduler) { $0.changingDesiredRetention(to: retention) } })
    }
}

/// What a setting at its most with no limit says: the reviews a day, under
/// Interruptions, so every due card comes the day it's due; and the longest
/// interval, under Advanced (#604).
private let noLimit = String(
    localized: "No limit",
    comment: """
        Settings: a setting at its most, with no limit: the reviews a day, under Interruptions, so every due card \
        comes the day it's due; or the longest interval, under Advanced, so a card may wait as long as it takes.
        """)

/// Advanced's longest interval, in days, typed or stepped, which a number
/// typed past its bounds stops at, as `Scheduler`'s changes decide: at its
/// most, 36,500 days, the field says No limit, as `LongestIntervalFormat`
/// writes and reads it (#604).
private struct LongestIntervalRow: View {
    let model: AppModel
    @Binding var scheduler: Scheduler
    /// What it does, under its name, above its unit.
    let line: Text?
    @Environment(\.appSize) private var appSize

    var body: some View {
        LabeledContent {
            HStack {
                TextField(value: longestInterval, format: LongestIntervalFormat(noLimit: noLimit)) {
                    name
                }
                .labelsHidden()
                .focusedValue(\.isEditingLongestInterval, true)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: fieldWidth)
                Stepper(value: longestInterval, in: Scheduler.longestIntervalsInDays) {
                    name
                }
                .labelsHidden()
            }
        } label: {
            SettingName(row: .longestInterval, model: model, name: name)
            line
            Text(
                "In days, or no limit",
                comment: """
                    Settings, under Advanced: below the longest interval, its unit, and that at its most it has no \
                    limit.
                    """)
        }
    }

    /// How wide the field is: as wide as the widest it shows, No limit or
    /// the most days below it, in its font at the app's size, so neither is
    /// cut, and 12 points at 100% for its bezel and insets, our own number,
    /// which the picture of Advanced checks.
    private var fieldWidth: CGFloat {
        let font = NSFont.monospacedDigitSystemFont(
            ofSize: CGFloat(appSize.scaled(NSFont.systemFontSize)), weight: .regular)
        let most = (Scheduler.longestIntervalsInDays.upperBound - 1).formatted()
        return (max(noLimit.width(in: font), most.width(in: font)) + CGFloat(appSize.scaled(12))).rounded(.up)
    }

    /// The longest interval's name.
    private var name: Text {
        Text(
            "Longest interval",
            comment: "Settings, under Advanced: the longest a card can wait after a review, in days.")
    }

    /// The longest interval, in days, which a number typed past its bounds
    /// stops at.
    private var longestInterval: Binding<Int> {
        Binding(
            get: { scheduler.longestIntervalInDays },
            set: { days in change(&scheduler) { $0.changingLongestInterval(toDays: days) } })
    }
}

/// Changes `scheduler` to what `edit` makes of it, unless it makes none.
private func change(_ scheduler: inout Scheduler, with edit: (Scheduler) -> Scheduler?) {
    if let changed = edit(scheduler) {
        scheduler = changed
    }
}

/// A step's row in Settings' Advanced tab: the step's place in its list,
/// from 0, and its interval. A form tells its rows apart by their IDs across
/// its sections, so each list's rows have their own, or the form mixes up the
/// two lists' rows and draws them in the wrong sections.
private struct StepRow: Identifiable {
    struct ID: Hashable {
        let list: Scheduler.StepList
        let index: Int
    }

    let list: Scheduler.StepList
    let index: Int
    let interval: Duration

    var id: ID { ID(list: list, index: index) }
}

/// The rows of a list of steps in Settings' Advanced tab, the learning steps
/// or the relearning steps, as FSRS spaces cards with them, as Anki's deck
/// options hold them (#404): each picked from the intervals `Scheduler`
/// offers it, which keeps a step longer than the one before it and shorter
/// than the one after it, then a button that adds one. A list may have none.
/// A change applies from each card's next review.
private struct StepsSettings: View {
    /// Which steps they are.
    let list: Scheduler.StepList
    /// The settings that hold them.
    @Binding var scheduler: Scheduler

    var body: some View {
        ForEach(scheduler.steps(list).enumerated().map { StepRow(list: list, index: $0.offset, interval: $0.element) })
        { row in
            let index = row.index
            let interval = row.interval
            HStack {
                Picker(selection: step(index, lasting: interval)) {
                    spans(scheduler.intervals(forStep: index, of: list), including: interval)
                } label: {
                    Text(
                        "Step \(index + 1)",
                        comment: "Settings, under Advanced: a learning or relearning step, counted from 1.")
                }
                Button {
                    change(&scheduler) { $0.removingStep(index, of: list) }
                } label: {
                    Label {
                        Text(
                            "Remove Step \(index + 1)",
                            comment: "Settings, under Advanced: removes a learning or relearning step.")
                    } icon: {
                        Image(systemName: "minus.circle")
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            }
        }
        Button {
            change(&scheduler) { $0.addingStep(to: list) }
        } label: {
            Text("Add Step", comment: "Settings, under Advanced: adds a learning or relearning step at the end.")
        }
        .disabled(scheduler.addingStep(to: list) == nil)
    }

    /// The interval of the step at `index`, which lasts `interval` as its row
    /// shows. The row may outlive its step for a moment once Lucas removes
    /// it, so the step is never read by its index.
    private func step(_ index: Int, lasting interval: Duration) -> Binding<Duration> {
        Binding(
            get: { interval },
            set: { newInterval in change(&scheduler) { $0.changingStep(index, of: list, to: newInterval) } })
    }
}

/// The hour of the day `hour` starts at, as the Mac writes it, like "9:00":
/// 24 is midnight, at the end of the day.
func hourOfDay(_ hour: Int) -> String {
    let start = DateComponents(calendar: .autoupdatingCurrent, year: 2001, month: 1, day: 1, hour: hour)
    return start.date?.formatted(date: .omitted, time: .shortened) ?? "\(hour)"
}

/// The options of a picker of counts: `range`, along with `current`.
@ViewBuilder
private func counts(_ range: ClosedRange<Int>, including current: Int) -> some View {
    ForEach(Set(range).union([current]).sorted(), id: \.self) { count in
        Text(count, format: .number).tag(count)
    }
}

/// The options of a picker of spans of time: `options`, along with `current`,
/// shortest first, in words, like "20 minutes", in `units`.
@ViewBuilder
private func spans(
    _ options: [Duration],
    including current: Duration,
    in units: Set<Duration.UnitsFormatStyle.Unit> = [.days, .hours, .minutes]
) -> some View {
    ForEach(Set(options).union([current]).sorted(), id: \.self) { span in
        Text(span.formatted(.units(allowed: units, width: .wide))).tag(span)
    }
}

/// The separations to pick from.
private let separations: [Duration] = [10, 15, 20, 30, 45, 60, 90, 120, 180, 240].map(Duration.minutes)
/// The look-aheads to pick from.
private let lookAheads: [Duration] = [0, 5, 10, 15, 20, 30, 45, 60].map(Duration.minutes)
/// The auto-closes to pick from.
private let autoCloses: [Duration] = [1, 2, 3, 5, 10, 15, 20, 30, 60].map(Duration.minutes)
/// The waits after the Mac wakes to pick from.
private let waitsAfterWaking: [Duration] = [0, 1, 2, 3, 5, 10, 15].map(Duration.minutes)
/// The idle times to pick from, before the review panel takes the keyboard.
private let idleTimes: [Duration] = [1, 2, 3, 5, 10, 15, 30].map { .seconds($0) }
/// The waits after a suppression to pick from.
private let waitsAfterSuppression: [Duration] = [0, 1, 2, 3, 5, 10, 15].map(Duration.minutes)
