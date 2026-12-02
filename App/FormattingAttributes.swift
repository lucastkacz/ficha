import FichaCore
import SwiftUI

// A side's formatting (ADR 0052) as SwiftUI's attributes: FichaCore keeps it
// as `Formatting`, on Foundation alone, and the app turns it into the
// `AttributedString` the card form and the editor edit (`FormattedTextEditor`),
// reads that back, and turns it into fonts and colors as it draws a card
// (`FormattedSideText`). All of it is here, so the two ways stay one.
//
// The text the user edits keeps Ficha's marks in an attribute of its own,
// `FichaMarksAttribute`, which the reading back takes alone, beside the font
// and the color it shows with, which follow the marks. A `TextEditor` has no
// lists of its own, so a list's item is a line that starts with its marker,
// "• ", or its number and a period, "1. ", which the conversion writes, its
// characters carrying `FichaListItemAttribute`, and reads back without the
// marker: a line that starts so without the attribute, as a card's plain text
// can, is text, and a line with the attribute but no marker goes on with the
// item above it, as a line break in it. Reading back the text built from a
// formatting the user didn't touch gives that formatting.

/// The marks of a run of the text the user edits, Ficha's own, which a run
/// without it has none of.
nonisolated enum FichaMarksAttribute: CodableAttributedStringKey {
    typealias Value = Formatting.Marks
    static let name = "com.lucastkacz.ficha.marks"
}

/// The list a line of the text the user edits is an item of.
nonisolated struct FichaListItem: Hashable, Codable, Sendable {
    let style: Formatting.ListStyle
    /// Which of the side's lists, so that two lists of the same style, one
    /// after the other, stay two.
    let list: Int
}

/// The list a character of the text the user edits is in, on each of its
/// item's characters, its marker's and the line break before it included.
nonisolated enum FichaListItemAttribute: CodableAttributedStringKey {
    typealias Value = FichaListItem
    static let name = "com.lucastkacz.ficha.listItem"
}

/// The text of a card's side as the card form and the editor edit it, an
/// `AttributedString`, made from a side's formatting and read back as one.
enum EditedText {
    /// The size of the editor's text at Body, in points, as the card form's
    /// fields had it.
    static let bodySize: CGFloat = 13

    /// What the reading of an edited text gives: the side's plain text, as
    /// the state takes it, and its formatting, or nil when it has none.
    struct Reading: Equatable {
        let text: String
        let formatting: Formatting?
    }

    /// The text the user edits for a side whose text is `text`, with its
    /// `formatting`, or `text` alone when it has none.
    static func attributedString(of formatting: Formatting?, text: String) -> AttributedString {
        guard let formatting else {
            return AttributedString(text)
        }
        var edited = AttributedString()
        var lists = 0
        for (place, block) in formatting.blocks.enumerated() {
            if place > 0 {
                edited.append(AttributedString("\n"))
            }
            switch block {
            case .paragraph(let runs):
                for run in runs {
                    edited.append(AttributedString(run.text, attributes: attributes(of: run.marks)))
                }
            case .list(let style, let items):
                let item = FichaListItem(style: style, list: lists)
                lists += 1
                let itemAttributes = attributes(of: Formatting.Marks(), in: item)
                for (number, runs) in items.enumerated() {
                    if number > 0 {
                        edited.append(AttributedString("\n", attributes: itemAttributes))
                    }
                    edited.append(AttributedString(marker(of: style, number: number + 1), attributes: itemAttributes))
                    for run in runs {
                        edited.append(AttributedString(run.text, attributes: attributes(of: run.marks, in: item)))
                    }
                }
            }
        }
        return edited
    }

    /// The side's plain text and formatting `edited` holds: its lines, each
    /// a paragraph's or a list's item's, as the comment at the top of this
    /// file says, with each run's marks. Its formatting is nil when it has
    /// no mark and no list, and then its text is `edited`'s characters, as
    /// the user typed them; else it's the formatting's plain text, so that
    /// the side's text is always its formatting's.
    static func read(_ edited: AttributedString) -> Reading {
        var blocks: [Formatting.Block] = []
        // The paragraph being read, or the list and its items so far.
        var paragraph: [Formatting.Run]?
        var list: FichaListItem?
        var items: [[Formatting.Run]] = []
        func endBlock() {
            if let runs = paragraph {
                blocks.append(.paragraph(runs))
            }
            if let list {
                blocks.append(.list(list.style, items: items))
            }
            paragraph = nil
            list = nil
            items = []
        }
        for line in Self.lines(of: edited) {
            let lineRuns = Self.runs(of: Array(line.characters.dropFirst(line.markerLength)))
            if let item = line.item, line.markerLength > 0 {
                if list != item {
                    endBlock()
                    list = item
                }
                items.append(lineRuns)
            } else if line.item != nil, line.item == list, let lineBreak = line.lineBreakBefore, !items.isEmpty {
                // A line break in the item above.
                items[items.count - 1] += [lineBreak] + lineRuns
            } else if let runs = paragraph, let lineBreak = line.lineBreakBefore {
                paragraph = runs + [lineBreak] + lineRuns
            } else {
                endBlock()
                paragraph = lineRuns
            }
        }
        endBlock()
        let formatting = Formatting(blocks: blocks)
        guard formatting.hasFormatting else {
            return Reading(text: String(edited.characters), formatting: nil)
        }
        return Reading(text: formatting.plainText, formatting: formatting)
    }

