import FichaCore
import SwiftUI

// A side's formatting (ADR 0052) as SwiftUI draws it: FichaCore keeps it as
// `Formatting`, on Foundation alone, and FichaData turns it into the text the
// card form and the editor edit (`EditedText`) and reads that back. The app
// turns its marks into fonts and colors, as the editor's formatting
// definition shows them (`FichaTextFormatting`) and as it draws a card
// (`FormattedSideText`). All of it is here, so the two ways stay one.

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
    /// smaller, so the three grow with the card size as Body does, in the
    /// system's design the marks name. Off the main actor too, for the
    /// editor's formatting definition.
    nonisolated func swiftUIFont(bodySize: CGFloat, weight: Font.Weight) -> Font {
        let font = Font.system(size: bodySize * size.scale, weight: isBold ? .bold : weight, design: self.font.design)
        return isItalic ? font.italic() : font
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
}

extension Formatting.Color {
    /// The color as SwiftUI draws it, in sRGB, off the main actor too, for
    /// the editor's formatting definition.
    nonisolated var swiftUIColor: SwiftUI.Color {
        SwiftUI.Color(
            .sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255,
            opacity: Double(alpha) / 255)
    }

    /// The color `resolved` is, in sRGB, each channel to the nearest whole
    /// number, and clamped to sRGB's range, which a color from the system's
    /// color panel can go beyond.
    init(_ resolved: SwiftUI.Color.Resolved) {
        func channel(_ value: Float) -> UInt8 {
            UInt8((min(max(Double(value), 0), 1) * 255).rounded())
        }
        self.init(
            red: channel(resolved.red), green: channel(resolved.green), blue: channel(resolved.blue),
            alpha: channel(resolved.opacity))
    }
}
