import AppKit
import FichaCore
import SwiftUI

extension EnvironmentValues {
    /// The app's one size (ADR 0056), which every window's root sets as the
    /// app keeps it (`sizedAsTheApp(_:)`), and its text, rows, symbols and
    /// cards show at: 100% where no window set it, as in `make render`'s
    /// views drawn alone.
    @Entry var appSize = CardSize.normal
}

/// The styles of the user's text on a card.
enum CardTextStyle {
    /// A card's upper side: its largest.
    case title
    /// A front on a tile of the Cards window's grid, and the upper side of the
    /// card chosen in one of Ficha's decks, which the Cards window and the
    /// Welcome page's preview show before the deck comes in: a size
    /// below a card's, as the mock's `.one-card .front` is.
    case title3
    /// A card's lower side.
    case body

    /// The font at 100%. The body has none: a text with `.body` takes taller
    /// lines than one without a font in Arabic.
    fileprivate var normalFont: Font? {
        switch self {
        case .title: .title2.weight(.semibold)
        case .title3: .title3.weight(.semibold)
        case .body: nil
        }
    }

    /// The font at `size`, scaled from the size AppKit gives the style.
    fileprivate func font(at size: CardSize) -> Font {
        .system(size: pointSize(at: size), weight: weight)
    }

    /// The style's size at `size`, in points, scaled from the size AppKit
    /// gives it, which a side's formatting draws its sizes from
    /// (`FormattedSideText`).
    func pointSize(at size: CardSize) -> CGFloat {
        let style: NSFont.TextStyle =
            switch self {
            case .title: .title2
            case .title3: .title3
            case .body: .body
            }
        return size.scaled(NSFont.preferredFont(forTextStyle: style).pointSize)
    }

    /// The style's weight: semibold for an upper side, regular for a lower
    /// one.
    var weight: Font.Weight {
        self == .title || self == .title3 ? .semibold : .regular
    }
}

extension View {
    /// Draws the user's text on a card in `style` at the app's size: at 100% as
    /// the style's own font, whose lines a font of its size doesn't quite match,
    /// and at any other size as a font scaled from it, never as a scaled bitmap,
    /// so it stays sharp.
    func cardFont(_ style: CardTextStyle) -> some View {
        modifier(CardFont(style: style))
    }
}

private struct CardFont: ViewModifier {
    let style: CardTextStyle
    @Environment(\.appSize) private var appSize

    func body(content: Content) -> some View {
        content.font(appSize == .normal ? style.normalFont : style.font(at: appSize))
    }
}

extension Font {
    /// The font of the text style `style` at `size`, with `weight` and
    /// `design` when given: at 100% the style's own, whose lines a font of
    /// its size doesn't quite match, and at any other size a system font of
    /// the size AppKit gives the style, scaled, in the style's own weight
    /// unless given another, never a scaled bitmap, so it stays sharp (ADR
    /// 0056).
    static func scaled(
        _ style: Font.TextStyle, weight: Font.Weight? = nil, design: Font.Design? = nil, at size: CardSize
    ) -> Font {
        guard size != .normal else {
            return .system(style, design: design, weight: weight)
        }
        let points = size.scaled(NSFont.preferredFont(forTextStyle: style.appKitStyle).pointSize)
        return .system(size: points, weight: weight ?? style.weight, design: design)
    }
}

extension Font.TextStyle {
    /// The style as AppKit names it, whose size AppKit gives: Body for a
    /// style the Mac doesn't draw.
    fileprivate var appKitStyle: NSFont.TextStyle {
        let styles: [Font.TextStyle: NSFont.TextStyle] = [
            .largeTitle: .largeTitle, .title: .title1, .title2: .title2, .title3: .title3, .headline: .headline,
            .subheadline: .subheadline, .body: .body, .callout: .callout, .footnote: .footnote, .caption: .caption1,
            .caption2: .caption2,
        ]
        return styles[self] ?? .body
    }

    /// The style's own weight on the Mac: bold for the headline, as macOS
    /// draws it, and regular for every other.
    fileprivate var weight: Font.Weight {
        self == .headline ? .bold : .regular
    }
}

extension View {
    /// Draws text and symbols in the text style `style` at the app's size,
    /// with `weight` and `design` when given (`Font.scaled`). Every view of
    /// the app sets its font through this, or `scaledFont(size:weight:design:)`
    /// or `cardFont(_:)`, so it grows with the app (ADR 0056).
    func scaledFont(_ style: Font.TextStyle, weight: Font.Weight? = nil, design: Font.Design? = nil) -> some View {
        modifier(ScaledFont(style: .textStyle(style), weight: weight, design: design))
    }