    /// The attributes of a run with `marks`, in a list's `item` or none:
    /// the marks, unless they're none, and the font and the color they show
    /// with in the editor.
    static func attributes(of marks: Formatting.Marks, in item: FichaListItem? = nil) -> AttributeContainer {
        var container = AttributeContainer()
        setMarks(marks, in: &container)
        container[FichaListItemAttribute.self] = item
        return container
    }

    /// Sets `marks` in `container`, with the font and the color they show
    /// with in the editor, or takes them out when they're none, for the
    /// editor's own font and color.
    static func setMarks(_ marks: Formatting.Marks, in container: inout AttributeContainer) {
        let hasMarks = marks != Formatting.Marks()
        container[FichaMarksAttribute.self] = hasMarks ? marks : nil
        container[AttributeScopes.SwiftUIAttributes.FontAttribute.self] =
            hasMarks ? marks.swiftUIFont(bodySize: bodySize, weight: .regular) : nil
        container[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] = marks.color?.swiftUIColor
    }

    /// The marker the editor writes at the start of a list's item: a
    /// bullet, or the item's `number`, each with a space after it.
    static func marker(of style: Formatting.ListStyle, number: Int) -> String {
        switch style {
        case .bulleted: "• "
        case .numbered: "\(number). "
        }
    }

    /// A character of the text the user edits, a Unicode scalar, with its
    /// marks and the list it's in.
    struct EditedCharacter: Equatable {
        let scalar: Unicode.Scalar
        let marks: Formatting.Marks
        let item: FichaListItem?
    }

    /// A line of the text the user edits.
    struct Line {
        /// Where it starts, in Unicode scalars from the text's start.
        let start: Int
        /// Its characters, without the line break after it.
        let characters: [EditedCharacter]
        /// The line break before it, as a run with its marks, or nil for the
        /// first line.
        let lineBreakBefore: Formatting.Run?
        /// The list its first character is in, or nil when it's in none or
        /// the line is empty.
        var item: FichaListItem? {
            characters.first?.item
        }
        /// How many of its characters are the marker of its list's item
        /// (`marker(of:number:)`): a bullet or a number, then a period, and
        /// the space after it, if it's there; 0 when it has no list, or
        /// doesn't start with the marker of its list's style.
        var markerLength: Int {
            guard let item else {
                return 0
            }
            let scalars = characters.map(\.scalar)
            var length = 0
            switch item.style {
            case .bulleted:
                guard scalars.first == "•" else {
                    return 0
                }
                length = 1
            case .numbered:
                let digits = scalars.prefix { "0" <= $0 && $0 <= "9" }.count
                guard digits > 0, scalars.count > digits, scalars[digits] == "." else {
                    return 0
                }
                length = digits + 1
            }
            return scalars.count > length && scalars[length] == " " ? length + 1 : length
        }
        /// Where it ends, before its line break, in Unicode scalars from the
        /// text's start.
        var end: Int {
            start + characters.count
        }
    }

    /// The lines of `edited`, each with its characters.
    static func lines(of edited: AttributedString) -> [Line] {
        var characters: [EditedCharacter] = []
        for run in edited.runs {
            let marks = run[FichaMarksAttribute.self] ?? Formatting.Marks()
            let item = run[FichaListItemAttribute.self]
            for scalar in edited.unicodeScalars[run.range] {
                characters.append(EditedCharacter(scalar: scalar, marks: marks, item: item))
            }
        }
        var lines: [Line] = []
        var start = 0
        var lineBreak: Formatting.Run?
        for (place, character) in characters.enumerated() where character.scalar == "\n" {
            lines.append(Line(start: start, characters: Array(characters[start..<place]), lineBreakBefore: lineBreak))
            lineBreak = Formatting.Run("\n", marks: character.marks)
            start = place + 1
        }
        lines.append(Line(start: start, characters: Array(characters[start...]), lineBreakBefore: lineBreak))
        return lines
    }

    /// `characters` as runs, each as long as its characters have the same
    /// marks.
    private static func runs(of characters: [EditedCharacter]) -> [Formatting.Run] {
        var runs: [Formatting.Run] = []
        var start = 0
        while start < characters.count {
            let marks = characters[start].marks
            var end = start + 1
            while end < characters.count, characters[end].marks == marks {
                end += 1
            }
            let scalars = String.UnicodeScalarView(characters[start..<end].map(\.scalar))
            runs.append(Formatting.Run(String(scalars), marks: marks))
            start = end
        }
        return runs
    }
}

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
    /// system's design the marks name.
    func swiftUIFont(bodySize: CGFloat, weight: Font.Weight) -> Font {
        let font = Font.system(size: bodySize * size.scale, weight: isBold ? .bold : weight, design: self.font.design)
        return isItalic ? font.italic() : font
    }
}

extension Formatting.TextSize {
    /// How many times Body's size this size is: Title's and Small's are our
    /// own (provisional), with the steps between the system's Title 2, Body
    /// and Subheadline.
    fileprivate var scale: CGFloat {
        switch self {
        case .title: 1.3
        case .body: 1
        case .small: 0.85
        }
    }
}

extension Formatting.FontDesign {
    /// SwiftUI's design of the system's font this one is.
    fileprivate var design: Font.Design {
        switch self {
        case .system: .default
        case .serif: .serif
        case .rounded: .rounded
        case .monospaced: .monospaced
        }
    }
}

extension Formatting.Color {
    /// The color as SwiftUI draws it, in sRGB.
    var swiftUIColor: SwiftUI.Color {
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
