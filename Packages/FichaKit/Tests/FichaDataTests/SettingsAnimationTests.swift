import FichaCore
import FichaData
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
        #expect(popover.open == nil)

        popover.click(.meetings)
        #expect(popover.open == .meetings)
        popover.click(.videos)
        #expect(popover.open == .videos)
        popover.click(.videos)
        #expect(popover.open == nil)
        popover.click(.waitAfterSuppression)
        popover.close()
        #expect(popover.open == nil)
    }
}
