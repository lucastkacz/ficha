import FichaCore
import FichaData
import Testing

/// Tests on the app's one size, which every window's state carries (ADR
/// 0056): the keys, from any window, and Settings' Size row change the same
/// one.
struct OneAppSizeTests {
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
}
