import Foundation

/// How a side's text looks (ADR 0052, #619): its blocks, each a paragraph of
/// runs or a list of items, each item runs, where a run is text with its
/// marks, bold, italics, a color, a font and a size. A line break inside a
/// paragraph or an item is a `\n` in a run's text. A side keeps it as HTML,
/// beside its plain text, which `init(html:)` reads and `html` writes.
public struct Formatting: Sendable, Equatable {
    public let blocks: [Block]

    public init(blocks: [Block]) {
        self.blocks = blocks
    }

    /// The formatting `html` holds: `b` and `strong` bold, `i` and `em`
    /// italics, a `style`'s color, font family and font size, `ul`, `ol`
    /// and `li` lists, and `br` a line break; every other tag or attribute
    /// becomes its text as `plainText(fromHTML:)` reads it, so its plain
    /// text is that of `html`. Adjacent runs with the same marks are one.
    public init(html: String) {
        // Stub until #619's build: reads nothing.
        blocks = []
    }

    /// Its canonical HTML, which `init(html:)` reads back as the same
    /// formatting: a run with a color, a font or a size in a `<span
    /// style="…">`, its properties in the order color, font-family and
    /// font-size, each as `name: value` separated by `; `, inside it `<b>`,
    /// inside that `<i>`, then the text with `&`, `<` and `>` escaped, and
    /// a line break as `<br>`; lists as `<ul><li>…</li></ul>` or `<ol>…`.
    public var html: String {
        // Stub until #619's build: writes nothing.
        ""
    }

    /// Its plain text, as `plainText(fromHTML:)` reads its HTML: each item
    /// of a list a line, with no bullet.
    public var plainText: String {
        // Stub until #619's build.
        ""
    }

    /// Whether any run has a mark or any block is a list: a side without
    /// formatting keeps no HTML, only its text.
    public var hasFormatting: Bool {
        // Stub until #619's build.
        false
    }

    /// A paragraph of runs, or a list of items, each its runs.
    public enum Block: Sendable, Equatable {
        case paragraph([Run])
        case list(ListStyle, items: [[Run]])
    }

    /// A list's kind: bulleted, `ul`, or numbered, `ol`.
    public enum ListStyle: Sendable, Equatable {
        case bulleted
        case numbered
    }

    /// Text with the marks it has, a `\n` in it a line break.
    public struct Run: Sendable, Equatable {
        public let text: String
        public let marks: Marks

        public init(_ text: String, marks: Marks = Marks()) {
            self.text = text
            self.marks = marks
        }
    }

    /// A run's marks: none by default, with the system's font at the body's
    /// size.
    public struct Marks: Sendable, Equatable {
        public let isBold: Bool
        public let isItalic: Bool
        public let color: Color?
        public let font: FontDesign
        public let size: TextSize

        public init(
            isBold: Bool = false, isItalic: Bool = false, color: Color? = nil, font: FontDesign = .system,
            size: TextSize = .body
        ) {
            self.isBold = isBold
            self.isItalic = isItalic
            self.color = color
            self.font = font
            self.size = size
        }
    }

    /// One of the four fonts, the system's own designs, as HTML's
    /// `font-family` names them: `system-ui`, by default, `serif`,
    /// `ui-rounded` and `monospace`.
    public enum FontDesign: Sendable, Equatable, CaseIterable {
        case system
        case serif
        case rounded
        case monospaced
    }

    /// One of the three sizes, as HTML's `font-size` names them: `large`,
    /// `medium`, by default, and `small`.
    public enum TextSize: Sendable, Equatable, CaseIterable {
        case title
        case body
        case small
    }

    /// A run's color, in sRGB, 0 to 255 for each channel, its alpha too.
    public struct Color: Sendable, Hashable {
        public let red: UInt8
        public let green: UInt8
        public let blue: UInt8
        public let alpha: UInt8

        public init(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8 = 255) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }

        /// The card's background in dark mode, which a color reads on at
        /// night: macOS's dark window background, `#1e1e1e` (provisional,
        /// #621 draws it).
        public static let darkCard = Color(red: 0x1E, green: 0x1E, blue: 0x1E)

        /// The color as it shows in dark mode: the same hue and saturation,
        /// lighter, raising its HSL lightness until its contrast ratio with
        /// `darkCard` is 4.5:1 or more, by WCAG 2's formula; a color that
        /// already reads at 4.5:1 or more stays as it is.
        public var nightVariant: Color {
            // Stub until #619's build: no color changes.
            self
        }
    }
}
