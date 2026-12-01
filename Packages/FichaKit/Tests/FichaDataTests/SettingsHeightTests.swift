import FichaData
import Testing

/// Tests on how tall Settings is (ADR 0050, #603): each tab as tall as its
/// rows up to a cap, three quarters of the screen until the user drags the
/// window's corner, and then the height they dragged to, within the floor
/// and the screen.
struct SettingsHeightTests {
    /// A screen whose visible height is 1,000 points.
    let screen = 1_000.0

    @Test(
        "a tab taller than the cap shows at the cap, a shorter one at its own height, and with no height kept the cap is three quarters of the screen",
        .bug(id: 603))
    func aTabShowsUpToTheCap() {
        let height = SettingsHeight(stored: nil, screen: screen)

        #expect(height.cap == 750)
        #expect(height.height(ofContent: 980) == 750)
        #expect(height.height(ofContent: 420) == 420)
        #expect(SettingsHeight(stored: 600, screen: screen).height(ofContent: 980) == 600)
    }

    @Test(
        "a height the user drags Settings to is kept and reads back as the cap, within the floor and the screen",
        .bug(id: 603))
    func aDraggedHeightIsKept() {
        let kept = SettingsHeight.kept(dragged: 612.4, screen: screen)

        #expect(kept == 612)
        #expect(SettingsHeight(stored: kept, screen: screen).cap == 612)
        #expect(SettingsHeight.kept(dragged: 100, screen: screen) == Int(SettingsHeight.floor))
        #expect(SettingsHeight.kept(dragged: 1_400, screen: screen) == 1_000)
        // Kept on a taller screen, read on a smaller one.
        #expect(SettingsHeight(stored: 1_200, screen: 800).cap == 800)
        #expect(SettingsHeight(stored: 40, screen: screen).cap == SettingsHeight.floor)
        #expect(SettingsHeight.tallest(screen: screen) == 1_000)
        #expect(SettingsHeight.tallest(screen: 200) == SettingsHeight.floor)
    }
}
