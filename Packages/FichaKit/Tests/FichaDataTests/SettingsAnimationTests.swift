import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on which rows of Settings have an ⓘ and an animation, where the ⓘ
/// sits and which line its popover shows, and on the popover being one at a
/// time (ADR 0062).
struct SettingsAnimationTests {
    /// The eight rows that hold no setting (ADR 0062).
    static let holdNoSetting: Set<SettingsRow> = [
        .version, .privacyPolicy, .photoCredits, .fichasDay, .backupsFolder, .lastBackup, .copies, .diagnostics,
    ]
    /// The settings with no name on a row of their own, whose ⓘ sits on
    /// their section's heading.
    static let onTheirHeading: Set<SettingsRow> = [.pace, .queue, .learningSteps, .relearningSteps, .decksToSync]

    @Test(
        "of Settings' 39 rows, the 31 that hold a setting name an animation or none yet, the eight that hold none name none, and Hold appearances back during's four name the panel's",
        .bug(id: 701))
    func eachRowNamesItsAnimation() {
        #expect(SettingsRow.allCases.count == 39)
        for row in SettingsRow.allCases {
            if Self.holdNoSetting.contains(row) {
                #expect(row.animation == .holdsNoSetting, "\(row)")
            } else {
                #expect(row.animation != .holdsNoSetting, "\(row)")
            }
        }
        #expect(SettingsRow.allCases.count { $0.animation != .holdsNoSetting } == 31)
        #expect(SettingsRow.meetings.animation == .animation(.panel(.meetings)))
        #expect(SettingsRow.videos.animation == .animation(.panel(.videos)))
        #expect(SettingsRow.fullScreenApps.animation == .animation(.panel(.fullScreenApps)))
        #expect(SettingsRow.waitAfterSuppression.animation == .animation(.panel(.thenWait)))
    }

    @Test(
        "each setting's ⓘ sits after its name, but those with no name on a row of their own, on their section's heading",
        .bug(id: 701))
    func eachSaysWhereItsInfoSits() {
        for row in SettingsRow.allCases {
            if Self.holdNoSetting.contains(row) {
                #expect(row.infoPlace == nil, "\(row)")
            } else if Self.onTheirHeading.contains(row) {
                #expect(row.infoPlace == .onItsSectionsHeading, "\(row)")
            } else {
                #expect(row.infoPlace == .afterItsName, "\(row)")
            }
        }
    }

    @Test(
        "a popover shows the line under its setting's name, Meetings' and Videos' their own, or its section's footer",
        .bug(id: 701))
    func eachSaysWhichLineItsPopoverShows() {
        let settings = ReviewSettings.defaults

        #expect(SettingsRow.meetings.popoverLine(with: settings) == .itsOwnLine(.meetings))
        #expect(SettingsRow.videos.popoverLine(with: settings) == .itsOwnLine(.videos))
        #expect(SettingsRow.fullScreenApps.popoverLine(with: settings) == .line(.of(.fullScreenApps)))
        #expect(SettingsRow.waitAfterSuppression.popoverLine(with: settings) == .line(.of(.waitAfterSuppression)))
        #expect(SettingsRow.takeTheKeyboard.popoverLine(with: settings) == .line(.takeTheKeyboard(.onceIdle)))
        #expect(SettingsRow.pace.popoverLine(with: settings) == .sectionsFooter(.howFast))
        #expect(SettingsRow.forgottenOftenAfter.popoverLine(with: settings) == .sectionsFooter(.forgottenOften))
        for row in Self.holdNoSetting {
            #expect(row.popoverLine(with: settings) == nil, "\(row)")
        }
        for row in SettingsRow.allCases where !Self.holdNoSetting.contains(row) {
            #expect(row.popoverLine(with: settings) != nil, "\(row)")
        }
    }

    @Test(
        "a click on an ⓘ opens its popover, on another swaps it, on the same closes it, and a click outside or Escape closes it",
        .bug(id: 701))
    func onePopoverAtATime() {
        var popover = SettingsInfoPopover()
        let now = Date(timeIntervalSinceReferenceDate: 0)
        #expect(popover.open == nil)

        popover.click(.meetings, at: now)
        #expect(popover.open == .meetings)
        popover.click(.videos, at: now)
        #expect(popover.open == .videos)
        popover.click(.videos, at: now)
        #expect(popover.open == nil)
        popover.click(.waitAfterSuppression, at: now)
        #expect(popover.open == .waitAfterSuppression)
        popover.dismiss(at: now)
        #expect(popover.open == nil)
        popover.click(.meetings, at: now)
        #expect(popover.open == .meetings)
        popover.close()
        #expect(popover.open == nil)
    }

