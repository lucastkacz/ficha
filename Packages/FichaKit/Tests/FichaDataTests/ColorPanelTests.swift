import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the system's color panel, which the formatting bar's Text Color
/// opens: it opens beside the Cards window, on its display, and closes once
/// an edit of a card's text ends (#643). Frames are in the screen's
/// coordinates, as AppKit's: the origin at the bottom left, y going up.
struct ColorPanelTests {
    let time = ManualTimeSource(now: Date(timeIntervalSince1970: 1_760_000_000))
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler
    /// The panel's size, about the system's own.
    let panel = CGSize(width: 230, height: 400)
    /// A second display's visible frame, to the right of a first one 1920
    /// points wide, and lower than it, under its menu bar.
    let display = CGRect(x: 1920, y: -200, width: 1920, height: 1055)

    init() throws {
        engine = try Engine(location: .inMemory, time: time)
    }

    @Test(
        "the color panel opens at the Cards window's trailing side, its top at the window's, while it fits there",
        .bug(id: 643))
    func opensAtTheTrailingSide() {
        let window = CGRect(x: 2120, y: 0, width: 800, height: 600)

        let frame = ColorPanel.frame(ofSize: panel, beside: window, in: display)

        #expect(frame == CGRect(x: 2920, y: 200, width: 230, height: 400))
        #expect(display.contains(frame))
    }

    @Test("the color panel opens at the Cards window's leading side while it fits only there", .bug(id: 643))
    func opensAtTheLeadingSide() {
        // 20 points at the trailing side, 1000 at the leading one.
        let window = CGRect(x: 2920, y: 0, width: 900, height: 600)

        let frame = ColorPanel.frame(ofSize: panel, beside: window, in: display)

        #expect(frame == CGRect(x: 2690, y: 200, width: 230, height: 400))
        #expect(display.contains(frame))
    }

    @Test("the color panel opens over the Cards window's trailing edge while it fits at neither side", .bug(id: 643))
    func opensOverTheTrailingEdge() {
        // 50 points at the leading side, 30 at the trailing one.
        let window = CGRect(x: 1970, y: 0, width: 1840, height: 600)

        let frame = ColorPanel.frame(ofSize: panel, beside: window, in: display)

        #expect(frame == CGRect(x: 3580, y: 200, width: 230, height: 400))
        #expect(display.contains(frame))
    }

    @Test("in a right-to-left layout, the color panel's trailing side is the window's left", .bug(id: 643))
    func opensAtTheLeftInARightToLeftLayout() {
        let window = CGRect(x: 2920, y: 0, width: 800, height: 600)

        let frame = ColorPanel.frame(ofSize: panel, beside: window, in: display, layoutIsRightToLeft: true)

        #expect(frame == CGRect(x: 2690, y: 200, width: 230, height: 400))
    }

    @Test(
        "in a right-to-left layout, the color panel opens over the window's left edge while it fits at neither side, inside the display",
        .bug(id: 643))
    func opensOverTheLeftEdgeInARightToLeftLayout() {
        // 50 points at the left, 30 at the right; then a window whose left
        // edge is past the display's.
        let window = CGRect(x: 1970, y: 0, width: 1840, height: 600)
        let pastTheEdge = CGRect(x: 1800, y: 0, width: 2000, height: 600)

        let frame = ColorPanel.frame(ofSize: panel, beside: window, in: display, layoutIsRightToLeft: true)
        let clamped = ColorPanel.frame(ofSize: panel, beside: pastTheEdge, in: display, layoutIsRightToLeft: true)

        #expect(frame == CGRect(x: 1970, y: 200, width: 230, height: 400))
        #expect(clamped == CGRect(x: 1920, y: 200, width: 230, height: 400))
    }

    @Test(
        "the color panel opens beside the window a sheet is on, and stays where it is while it's open already",
        .bug(id: 643))
    func opensBesideTheSheetsWindowAndStaysWhileOpen() {
        let cards = CGRect(x: 2120, y: 0, width: 800, height: 600)
        // The card form's sheet, inside the Cards window.
        let sheet = CGRect(x: 2220, y: 100, width: 600, height: 450)

        let fromTheWindow = ColorPanel.frameToOpen(
            ofSize: panel, isOpen: false, window: cards, sheetParent: nil, in: display)
        let fromTheSheet = ColorPanel.frameToOpen(
            ofSize: panel, isOpen: false, window: sheet, sheetParent: cards, in: display)
        let whileOpen = ColorPanel.frameToOpen(
            ofSize: panel, isOpen: true, window: cards, sheetParent: nil, in: display)

        #expect(fromTheWindow == CGRect(x: 2920, y: 200, width: 230, height: 400))
        #expect(fromTheSheet == CGRect(x: 2920, y: 200, width: 230, height: 400))
        #expect(whileOpen == nil)
    }

    @Test(
        "a color picked in the panel becomes sRGB's whole numbers, clamped to its range, a channel that's no number 0",
        .bug(id: 643))
    func aPickedColorBecomesWholeChannels() {
        let picked = Formatting.Color(sRGBRed: 0.2, green: 0.4, blue: 0.6, alpha: 1)
        let beyond = Formatting.Color(sRGBRed: 1.07, green: -0.03, blue: 0.5, alpha: 1)
        let noNumber = Formatting.Color(sRGBRed: .nan, green: 0.998, blue: 0.002, alpha: 0.5)

        #expect(picked == Formatting.Color(red: 51, green: 102, blue: 153))
        #expect(beyond == Formatting.Color(red: 255, green: 0, blue: 128))
        #expect(noNumber == Formatting.Color(red: 0, green: 254, blue: 1, alpha: 128))
    }

