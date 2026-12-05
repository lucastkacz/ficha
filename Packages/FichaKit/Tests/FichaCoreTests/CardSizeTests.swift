import FichaCore
import Testing

struct CardSizeTests {
    @Test("100% is the normal size, and each step moves it by 10%, up to 200% and down to 80%")
    func stepsStopAtTheLimits() throws {
        #expect(CardSize.normal.percent == 100)
        #expect(CardSize.normal.larger.percent == 110)
        #expect(CardSize.normal.smaller.percent == 90)

        let largest = try #require(CardSize(percent: 200))
        #expect(largest.larger == largest)
        #expect(largest.smaller.percent == 190)

        let smallest = try #require(CardSize(percent: 80))
        #expect(smallest.smaller == smallest)
        #expect(smallest.larger.percent == 90)
    }

    @Test("only a step builds from a stored percent", arguments: [85, 0, 300, -100, 70, 210, 101])
    func anythingElseDoesNotBuild(percent: Int) {
        #expect(CardSize(percent: percent) == nil)
    }

    @Test("every step from 80% to 200% builds from its percent, in order")
    func theStepsAreEveryTenPercent() {
        #expect(CardSize.steps.map(\.percent) == [80, 90, 100, 110, 120, 130, 140, 150, 160, 170, 180, 190, 200])
        #expect(CardSize.steps.allSatisfy { CardSize(percent: $0.percent) == $0 })
    }

    @Test("a length scales with the size, and stays as it is at 100%")
    func aLengthScales() throws {
        #expect(CardSize.normal.scaled(17) == 17)
        #expect(try #require(CardSize(percent: 150)).scaled(17) == 25.5)
        #expect(try #require(CardSize(percent: 80)).scaled(10) == 8)
    }

    @Test(
        "the panel is 400 pt wide up to 100%, and 400 pt times the size above it",
        arguments: [(80, 400.0), (90, 400), (100, 400), (110, 440), (120, 480), (200, 800)])
    func thePanelsWidth(percent: Int, width: Double) throws {
        #expect(try #require(CardSize(percent: percent)).panelWidth == width)
    }

    @Test("an image's height limit is 280 pt at 100%, doubles at 200%, and follows a short screen")
    func anImagesHeightLimit() throws {
        let largest = try #require(CardSize(percent: 200))

        // A third of the panel's tallest is past 280 pt on a large screen.
        #expect(CardSize.normal.imageHeightLimit(panelTallest: 900) == 280)
        #expect(largest.imageHeightLimit(panelTallest: 900) == 560)
        // On a short one, it's less, and scales from there.
        #expect(CardSize.normal.imageHeightLimit(panelTallest: 600) == 200)
        #expect(largest.imageHeightLimit(panelTallest: 600) == 400)
        // A window with no tallest of its own, as `make render`'s.
        #expect(CardSize.normal.imageHeightLimit(panelTallest: .infinity) == 280)
    }

    @Test("an image is never taller than the panel's tallest, at any size or on any screen")
    func anImageIsNeverTallerThanThePanel() {
        for size in CardSize.steps {
            for tallest in [120.0, 300, 600, 840, 1200] {
                #expect(size.imageHeightLimit(panelTallest: tallest) <= tallest)
            }
        }
    }

    @Test(
        "an image takes less of the width it's offered below 100%, and all of it from 100% up",
        arguments: [(80, 288.0), (90, 324), (100, 360), (150, 360), (200, 360)])
    func anImagesWidthLimit(percent: Int, width: Double) throws {
        #expect(try #require(CardSize(percent: percent)).imageWidthLimit(offered: 360) == width)
    }
}

