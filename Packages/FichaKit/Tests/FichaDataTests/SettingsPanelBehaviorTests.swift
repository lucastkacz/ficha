import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the panel's scene as General's and Panel's scripts move it (ADR
/// 0062, #709): where the icon, the count, the panel and the keyboard stand
/// at moments of the loop, from a setting's value given to it.
struct SettingsPanelBehaviorTests {
    let calendar: Calendar

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
    }

    /// `duration` in seconds.
    func seconds(_ duration: Duration?) -> Double? {
        duration.map { Double($0.components.seconds) + Double($0.components.attoseconds) / 1e18 }
    }

    /// Ficha's defaults, with `change` made to them.
    func values(_ change: (inout SettingValues) -> Void = { _ in }) -> SettingValues {
        var values = SettingValues.defaults
        change(&values)
        return values
    }

    @Test(
        "Start at login: the Mac logs in, and the icon comes on its own while it's on, and never while it's off",
        .bug(id: 709))
    func startAtLogin() throws {
        let on = try SettingsPanelBehavior(
            .startAtLogin, values: values { $0.startsAtLogin = true }, calendar: calendar)
        let off = try SettingsPanelBehavior(
            .startAtLogin, values: values { $0.startsAtLogin = false }, calendar: calendar)

        #expect(!on.frame(at: 0.5).loggedIn)
        #expect(!on.frame(at: 0.5).iconShows)
        #expect(on.frame(at: 3).loggedIn)
        #expect(on.frame(at: 3).iconShows)
        #expect(off.frame(at: 3).loggedIn)
        #expect(!off.frame(at: 3).iconShows)
        #expect(on.frame(at: 3).lowered == 0)
        #expect(on.stillFrame == on.frame(at: 3))
        #expect(on.frame(at: 9) == on.frame(at: 3))
    }

    @Test(
        "Show how many cards are due: a number beside the icon, as the menu bar counts them, and the icon alone when off",
        .bug(id: 709))
    func dueCount() throws {
        let on = try SettingsPanelBehavior(.dueCount, values: values { $0.showsDueCount = true }, calendar: calendar)
        let off = try SettingsPanelBehavior(.dueCount, values: values { $0.showsDueCount = false }, calendar: calendar)

        #expect(on.frame(at: 0.5).dueCount == 0)
        #expect(on.frame(at: 1.5).dueCount == 1)
        #expect(on.frame(at: 3).dueCount == 2)
        #expect(on.frame(at: 4.5).dueCount == 3)
        #expect(off.frame(at: 4.5).dueCount == nil)
        #expect(off.frame(at: 4.5).iconShows)
        #expect(on.stillFrame == on.frame(at: 4.5))
    }

    @Test("Size: ⌘+ grows the panel and its card a step from the app's size, and ⌘− brings it back", .bug(id: 709))
    func size() throws {
        let scene = try SettingsPanelBehavior(.size, values: values { $0.size = .normal }, calendar: calendar)

        #expect(scene.frame(at: 1).size == .normal)
        #expect(scene.frame(at: 1).pressed == nil)
        #expect(scene.frame(at: 1.7).pressed == .larger)
        #expect(scene.frame(at: 2.5).size == CardSize.normal.larger)
        #expect(scene.frame(at: 2.5).pressed == nil)
        #expect(scene.frame(at: 3.7).pressed == .smaller)
        #expect(scene.frame(at: 4.5).size == .normal)
        #expect(scene.frame(at: 2.5).lowered == 1)
        #expect(scene.stillFrame == scene.frame(at: 2.5))
    }

    @Test("Size at its largest: ⌘− shrinks it a step first, and ⌘+ brings it back", .bug(id: 709))
    func sizeAtTheLargest() throws {
        let largest = try #require(CardSize.steps.last)
        let scene = try SettingsPanelBehavior(.size, values: values { $0.size = largest }, calendar: calendar)

        #expect(scene.frame(at: 1.7).pressed == .smaller)
        #expect(scene.frame(at: 2.5).size == largest.smaller)
        #expect(scene.frame(at: 3.7).pressed == .larger)
        #expect(scene.frame(at: 4.5).size == largest)
    }

    @Test(
        "Take the keyboard once idle: the panel drops while you type, and takes the keys once typing stopped that long",
        .bug(id: 709))
    func takeTheKeyboardOnceIdle() throws {
        let scene = try SettingsPanelBehavior(
            .takeTheKeyboard, values: values { $0.review.focusMode = .onceIdle }, calendar: calendar)
        let threshold = try #require(seconds(SettingValues.defaults.review.idleBeforeTakingKeyboard))

        #expect(scene.frame(at: 0.5).lowered == 0)
        #expect(scene.frame(at: 2).lowered == 1)
        #expect(scene.frame(at: 2).typing)
        #expect(!scene.frame(at: 2).hasKeyboard)
        #expect(!scene.frame(at: 3.5).typing)
        #expect(abs((seconds(scene.frame(at: 3.5).idle) ?? 0) - threshold / 2) < 0.01)
        #expect(!scene.frame(at: 3.5).hasKeyboard)
        #expect(scene.frame(at: 4.5).hasKeyboard)
        #expect(!scene.frame(at: 4.5).clicked)
        #expect(scene.frame(at: 5.9).lowered < 1)
        #expect(scene.stillFrame == scene.frame(at: 4.6))
    }

    @Test(
        "Take the keyboard after a click: the panel waits for the click, and at once: it takes them as it drops",
        .bug(id: 709))
    func takeTheKeyboardAfterAClickOrAtOnce() throws {
        let never = try SettingsPanelBehavior(
            .takeTheKeyboard, values: values { $0.review.focusMode = .never }, calendar: calendar)
        let always = try SettingsPanelBehavior(
            .takeTheKeyboard, values: values { $0.review.focusMode = .always }, calendar: calendar)

        #expect(!never.frame(at: 4.4).hasKeyboard)
        #expect(!never.frame(at: 4.4).clicked)
        #expect(never.frame(at: 4.8).clicked)
        #expect(never.frame(at: 4.8).hasKeyboard)
        #expect(always.frame(at: 2).typing)
        #expect(always.frame(at: 2).hasKeyboard)
        #expect(!always.frame(at: 0.5).hasKeyboard)
    }

    @Test(
        "Idle for: typing stops, and after that long the panel takes the keys, whatever Take the keyboard says",
        .bug(id: 709))
    func idleFor() throws {
        let scene = try SettingsPanelBehavior(
            .idleFor,
            values: values {
                $0.review.focusMode = .never
                $0.review.idleBeforeTakingKeyboard = .seconds(30)
            }, calendar: calendar)

        #expect(scene.idleBeforeTakingKeyboard == .seconds(30))
        #expect(abs((seconds(scene.frame(at: 3.5).idle) ?? 0) - 15) < 0.01)
        #expect(!scene.frame(at: 3.5).hasKeyboard)
        #expect(scene.frame(at: 4.5).hasKeyboard)
    }

    @Test(
        "Close it when untouched: nobody touches the panel, it goes back up once that long passed, and its card comes back later",
        .bug(id: 709))
    func closeWhenUntouched() throws {
        let scene = try SettingsPanelBehavior(
            .closeWhenUntouched, values: values { $0.review.autoClose = .seconds(120) }, calendar: calendar)

        #expect(scene.frame(at: 0.3).lowered == 0)
        #expect(scene.frame(at: 1.5).lowered == 1)
        #expect(abs((seconds(scene.frame(at: 3).untouchedLeft) ?? 0) - 60) < 0.01)
        #expect(scene.frame(at: 5.7).lowered == 0)
        #expect(scene.frame(at: 5.7).comesBackLater)
        #expect(!scene.frame(at: 3).comesBackLater)
        #expect(scene.stillFrame == scene.frame(at: 3))
    }

    @Test("Idle for and Take the keyboard hold still with the panel down and the keys taken", .bug(id: 709))
    func keyboardStillFrames() throws {
        for focusMode in [FocusMode.never, .onceIdle, .always] {
            let scene = try SettingsPanelBehavior(
                .takeTheKeyboard, values: values { $0.review.focusMode = focusMode }, calendar: calendar)
            #expect(scene.stillFrame == scene.frame(at: 4.6), "\(focusMode)")
            #expect(scene.stillFrame.hasKeyboard, "\(focusMode)")
        }
        let idleFor = try SettingsPanelBehavior(.idleFor, values: values(), calendar: calendar)
        #expect(idleFor.stillFrame == idleFor.frame(at: 4.6))
        #expect(idleFor.stillFrame.hasKeyboard)
    }
}