    @Test(
        "the color panel stays inside the display when the window's top is above it, or its bottom below it",
        .bug(id: 643))
    func staysInsideTheDisplayUpAndDown() {
        let high = CGRect(x: 2120, y: 300, width: 800, height: 1200)
        let low = CGRect(x: 2120, y: -500, width: 800, height: 500)

        let underTheTop = ColorPanel.frame(ofSize: panel, beside: high, in: display)
        let overTheBottom = ColorPanel.frame(ofSize: panel, beside: low, in: display)

        #expect(underTheTop == CGRect(x: 2920, y: 455, width: 230, height: 400))
        #expect(overTheBottom == CGRect(x: 2920, y: -200, width: 230, height: 400))
    }

    // The rule over generated cases, seeded so that a failure comes back:
    // whatever the window's frame on the display, and whichever the layout's
    // direction, a panel that fits the display opens inside it, beside the
    // window where it fits beside it.
    @Test(
        "the color panel always opens inside the display's visible frame, beside the window where it fits",
        .bug(id: 643))
    func alwaysOpensInsideTheDisplay() {
        var generator = SeededGenerator(seed: 643)
        for _ in 0..<2_000 {
            let display = CGRect(
                x: Double.random(in: -3000...3000, using: &generator),
                y: Double.random(in: -2000...2000, using: &generator),
                width: Double.random(in: 800...3000, using: &generator),
                height: Double.random(in: 600...2000, using: &generator))
            let panel = CGSize(
                width: Double.random(in: 150...min(400, display.width), using: &generator),
                height: Double.random(in: 200...min(600, display.height), using: &generator))
            // A window whose middle is on the display, as macOS keeps a
            // window on the display it's mostly on.
            let width = Double.random(in: 300...display.width * 1.2, using: &generator)
            let height = Double.random(in: 200...display.height * 1.2, using: &generator)
            let middle = CGPoint(
                x: Double.random(in: display.minX...display.maxX, using: &generator),
                y: Double.random(in: display.minY...display.maxY, using: &generator))
            let window = CGRect(x: middle.x - width / 2, y: middle.y - height / 2, width: width, height: height)
            let rightToLeft = Bool.random(using: &generator)

            let frame = ColorPanel.frame(
                ofSize: panel, beside: window, in: display, layoutIsRightToLeft: rightToLeft)

            #expect(frame.size == panel)
            #expect(
                frame.minX >= display.minX - 0.001 && frame.maxX <= display.maxX + 0.001
                    && frame.minY >= display.minY - 0.001 && frame.maxY <= display.maxY + 0.001,
                "\(frame) is outside \(display), for \(window)")
            let fitsRight = display.maxX - window.maxX >= panel.width
            let fitsLeft = window.minX - display.minX >= panel.width
            let fitsTrailing = rightToLeft ? fitsLeft : fitsRight
            let fitsLeading = rightToLeft ? fitsRight : fitsLeft
            if fitsTrailing {
                #expect(frame.minX == (rightToLeft ? window.minX - panel.width : window.maxX))
            } else if fitsLeading {
                #expect(frame.minX == (rightToLeft ? window.maxX : window.minX - panel.width))
            }
        }
    }

    @Test("the edits the color panel follows change at the editor's Save and Cancel", .bug(id: 643))
    func textEditsChangeAtSaveAndCancel() throws {
        let petricor = try newCard("petricor", in: engine)
        var window = openWindow()
        window.select([petricor.id])
        let before = window.textEdits

        window.startEditing()
        let editing = window.textEdits
        window.saveCard(try card(.word, front: "petricor", back: "El olor de la lluvia."))
        let saved = window.textEdits
        window.startEditing()
        let editingAgain = window.textEdits
        window.cancelEditing()
        let cancelled = window.textEdits

        #expect(window.failure == nil)
        #expect(editing != before)
        #expect(saved != editing)
        #expect(editingAgain != saved)
        #expect(cancelled != editingAgain)
    }

    @Test(
        "the edits the color panel follows change as the form adds a card, shows the card its front repeats or closes",
        .bug(id: 643))
    func textEditsChangeAtAddAndClose() throws {
        try newCard("petricor", in: engine)
        var window = openWindow()

        window.openNewCardForm()
        let opened = window.textEdits
        window.typeInForm(front: "serendipia", back: "Un hallazgo valioso por casualidad.")
        let typed = window.textEdits
        window.addCard()
        let added = window.textEdits
        window.typeInForm(front: "petricor")
        let repeating = window.textEdits
        window.showRepeatedCard()
        let shown = window.textEdits
        window.openNewCardForm()
        let reopened = window.textEdits
        window.closeCardForm()
        let closed = window.textEdits

        #expect(window.failure == nil)
        #expect(typed == opened)
        #expect(added != typed)
        #expect(repeating == added)
        #expect(shown != repeating)
        #expect(reopened != shown)
        #expect(closed != reopened)
    }

    /// Opens the Cards window and reads the cards, as the window does once
    /// it listens for the reasons to read them again.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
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
