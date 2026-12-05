import FichaCore
import FichaData
import Testing

/// Tests on the app's one size, which every window's state carries (ADR
/// 0056): the keys, from any window, and Settings' Size row change the same
/// one, and no window the app sizes passes a small screen at the largest.
struct AppSizeTests {
    // The visible frame of a 1440 by 900 point screen, less its 25-point menu
    // bar: a 13-inch MacBook Air's default.
    private static let smallScreen = WindowArea(width: 1440, height: 875)

    @Test(
        "the keys from any window and Settings' Size row change one size, within 80% to 200%, and a key steps from the size the row chose",
        .bug(id: 661))
    func theKeysAndTheRowChangeOneSize() throws {
        var app = AppSize()
        #expect(app.size == .normal)

        // A key pressed in one window, and then in another, steps the same size.
        app.press(.equals)
        app.press(.plus)
        #expect(app.size.percent == 120)

        // The row's size is the one the next key steps from.
        app.choose(try #require(CardSize(percent: 170)))
        app.press(.minus)
        #expect(app.size.percent == 160)

        // The keys stop at the limits, and ⌘0 goes back to 100%.
        for _ in 0..<20 { app.press(.plus) }
        #expect(app.size.percent == 200)
        for _ in 0..<20 { app.press(.minus) }
        #expect(app.size.percent == 80)
        app.press(.zero)
        #expect(app.size == .normal)
    }

    @Test("the app opens at the size this Mac kept, moved once from an older build's", .bug(id: 661))
    func itOpensAtTheKeptSize() {
        let first = AppSize.opening(from: KeptSizes(reviewPanel: 150, cardsWindow: 90))
        #expect(first.appSize.size.percent == 150)
        #expect(first.kept == KeptSizes(app: 150))
    }

    // Settings' toolbar, its five tabs' names at macOS's size, needs less
    // than Settings' least 500 points; 700 stands for a wider one, as a
    // language with longer names could need, whose 1400 points at 200% still
    // fit.
    @Test(
        "at 200%, no window passes the visible frame of a 1440 by 900 point screen", .bug(id: 661),
        arguments: [(0.0, 1000.0), (500, 1000), (700, 1400)])
    func noWindowPassesASmallScreen(settingsToolbar: Double, settingsWidth: Double) throws {
        let largest = try #require(CardSize.steps.last)
        for window in SizedWindow.allCases {
            let size = window.size(at: largest, within: Self.smallScreen)
            #expect(size.width <= Self.smallScreen.width, "\(window)")
            #expect(size.height <= Self.smallScreen.height, "\(window)")
        }
        // Photo credits is never taller than Settings at its least.
        #expect(SizedWindow.photoCredits.size(at: largest, within: Self.smallScreen).height == SettingsHeight.floor)
        // The review panel grows with the card, as `panelWidth` says.
        #expect(largest.panelWidth(within: Self.smallScreen.width) == 800)
        #expect(largest.panelWidth(within: 600) == 600)
        // Settings grows too, within the screen.
        let settings = SettingsWidth.width(toolbar: settingsToolbar, at: largest, within: Self.smallScreen.width)
        #expect(settings == settingsWidth)
        #expect(settings <= Self.smallScreen.width)
    }
}
