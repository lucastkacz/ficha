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

    // 632 pt is the panel's tallest on Lucas's laptop, two thirds of its
    // screen's visible height (#215), where a picture is 210.67 pt tall at
    // 100% and 379.2 pt at 180%.
    private static let laptopTallest = 632.0
    private static let laptopFloor = CardSize.normal.imageHeightLimit(panelTallest: laptopTallest)

    @Test(
        "in the review panel, a picture is what the size asks while its whole card fits, and gives way to the text when it doesn't",
        .bug(id: 673))
    func aPictureGivesWayToTheText() throws {
        let size180 = try #require(CardSize(percent: 180))
        let asked = size180.imageHeightLimit(panelTallest: Self.laptopTallest)
        #expect(abs(asked - 379.2) < 1e-9)

        // A card whose rest takes 200 pt fits with its picture at 379.2 pt.
        #expect(size180.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 200, pictures: 1) == asked)
        // One whose rest takes 312 pt leaves its picture 320 pt.
        #expect(size180.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 312, pictures: 1) == 320)
        // One whose rest takes 500 pt leaves 132 pt: its picture stops at its
        // height at 100%, and the card scrolls.
        #expect(
            size180.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 500, pictures: 1) == Self.laptopFloor)
        // A card with no picture has none to give way: what the size asks.
        #expect(size180.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 900, pictures: 0) == asked)
        // The room is whole points, so a picture never takes a hair past it.
        #expect(size180.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 311.4, pictures: 1) == 320)
    }

    @Test(
        "two pictures share the room the rest of the card leaves, half each, down to their height at 100%",
        .bug(id: 673))
    func twoPicturesShareTheRoom() throws {
        let size180 = try #require(CardSize(percent: 180))

        // 632 − 132 leaves 500 pt: 250 pt each.
        #expect(size180.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 132, pictures: 2) == 250)
        // 632 − 232 leaves 400 pt: 200 pt each would be under 210.67 pt.
        #expect(
            size180.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 232, pictures: 2) == Self.laptopFloor)
        // With room for both at what the size asks, both are.
        let large = 1_400.0
        #expect(
            size180.imageHeight(panelTallest: large, restOfCard: 300, pictures: 2)
                == size180.imageHeightLimit(panelTallest: large))
    }

    @Test(
        "under 100%, and at 100%, a picture is what the size asks, even on a card that doesn't fit", .bug(id: 673),
        arguments: [80, 90, 100])
    func underNormalAPictureIsWhatTheSizeAsks(percent: Int) throws {
        let size = try #require(CardSize(percent: percent))
        #expect(
            size.imageHeight(panelTallest: Self.laptopTallest, restOfCard: 600, pictures: 1)
                == size.imageHeightLimit(panelTallest: Self.laptopTallest))
    }

    @Test("with no tallest, as `make render`'s window, a picture is what the size asks", .bug(id: 673))
    func withNoTallestAPictureIsWhatTheSizeAsks() throws {
        let largest = try #require(CardSize(percent: 200))
        #expect(largest.imageHeight(panelTallest: .infinity, restOfCard: 900, pictures: 1) == 560)
    }

    // Generated cases, seeded so a failure reproduces: every size, panel's
    // tallest, rest of the card and count of pictures.
    @Test(
        "a picture never shows past what the size asks, nor under its height at 100% from 100% up, and lets its whole card fit whenever it shows above that height",
        .bug(id: 673))
    func thePicturesRuleOverGeneratedCases() {
        var generator = SeededGenerator(seed: 673)
        for _ in 0..<2_000 {
            let size = CardSize.steps[Int.random(in: 0..<CardSize.steps.count, using: &generator)]
            let tallest = Double.random(in: 200...1_400, using: &generator).rounded()
            let rest = Double.random(in: 0...1_400, using: &generator).rounded()
            let pictures = Int.random(in: 1...2, using: &generator)
            let height = size.imageHeight(panelTallest: tallest, restOfCard: rest, pictures: pictures)
            let asked = size.imageHeightLimit(panelTallest: tallest)
            let floor = CardSize.normal.imageHeightLimit(panelTallest: tallest)
            let label = "\(size.percent)% in \(tallest) pt, rest \(rest) pt, \(pictures) pictures: \(height) pt"

            #expect(height <= asked, "\(label)")
            if size.percent >= 100 {
                #expect(height >= floor, "\(label)")
            } else {
                #expect(height == asked, "\(label)")
            }
            if height > floor {
                #expect(rest + Double(pictures) * height <= tallest + 1e-9, "\(label)")
            }
            if rest + Double(pictures) * asked <= tallest - 1e-9 {
                #expect(height == asked, "\(label)")
            }
        }
    }

    @Test(
        "an image takes less of the width it's offered below 100%, and all of it from 100% up",
        arguments: [(80, 288.0), (90, 324), (100, 360), (150, 360), (200, 360)])
    func anImagesWidthLimit(percent: Int, width: Double) throws {
        #expect(try #require(CardSize(percent: percent)).imageWidthLimit(offered: 360) == width)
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
    @Test("⌘+ and ⌘= make the app larger, ⌘− smaller, and ⌘0 returns it to normal")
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

/// Tests on the app's one size (ADR 0056): the review panel's card size an
/// older build kept moves into it, and its windows grow with it, as far as
/// their screen lets them. The Cards window's an older build kept goes:
/// `KeptSizes` has no place for it, so no size can come from it.
struct AppSizeTests {
    // The visible frame of a 1440 by 900 point screen, less its 25-point menu
    // bar: a 13-inch MacBook Air's default.
    private static let smallScreen = WindowArea(width: 1440, height: 875)

    @Test(
        "an older build's review-panel card size becomes the app's size, once, and the app's own, once kept, alone says it, even when it can't be read",
        .bug(id: 661))
    func anOlderBuildsCardSizeMovesOnce() {
        let first = CardSize.moved(from: KeptSizes(reviewPanel: 150))
        #expect(first.size.percent == 150)
        #expect(first.kept == KeptSizes(app: 150))

        // The next run reads the app's own, whatever an older build left.
        let next = CardSize.moved(from: KeptSizes(app: 120, reviewPanel: 150))
        #expect(next.size.percent == 120)
        #expect(next.kept == KeptSizes(app: 120))

        // Nothing kept, or nothing a size can be, is 100%, which keeps nothing.
        let none = CardSize.moved(from: KeptSizes())
        #expect(none.size == .normal)
        #expect(none.kept == KeptSizes())
        let unreadable = CardSize.moved(from: KeptSizes(reviewPanel: 85))
        #expect(unreadable.size == .normal)
        #expect(unreadable.kept == KeptSizes())

        // The app's own, kept but unreadable, is 100%: an older build's
        // card size doesn't come back.
        let unreadableApp = CardSize.moved(from: KeptSizes(keepsApp: true, reviewPanel: 150))
        #expect(unreadableApp.size == .normal)
        #expect(unreadableApp.kept == KeptSizes())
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

    @Test(
        "the Welcome page shows at the largest size up to the app's that fits its screen, and at 80% on one too small",
        .bug(id: 661))
    func theWelcomePageFitsItsScreen() throws {
        let welcome = SizedWindow.welcomePage.normal
        let largest = try #require(CardSize.steps.last)
        // 732 by 590 at 140% is 1024.8 by 826, within 875 points; at 150% it's
        // 885 points tall.
        #expect(largest.largestFitting(welcome, within: Self.smallScreen).percent == 140)
        #expect(CardSize.normal.largestFitting(welcome, within: Self.smallScreen) == .normal)
        #expect(largest.largestFitting(welcome, within: WindowArea(width: 500, height: 400)).percent == 80)
    }
}

/// SplitMix64: numbers that look random, the same for the same seed in
/// every run.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}
