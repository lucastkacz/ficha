import AppKit
import FichaCore
import SwiftUI

// A side's formatting (ADR 0052) as SwiftUI draws it: FichaCore keeps it as
// `Formatting`, on Foundation alone, and FichaData turns it into the text the
// card form and the editor edit (`EditedText`) and reads that back. The app
// turns its marks into fonts and colors, as the editor's formatting
// definition shows them (`FichaTextFormatting`) and as it draws a card
// (`FormattedSideText`), and into AppKit's fonts, which the render tool
// measures a card's text in, and its colors into the color well's and back
// (`TextColorWell`). All of it is here, so the ways stay one.

extension Formatting.Marks {
    /// These marks with what's given in place of theirs.
    func changing(
        isBold: Bool? = nil, isItalic: Bool? = nil, font: Formatting.FontDesign? = nil,
        size: Formatting.TextSize? = nil
    ) -> Formatting.Marks {
        Formatting.Marks(
            isBold: isBold ?? self.isBold, isItalic: isItalic ?? self.isItalic, color: color, font: font ?? self.font,
            size: size ?? self.size)
    }

    /// These marks with `color`, or no color when it's nil.
    func changing(color: Formatting.Color?) -> Formatting.Marks {
        Formatting.Marks(isBold: isBold, isItalic: isItalic, color: color, font: font, size: size)
    }

    /// The font these marks draw with on a text whose Body is `bodySize`
    /// points, at `weight` when it isn't bold: Title larger and Small
    /// smaller, so the three grow with the app's size as Body does, in the
    /// system's design the marks name. Off the main actor too, for the
    /// editor's formatting definition.
    nonisolated func swiftUIFont(bodySize: CGFloat, weight: Font.Weight) -> Font {
        let font = Font.system(size: bodySize * size.scale, weight: isBold ? .bold : weight, design: self.font.design)
        return isItalic ? font.italic() : font
    }

    /// The same font as `swiftUIFont(bodySize:weight:)`'s, as AppKit has it,
    /// which `make render` measures a side's text in, to choose the card of
    /// one of Ficha's decks that draws tallest (`tallestCard(in:)` in
    /// `scripts/render`, #644).
    func nsFont(bodySize: CGFloat, weight: NSFont.Weight) -> NSFont {
        let plain = NSFont.systemFont(ofSize: bodySize * size.scale, weight: isBold ? .bold : weight)
        var descriptor = plain.fontDescriptor.withDesign(font.systemDesign) ?? plain.fontDescriptor
        if isItalic {
            descriptor = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.italic))
        }
        return NSFont(descriptor: descriptor, size: 0) ?? plain
    }
}

extension Formatting.TextSize {
    /// How many times Body's size this size is: Title's and Small's are our
    /// own (provisional), with the steps between the system's Title 2, Body
    /// and Subheadline.
    fileprivate nonisolated var scale: CGFloat {
        switch self {
        case .title: 1.3
        case .body: 1
        case .small: 0.85
        }
    }
}

extension Formatting.FontDesign {
    /// SwiftUI's design of the system's font this one is.
    fileprivate nonisolated var design: Font.Design {
        switch self {
        case .system: .default
        case .serif: .serif
        case .rounded: .rounded
        case .monospaced: .monospaced
        }
    }

    /// AppKit's design of the system's font this one is, as `design` is
    /// SwiftUI's.
    fileprivate var systemDesign: NSFontDescriptor.SystemDesign {
        switch self {
        case .system: .default
        case .serif: .serif
        case .rounded: .rounded
        case .monospaced: .monospaced
        }
    }
}

extension Formatting.Color {
    /// The color as SwiftUI draws it, in sRGB, off the main actor too, for
    /// the editor's formatting definition.
    nonisolated var swiftUIColor: SwiftUI.Color {
        SwiftUI.Color(
            .sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255,
            opacity: Double(alpha) / 255)
    }

    /// The color as the formatting bar's color well shows it, in sRGB.
    var nsColor: NSColor {
        NSColor(
            srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255,
            alpha: CGFloat(alpha) / 255)
    }

    /// The color `color` is, picked in the system's color panel, as
    /// `init(sRGBRed:green:blue:alpha:)` takes its sRGB channels; or nil for
    /// a color with no sRGB equivalent, such as a pattern.
    init?(_ color: NSColor) {
        guard let sRGB = color.usingColorSpace(.sRGB) else { return nil }
        self.init(
            sRGBRed: Double(sRGB.redComponent), green: Double(sRGB.greenComponent),
            blue: Double(sRGB.blueComponent), alpha: Double(sRGB.alphaComponent))
    }
}