    @Test(
        "a click on the open popover's ⓘ, which closes it first as a click outside, only closes it, and later opens it",
        .bug(id: 701))
    func theSameClickOnlyCloses() {
        var popover = SettingsInfoPopover()
        let now = Date(timeIntervalSinceReferenceDate: 0)

        popover.click(.meetings, at: now)
        popover.dismiss(at: now.addingTimeInterval(1))
        popover.click(.meetings, at: now.addingTimeInterval(1.1))
        #expect(popover.open == nil)
        // The next click opens it again.
        popover.click(.meetings, at: now.addingTimeInterval(1.2))
        #expect(popover.open == .meetings)
        // Right after a close, a click on another ⓘ opens its popover.
        popover.dismiss(at: now.addingTimeInterval(2))
        popover.click(.videos, at: now.addingTimeInterval(2.1))
        #expect(popover.open == .videos)
        // And after Escape a while ago, a click on the same opens it.
        popover.dismiss(at: now.addingTimeInterval(3))
        popover.click(.videos, at: now.addingTimeInterval(4))
        #expect(popover.open == .videos)
    }

    @Test("the ⓘ shows after a setting's name where its animation is built and it sits there", .bug(id: 708))
    func infoAfterItsName() {
        #expect(SettingsRow.meetings.hasInfoAfterItsName)
        #expect(SettingsRow.activeHoursStart.hasInfoAfterItsName)
        #expect(!SettingsRow.fichasDay.hasInfoAfterItsName)
        #expect(!SettingsRow.pace.hasInfoAfterItsName)
    }

    @Test(
        "General's, Pace's and Panel's eight settings name their animations, and How fast?'s and Up next's ⓘ sit on their headings",
        .bug(id: 709))
    func generalPaceAndPanel() {
        let animations: [SettingsRow: SettingAnimation] = [
            .startAtLogin: .panelBehavior(.startAtLogin), .dueCountInMenuBar: .panelBehavior(.dueCount),
            .size: .panelBehavior(.size), .takeTheKeyboard: .panelBehavior(.takeTheKeyboard),
            .idleBeforeTakingTheKeyboard: .panelBehavior(.idleFor),
            .closeWhenUntouched: .panelBehavior(.closeWhenUntouched), .pace: .newCards(.howFast),
            .queue: .newCards(.upNext),
        ]

        for (row, animation) in animations {
            #expect(row.animation == .animation(animation), "\(row)")
        }
        #expect(SettingsRow.startAtLogin.hasInfoAfterItsName)
        #expect(SettingsRow.size.hasInfoAfterItsName)
        #expect(SettingsRow.pace.hasInfoOnItsSectionsHeading)
        #expect(SettingsRow.queue.hasInfoOnItsSectionsHeading)
        #expect(!SettingsRow.startAtLogin.hasInfoOnItsSectionsHeading)
    }

    @Test(
        "Advanced's nine settings name their animations, and the learning and relearning steps' ⓘ sit on their headings",
        .bug(id: 710))
    func advanced() {
        let animations: [SettingsRow: SettingAnimation] = [
            .learningSteps: .card(.learningSteps), .relearningSteps: .card(.relearningSteps),
            .desiredRetention: .card(.desiredRetention), .longestInterval: .card(.longestInterval),
            .offerToFlag: .card(.offerToFlag), .forgottenOftenAfter: .card(.forgottenOftenAfter),
            .nextDayStartsAt: .day(.nextDayStartsAt), .backupFrequency: .backups(.backUp),
            .backupsKept: .backups(.backupsToKeep),
        ]

        for (row, animation) in animations {
            #expect(row.animation == .animation(animation), "\(row)")
        }
        #expect(SettingsRow.learningSteps.hasInfoOnItsSectionsHeading)
        #expect(SettingsRow.relearningSteps.hasInfoOnItsSectionsHeading)
        #expect(SettingsRow.desiredRetention.hasInfoAfterItsName)
        #expect(SettingsRow.backupsKept.hasInfoAfterItsName)
        #expect(SettingsRow.backupsFolder.animation == .holdsNoSetting)
        #expect(SettingsRow.lastBackup.animation == .holdsNoSetting)
        #expect(SettingsRow.copies.animation == .holdsNoSetting)
    }

    @Test(
        "Sync's three settings name iCloud's animations, and every row that holds a setting has its animation",
        .bug(id: 711))
    func syncAndEveryRow() {
        #expect(SettingsRow.syncWithICloud.animation == .animation(.iCloud(.syncWithICloud)))
        #expect(SettingsRow.cardsToSync.animation == .animation(.iCloud(.cardsToSync)))
        #expect(SettingsRow.decksToSync.animation == .animation(.iCloud(.decksToSync)))
        #expect(SettingsRow.decksToSync.hasInfoOnItsSectionsHeading)
        for row in SettingsRow.allCases where !Self.holdNoSetting.contains(row) {
            guard case .animation = row.animation else {
                Issue.record("\(row) has no animation")
                continue
            }
            #expect(row.hasInfoAfterItsName || row.hasInfoOnItsSectionsHeading, "\(row)")
        }
    }
}
