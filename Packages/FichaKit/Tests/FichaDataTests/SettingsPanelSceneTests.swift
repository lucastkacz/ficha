import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the panel's scene and Hold appearances back during's four
/// scripts (ADR 0062, #701): where the panel stands at moments of the loop,
/// as the planner says it shows up, from a setting's value given to it.
struct SettingsPanelSceneTests {
    let calendar: Calendar

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
    }

    @Test(
        "with Meetings on, the panel stays up in the icon while the meeting is on, and drops once it ends",
        .bug(id: 701))
    func aMeetingHoldsThePanelBack() throws {
        let scene = try SettingsPanelScene(.meetings, settings: .defaults, calendar: calendar)

        #expect(scene.suppression == .meeting)
        #expect(scene.frame(at: 1.5).lowered == 0)
        #expect(scene.frame(at: 1.5).isOn)
        #expect(!scene.frame(at: 5).isOn)
        #expect(scene.frame(at: 5).lowered == 1)
        #expect(scene.frame(at: 5).waitLeft == nil)
        // Past the loop, it wraps.
        #expect(scene.frame(at: 7.5) == scene.frame(at: 1.5))
        #expect(scene.stillFrame == scene.frame(at: 1.5))
    }

    @Test("with Meetings off, the panel drops while the meeting is on", .bug(id: 701))
    func meetingsOffLetsItDrop() throws {
        var settings = ReviewSettings.defaults
        settings.suppressionsThatApply.remove(.meeting)

        let scene = try SettingsPanelScene(.meetings, settings: settings, calendar: calendar)

        #expect(scene.frame(at: 1.5).isOn)
        #expect(scene.frame(at: 1.5).lowered == 1)
    }

    @Test(
        "Videos' and Full-screen apps' scripts hold the panel back during a video and a full-screen app",
        .bug(id: 701))
    func videosAndFullScreen() throws {
        let videos = try SettingsPanelScene(.videos, settings: .defaults, calendar: calendar)
        let fullScreen = try SettingsPanelScene(.fullScreenApps, settings: .defaults, calendar: calendar)

        #expect(videos.suppression == .video)
        #expect(fullScreen.suppression == .fullScreen)
        #expect(videos.frame(at: 2).lowered == 0)
        #expect(fullScreen.frame(at: 2).lowered == 0)
        #expect(videos.frame(at: 5).lowered == 1)
        #expect(fullScreen.frame(at: 5).lowered == 1)
        // Still, what holds the panel back is on, and the panel up in the
        // icon.
        for scene in [videos, fullScreen] {
            #expect(scene.stillFrame.lowered == 0)
            #expect(scene.stillFrame.isOn)
            #expect(scene.stillFrame.suppression == scene.suppression)
            #expect(scene.stillFrame.waitLeft == nil)
        }
    }

    @Test("the panel goes back up into the icon as the loop ends, and a time before it wraps into it", .bug(id: 701))
    func thePanelGoesBackUp() throws {
        let scene = try SettingsPanelScene(.meetings, settings: .defaults, calendar: calendar)

        #expect(scene.frame(at: 5.4).lowered == 1)
        #expect(scene.frame(at: 5.8).lowered < 1)
        #expect(scene.frame(at: 5.8).lowered > scene.frame(at: 5.95).lowered)
        #expect(scene.frame(at: -4.5) == scene.frame(at: 1.5))
    }

    @Test(
        "when active hours end before Then wait does, the panel never drops, as the planner never shows it",
        .bug(id: 701))
    func neverDropsPastActiveHours() throws {
        var settings = ReviewSettings.defaults
        settings.activeHours = try #require(ActiveHours(from: 9, to: 10))
        settings.waitAfterSuppression = .seconds(60 * 60)

        let scene = try SettingsPanelScene(.thenWait, settings: settings, calendar: calendar)

        for seconds in stride(from: 0.0, to: SettingsPanelScene.loop, by: 0.25) {
            #expect(scene.frame(at: seconds).lowered == 0, "\(seconds)")
        }
    }

    @Test(
        "Then wait's script waits the setting's value once the meeting ends, which it shows running out, and then the panel drops",
        .bug(id: 701))
    func thenWaitWaitsItsValue() throws {
        var settings = ReviewSettings.defaults
        settings.waitAfterSuppression = .seconds(5 * 60)

        let scene = try SettingsPanelScene(.thenWait, settings: settings, calendar: calendar)
        let halfway = scene.frame(at: 3.5)
        let left = try #require(halfway.waitLeft)

        #expect(scene.suppression == .meeting)
        #expect(!halfway.isOn)
        #expect(halfway.lowered == 0)
        #expect(abs(left.timeInterval - 150) < 0.01)
        #expect(scene.frame(at: 3.9).lowered == 0)
        #expect(scene.frame(at: 4.7).lowered == 1)
        #expect(scene.frame(at: 4.7).waitLeft == nil)
        #expect(scene.stillFrame == halfway)
    }

    @Test("with no wait, Then wait's panel drops as the meeting ends", .bug(id: 701))
    func noWaitDropsAtOnce() throws {
        var settings = ReviewSettings.defaults
        settings.waitAfterSuppression = .zero

        let scene = try SettingsPanelScene(.thenWait, settings: settings, calendar: calendar)

        #expect(scene.frame(at: 2.9).lowered == 0)
        #expect(scene.frame(at: 3.7).lowered == 1)
    }

    @Test("Then wait's script holds the panel back with the first of what holds it back that's on", .bug(id: 701))
    func thenWaitTakesWhatHoldsItBack() throws {
        var settings = ReviewSettings.defaults
        settings.suppressionsThatApply = [.video, .fullScreen]
        let video = try SettingsPanelScene(.thenWait, settings: settings, calendar: calendar)
        settings.suppressionsThatApply = [.fullScreen]

        let fullScreen = try SettingsPanelScene(.thenWait, settings: settings, calendar: calendar)
        settings.suppressionsThatApply = []
        let focus = try SettingsPanelScene(.thenWait, settings: settings, calendar: calendar)

        #expect(video.suppression == .video)
        #expect(fullScreen.suppression == .fullScreen)
        #expect(focus.suppression == .focus)
        #expect(focus.frame(at: 1.5).lowered == 0)
    }
}