    /// Draws text and symbols in a system font of `points` at 100%, with
    /// `weight` and `design` when given, scaled with the app's size.
    func scaledFont(size points: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> some View {
        modifier(ScaledFont(style: .points(points), weight: weight, design: design))
    }

    /// Draws text in the font of `marks` on a card's side in `style`, at the
    /// app's size, as a side's formatting draws its runs
    /// (`FormattedSideText`).
    func sideFont(_ marks: Formatting.Marks, style: CardTextStyle) -> some View {
        modifier(SideFont(marks: marks, style: style))
    }

    /// Draws the view at the app's size, `size`, as each window's root does
    /// (ADR 0056): its cards (`\.appSize`), its text with no font of its own
    /// in Body scaled, and its controls a step larger from 130% up
    /// (`CardSize.controlsStepUp`), as large as SwiftUI's controls get off
    /// visionOS. A sheet takes it from the window it's over.
    func sizedAsTheApp(_ size: CardSize) -> some View {
        modifier(RootFont(size: size))
            .controlSize(size.controlsStepUp ? .large : .regular)
            .environment(\.appSize, size)
    }
}

extension View {
    /// Frames the view at `width` and `height`, given at 100% and scaled with
    /// the app's size, as a length beside text is (ADR 0056): a sheet's
    /// width, a symbol's frame, an editor's height.
    func scaledFrame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        modifier(FixedScaledFrame(width: width, height: height, alignment: alignment))
    }

    /// Frames the view within lengths given at 100% and scaled with the
    /// app's size, as a row's least height or a text's widest is (ADR 0056):
    /// `.infinity` stays as it is.
    func scaledFrame(
        minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil,
        maxHeight: CGFloat? = nil, alignment: Alignment = .center
    ) -> some View {
        modifier(
            FlexibleScaledFrame(
                minWidth: minWidth, idealWidth: idealWidth, maxWidth: maxWidth, minHeight: minHeight,
                maxHeight: maxHeight, alignment: alignment))
    }
}

extension View {
    /// Shows the view's controls small, as a bar of small buttons does,
    /// below 130%, and at the regular size from there, a step up with the
    /// rest of the app's controls (`CardSize.controlsStepUp`).
    func smallControlsAtTheAppSize() -> some View {
        modifier(SmallControls())
    }
}

/// Controls small below 130%, and regular from there.
private struct SmallControls: ViewModifier {
    @Environment(\.appSize) private var appSize

    func body(content: Content) -> some View {
        content.controlSize(appSize.controlsStepUp ? .regular : .small)
    }
}

/// A frame of a fixed width and height, given at 100%, at the app's size.
private struct FixedScaledFrame: ViewModifier {
    let width: CGFloat?
    let height: CGFloat?
    let alignment: Alignment
    @Environment(\.appSize) private var appSize

    func body(content: Content) -> some View {
        content.frame(width: appSize.scaledLength(width), height: appSize.scaledLength(height), alignment: alignment)
    }
}

/// A flexible frame, its lengths given at 100%, at the app's size.
private struct FlexibleScaledFrame: ViewModifier {
    let minWidth: CGFloat?
    let idealWidth: CGFloat?
    let maxWidth: CGFloat?
    let minHeight: CGFloat?
    let maxHeight: CGFloat?
    let alignment: Alignment
    @Environment(\.appSize) private var appSize

    func body(content: Content) -> some View {
        content.frame(
            minWidth: appSize.scaledLength(minWidth), idealWidth: appSize.scaledLength(idealWidth),
            maxWidth: appSize.scaledLength(maxWidth), minHeight: appSize.scaledLength(minHeight),
            maxHeight: appSize.scaledLength(maxHeight), alignment: alignment)
    }
}

extension CardSize {
    /// `length`, in points, at this size, or nil for none.
    fileprivate func scaledLength(_ length: CGFloat?) -> CGFloat? {
        length.map { CGFloat(scaled(Double($0))) }
    }
}

extension SizedWindow {
    /// The window's size at `size`, grown with it but never past the visible
    /// frame of `screen` (`SizedWindow.size(at:within:)`), or grown alone
    /// with no screen to fit.
    func size(at size: CardSize, on screen: NSScreen?) -> CGSize {
        let visible = screen.map { WindowArea(width: $0.visibleFrame.width, height: $0.visibleFrame.height) }
        let area = self.size(at: size, within: visible ?? WindowArea(width: .infinity, height: .infinity))
        return CGSize(width: area.width, height: area.height)
    }

    /// The largest size up to `size` at which the window fits the visible
    /// frame of `screen` whole (`CardSize.largestFitting(_:within:)`), or
    /// `size` with no screen to fit.
    func largestSize(upTo size: CardSize, on screen: NSScreen?) -> CardSize {
        guard let screen else { return size }
        return size.largestFitting(
            normal, within: WindowArea(width: screen.visibleFrame.width, height: screen.visibleFrame.height))
    }
}

extension View {
    /// Frames the view at `window`'s size at the app's size, within the
    /// visible frame of the screen in front (ADR 0056), as Diagnostics and
    /// Photo credits are: what doesn't fit, scrolls.
    func frame(of window: SizedWindow) -> some View {
        modifier(WindowFrame(window: window))
    }
}