/// Tests on the two windows' card sizes (#605): the Cards window's is its
/// own, apart from the review panel's, and its grid fits fewer tiles a row
/// as it grows.
struct CardSizesTests {
    @Test(
        "the Cards window's size steps up, down and back to 100% at its limits, and changing it leaves the panel's as it was",
        .bug(id: 605))
    func theCardsWindowsSizeIsItsOwn() throws {
        let panel = try #require(CardSize(percent: 150))
        var sizes = CardSizes(reviewPanel: panel)

        sizes.apply(.plus, in: .cardsWindow)
        #expect(sizes.cardsWindow.percent == 110)
        sizes.apply(.minus, in: .cardsWindow)
        sizes.apply(.minus, in: .cardsWindow)
        #expect(sizes.cardsWindow.percent == 90)
        for _ in 0..<5 {
            sizes.apply(.minus, in: .cardsWindow)
        }
        #expect(sizes.cardsWindow.percent == 80)
        for _ in 0..<15 {
            sizes.apply(.equals, in: .cardsWindow)
        }
        #expect(sizes.cardsWindow.percent == 200)
        sizes.apply(.zero, in: .cardsWindow)
        #expect(sizes.cardsWindow == .normal)
        #expect(sizes.reviewPanel == panel)
    }

    @Test("a key pressed in the review panel changes the panel's size alone", .bug(id: 605))
    func thePanelsSizeIsItsOwn() throws {
        let cardsWindow = try #require(CardSize(percent: 90))
        var sizes = CardSizes(cardsWindow: cardsWindow)

        sizes.apply(.plus, in: .reviewPanel)

        #expect(sizes.reviewPanel.percent == 110)
        #expect(sizes.cardsWindow == cardsWindow)
    }

    // 600 pt is the grid's width in a Cards window of about 1,000 pt.
    @Test("at a given width, fewer tiles fit a row as the size grows", .bug(id: 605))
    func fewerTilesFitARowAsTheSizeGrows() throws {
        let perRow = CardSize.steps.map { $0.tilesPerRow(width: 600) }

        #expect(zip(perRow, perRow.dropFirst()).allSatisfy { $0 >= $1 })
        #expect(try #require(CardSize(percent: 80)).tilesPerRow(width: 600) == 6)
        #expect(CardSize.normal.tilesPerRow(width: 600) == 5)
        #expect(try #require(CardSize(percent: 150)).tilesPerRow(width: 600) == 3)
        #expect(try #require(CardSize(percent: 200)).tilesPerRow(width: 600) == 2)
        #expect(CardSize.normal.tileWidth == 112)
        #expect(try #require(CardSize(percent: 150)).tileWidth == 168)
        #expect(try #require(CardSize(percent: 200)).tilesPerRow(width: 100) == 1)
    }
}

struct CardSizeKeyTests {
    @Test("⌘+ and ⌘= make a card larger, ⌘− smaller, and ⌘0 returns it to normal")
    func eachKeyChangesTheSize() throws {
        let large = try #require(CardSize(percent: 150))

        #expect(CardSizeKey.plus.applied(to: large).percent == 160)
        #expect(CardSizeKey.equals.applied(to: large).percent == 160)
        #expect(CardSizeKey.minus.applied(to: large).percent == 140)
        #expect(CardSizeKey.zero.applied(to: large) == .normal)
    }

    // What a US, a German, an Arabic and a Zhuyin keyboard type with these keys,
    // without ⌘ and with it.
    @Test(
        "a press of ⌘ alone stands for what its layout types with ⌘",
        arguments: [
            ("=", "=", CardSizeKey.equals), ("+", "+", CardSizeKey.plus), ("-", "-", CardSizeKey.minus),
            ("0", "0", CardSizeKey.zero), ("٠", "0", CardSizeKey.zero), ("ㄢ", "0", CardSizeKey.zero),
            ("ㄦ", "-", CardSizeKey.minus),
        ])
    func aPressOfCommandAlone(typed: String, typedWithCommand: String, key: CardSizeKey) {
        #expect(CardSizeKey(typed: typed, typedWithCommand: typedWithCommand, isShiftHeld: false) == key)
    }

    // What a US, a German and a French keyboard type with these keys and Shift,
    // and with ⌘ without Shift.
    @Test(
        "a press of ⌘ and Shift stands for what its layout types with Shift",
        arguments: [("+", "=", CardSizeKey.plus), ("=", "0", CardSizeKey.equals), ("0", "à", CardSizeKey.zero)])
    func aPressOfCommandAndShift(typed: String, typedWithCommand: String, key: CardSizeKey) {
        #expect(CardSizeKey(typed: typed, typedWithCommand: typedWithCommand, isShiftHeld: true) == key)
    }