/// A window's frame at the app's size, within the screen in front,
/// `NSScreen.main`, the key window's. The view sizes its window before the
/// window shows, and so before it has a screen of its own to read. Both open
/// from Settings, the key window as they do: Photo credits is a sheet over
/// it, on its screen, and Diagnostics a window `AppWindow.show()` centers,
/// which on a Mac with more than one screen may show on another screen than
/// Settings', at the size it took within Settings' screen, scrolling what
/// doesn't fit.
private struct WindowFrame: ViewModifier {
    let window: SizedWindow
    @Environment(\.appSize) private var appSize

    func body(content: Content) -> some View {
        let size = window.size(at: appSize, on: NSScreen.main)
        content.frame(width: size.width, height: size.height)
    }
}

/// A font at the app's size: a text style's, or one of a number of points.
private struct ScaledFont: ViewModifier {
    enum Style {
        case textStyle(Font.TextStyle)
        case points(CGFloat)
    }

    let style: Style
    let weight: Font.Weight?
    let design: Font.Design?
    @Environment(\.appSize) private var appSize

    func body(content: Content) -> some View {
        switch style {
        case .textStyle(let textStyle):
            content.font(.scaled(textStyle, weight: weight, design: design, at: appSize))
        case .points(let points):
            content.font(.system(size: appSize.scaled(points), weight: weight, design: design))
        }
    }
}

/// The font of a side's formatting marks, at the app's size.
private struct SideFont: ViewModifier {
    let marks: Formatting.Marks
    let style: CardTextStyle
    @Environment(\.appSize) private var appSize

    func body(content: Content) -> some View {
        content.font(marks.swiftUIFont(bodySize: style.pointSize(at: appSize), weight: style.weight))
    }
}

/// A window root's font: Body at `size`, or none at 100%, where text with no
/// font draws as Body, since a text with `.body` takes taller lines than one
/// without a font in Arabic.
private struct RootFont: ViewModifier {
    let size: CardSize

    func body(content: Content) -> some View {
        content.font(size == .normal ? nil : Font.scaled(.body, at: size))
    }
}

/// The keys that change the app's size, ⌘+, ⌘=, ⌘− and ⌘0, in any of the
/// app's windows (ADR 0056): a monitor of the app's own key presses, Apple's
/// documented way to see them before any window does, so they need no
/// window's shortcuts, whose matching moves a shortcut to another key on some
/// layouts. A press that stands for one of the keys (`cardSizeKey`) changes
/// the size `model` keeps (`AppSize.press(_:)`), which every open window
/// shows at once, and goes no further, at a limit too, where the size stays;
/// in the review panel it counts as Lucas touching it
/// (`ReviewPanelWindow.sizeKeyPressed()`). Any other press passes on.
enum SizeKeys {
    /// Starts watching the app's key presses for the keys, for as long as
    /// the app runs: what it returns is the monitor, which the app keeps.
    static func start(model: AppModel) -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // A local monitor sees the events the app is about to send from
            // `NSApplication.sendEvent(_:)` (Apple's "Monitoring Events", in
            // the Cocoa Event Handling Guide), which the app's event loop
            // calls on the main thread; the SDK doesn't mark the handler
            // `@MainActor`, so this says it.
            let handled = MainActor.assumeIsolated { handle(event, model: model) }
            return handled ? nil : event
        }
    }

    /// What the app does with `event`, a key press in one of its windows: a
    /// press of one of the keys changes the size `model` keeps, and says it
    /// took the press; any other, or one in no window of the app's, it leaves
    /// alone. The monitor calls it, and so does `make render` as it presses a
    /// key.
    static func handle(_ event: NSEvent, model: AppModel) -> Bool {
        guard let key = event.cardSizeKey,
            let window = event.window ?? NSApplication.shared.window(withWindowNumber: event.windowNumber)
        else {
            return false
        }
        model.appSize.press(key)
        (window as? ReviewPanelWindow)?.sizeKeyPressed()
        return true
    }
}

extension NSEvent {
    /// The key that changes the app's size this key press stands for
    /// (`CardSizeKey`), held with ⌘ alone or with ⌘ and Shift, however its
    /// layout types it, or nil when it stands for none.
    nonisolated var cardSizeKey: CardSizeKey? {
        guard type == .keyDown else { return nil }
        let modifiers = modifierFlags.intersection([.shift, .control, .option, .command])
        guard modifiers == .command || modifiers == [.command, .shift],
            let typed = charactersIgnoringModifiers,
            let typedWithCommand = characters(byApplyingModifiers: .command)
        else {
            return nil
        }
        return CardSizeKey(
            typed: typed, typedWithCommand: typedWithCommand, isShiftHeld: modifiers.contains(.shift))
    }

    /// This key press as one of a key that types `key`, with `modifierFlags`
    /// held.
    func asPress(of key: String, modifierFlags: NSEvent.ModifierFlags) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown, location: locationInWindow, modifierFlags: modifierFlags, timestamp: timestamp,
            windowNumber: windowNumber, context: nil, characters: key, charactersIgnoringModifiers: key,
            isARepeat: isARepeat, keyCode: keyCode)
    }
}