    // A French key that types à with ⌘ too, a letter, what a dead key types, and
    // more than one character.
    @Test(
        "a press of ⌘ alone that types anything else stands for no key",
        arguments: [("à", "à"), ("a", "a"), ("", ""), ("==", "==")])
    func anyOtherPressOfCommandAlone(typed: String, typedWithCommand: String) {
        #expect(CardSizeKey(typed: typed, typedWithCommand: typedWithCommand, isShiftHeld: false) == nil)
    }

    // A US keyboard's Shift on its - and 0 keys, whose ⌘ alone would act.
    @Test(
        "a press of ⌘ and Shift that types anything else stands for no key",
        arguments: [("_", "-"), (")", "0")])
    func anyOtherPressOfCommandAndShift(typed: String, typedWithCommand: String) {
        #expect(CardSizeKey(typed: typed, typedWithCommand: typedWithCommand, isShiftHeld: true) == nil)
    }
}

/// Tests on the app's one size (ADR 0056): an older build's card sizes move
/// into it, and its windows grow with it, never past their screen.
struct AppSizeTests {
    // The visible frame of a 1440 by 900 point screen, less its 25-point menu
    // bar: a 13-inch MacBook Air's default.
    private static let smallScreen = WindowArea(width: 1440, height: 875)

    @Test(
        "an older build's review-panel card size becomes the app's size, once, and the Cards window's is dropped",
        .bug(id: 661))
    func anOlderBuildsCardSizeMovesOnce() {
        let first = CardSize.moved(from: KeptSizes(reviewPanel: 150, cardsWindow: 90))
        #expect(first.size.percent == 150)
        #expect(first.kept == KeptSizes(app: 150))

        // The next run reads the app's own, whatever an older build left.
        let next = CardSize.moved(from: KeptSizes(app: 120, reviewPanel: 150, cardsWindow: 90))
        #expect(next.size.percent == 120)
        #expect(next.kept == KeptSizes(app: 120))

        // Nothing kept, or nothing a size can be, is 100%, which keeps nothing.
        let none = CardSize.moved(from: KeptSizes())
        #expect(none.size == .normal)
        #expect(none.kept == KeptSizes())
        let unreadable = CardSize.moved(from: KeptSizes(reviewPanel: 85, cardsWindow: 150))
        #expect(unreadable.size == .normal)
        #expect(unreadable.kept == KeptSizes())
    }

    @Test("at 200%, no window passes the visible frame of a 1440 by 900 point screen", .bug(id: 661))
    func noWindowPassesASmallScreen() throws {
        let largest = try #require(CardSize.steps.last)
        for window in SizedWindow.allCases {
            let size = largest.windowSize(window.normal, within: Self.smallScreen)
            #expect(size.width <= Self.smallScreen.width, "\(window)")
            #expect(size.height <= Self.smallScreen.height, "\(window)")
        }
        // The review panel grows with the card, as `panelWidth` says.
        #expect(largest.windowSize(SizedWindow.reviewPanel.normal, within: Self.smallScreen).width == 800)
    }

    @Test("a window grows with the size where its screen leaves room", .bug(id: 661))
    func aWindowGrowsWithTheSize() throws {
        let large = WindowArea(width: 2560, height: 1415)
        let welcome = SizedWindow.welcomePage.normal
        #expect(CardSize.normal.windowSize(welcome, within: large) == welcome)
        #expect(
            try #require(CardSize(percent: 150)).windowSize(welcome, within: large)
                == WindowArea(width: 1098, height: 885))
        #expect(
            try #require(CardSize(percent: 80)).windowSize(welcome, within: large)
                == WindowArea(width: 585.6, height: 472))
    }

    @Test("the controls show a step larger from 130% up", .bug(id: 661))
    func theControlsStepUpOnce() {
        let stepUp = CardSize.steps.filter(\.controlsStepUp).map(\.percent)
        #expect(stepUp == Array(stride(from: 130, through: 200, by: 10)))
    }
}
