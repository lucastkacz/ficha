import Foundation

/// How a side's text looks (ADR 0052, #619): its blocks, each a paragraph of
/// runs or a list of items, each item runs, where a run is text with its
/// marks, bold, italics, a color, a font and a size. A line break inside a
/// paragraph or an item is a `\n` in a run's text. A side keeps it as HTML,
/// beside its plain text, which `init(html:)` reads and `html` writes.
public struct Formatting: Sendable, Equatable {
    public let blocks: [Block]

    /// The formatting of `blocks`, as reading its canonical HTML gives it
    /// back, so that `Formatting(html: formatting.html)` is `formatting`: a
    /// no-break space is a space, a run without text is left out, adjacent
    /// runs with the same marks are one, and two paragraphs in a row are
    /// one, with a line break between them, since only a list parts them.
    /// The spaces at the end of a list's item, and of a paragraph before a
    /// list, are left out too: reading HTML drops them before the line break
    /// a block's tag makes, as `plainText(fromHTML:)` drops a no-break space
    /// there. A paragraph still without text after all that is left out,
    /// but one without text joined to another leaves its line break in it,
    /// so `[.paragraph([]), .paragraph([Run("b")])]` is one paragraph,
    /// `"\nb"`.
    public init(blocks: [Block]) {
        self.blocks = Self.normalized(blocks)
    }

    /// The formatting `html` holds: `b` and `strong` bold, `i` and `em`
    /// italics, a `style`'s color, font family and font size, `ul`, `ol`
    /// and `li` lists, and `br` a line break; every other tag or attribute
    /// becomes its text as `plainText(fromHTML:)` reads it, so its plain
    /// text is that of `html`. Adjacent runs with the same marks are one.
    /// The line breaks a list's tags make part the list from the paragraphs
    /// around it and its items from one another, and every other line break,
    /// a `<br>`'s or a block's such as a `<div>`'s, is a `\n` in a run. A
    /// list left open ends with the HTML, so the plain text of its canonical
    /// HTML has the line break its end makes, which that of `html` lacks.
    public init(html: String) {
        let read = markedText(fromHTML: html)
        var blocks: [Block] = []
        var paragraphStart = 0
        // The list being read, its style and its items so far, and where its
        // item being read starts, and whether at its `<li>`: an item that
        // starts at none, such as text after an item's end, is one only
        // when it holds text.
        var listStyle: ListStyle?
        var items: [[Run]] = []
        var item = (start: 0, isExplicit: false)
        func endItem(at place: Int) {
            let runs = Self.runs(of: read, from: item.start, to: place)
            if !runs.isEmpty || item.isExplicit {
                items.append(runs)
            }
        }
        for (edge, place) in read.listEdges {
            switch edge {
            case .start(let style):
                let paragraph = Self.runs(of: read, from: paragraphStart, to: place)
                if !paragraph.isEmpty {
                    blocks.append(.paragraph(paragraph))
                }
                listStyle = style
                items = []
                item = (place, false)
            case .item(let isExplicit):
                endItem(at: place)
                item = (place, isExplicit)
            case .end:
                endItem(at: place)
                if let style = listStyle {
                    blocks.append(.list(style, items: items))
                }
                listStyle = nil
                paragraphStart = place
            }
        }
        // A list left open holds the rest of the text in its last item.
        if let style = listStyle {
            endItem(at: read.text.count)
            blocks.append(.list(style, items: items))
        } else {
            let paragraph = Self.runs(of: read, from: paragraphStart, to: read.text.count)
            if !paragraph.isEmpty {
                blocks.append(.paragraph(paragraph))
            }
        }
        self.init(blocks: blocks)
    }

    /// Its canonical HTML, which `init(html:)` reads back as the same
    /// formatting, whether read from HTML or made from blocks: a run with a
    /// color, a font or a size in a `<span style="…">`, its properties in
    /// the order color, font-family and font-size, each as `name: value`
    /// separated by `; `, inside it `<b>`, inside that `<i>`, then the text
    /// with `&`, `<` and `>` escaped, and a line break as `<br>`; lists as
    /// `<ul><li>…</li></ul>` or `<ol>…`. A space that reading HTML would
    /// collapse, one after another, or at a line's start or end, is a
    /// no-break space, `&nbsp;`, which `plainText(fromHTML:)` reads as a
    /// space; a line break after a space is `&#10;`, since a `<br>` would
    /// take the space away; and any other whitespace, such as a tab, is a
    /// reference by its number, `&#x9;`, since HTML would collapse it.
    public var html: String {
        var html = ""
        for block in blocks {
            switch block {
            case .paragraph(let runs):
                html += Self.html(ofLine: runs)
            case .list(let style, let items):
                let tag = style == .bulleted ? "ul" : "ol"
                html += "<\(tag)>" + items.map { "<li>" + Self.html(ofLine: $0) + "</li>" }.joined() + "</\(tag)>"
            }
        }
        return html
    }

    /// Its plain text, as `plainText(fromHTML:)` reads its HTML: each item
    /// of a list a line, with no bullet.
    public var plainText: String {
        plainTextOf(html: html)
    }

    /// Whether any run has a mark or any block is a list: a side without
    /// formatting keeps no HTML, only its text.
    public var hasFormatting: Bool {
        blocks.contains { block in
            switch block {
            case .list:
                return true
            case .paragraph(let runs):
                return runs.contains { $0.marks != Marks() }
            }
        }
    }

    /// This formatting without the spaces and line breaks around its text,
    /// as a card's side keeps its text: the runs, the items and the blocks
    /// left without text at its start and at its end are left out.
    var trimmed: Formatting {
        var blocks = self.blocks
        while let first = blocks.first {
            if let kept = Self.trimming(first, atStart: true) {
                blocks[0] = kept
                break
            }
            blocks.removeFirst()
        }
        while let last = blocks.last {
            if let kept = Self.trimming(last, atStart: false) {
                blocks[blocks.count - 1] = kept
                break
            }
            blocks.removeLast()
        }
        return Formatting(blocks: blocks)
    }

    /// `block` without the spaces and line breaks at its start, when
    /// `atStart`, or at its end, and without the items left with no text
    /// there, or nil when it's left with no text.
    private static func trimming(_ block: Block, atStart: Bool) -> Block? {
        switch block {
        case .paragraph(let runs):
            let kept = trimming(runs, atStart: atStart, of: .whitespacesAndNewlines)
            return kept.isEmpty ? nil : .paragraph(kept)
        case .list(let style, let listItems):
            var items = listItems
            while let item = atStart ? items.first : items.last {
                let kept = trimming(item, atStart: atStart, of: .whitespacesAndNewlines)
                if !kept.isEmpty {
                    items[atStart ? 0 : items.count - 1] = kept
                    return .list(style, items: items)
                }
                if atStart {
                    items.removeFirst()
                } else {
                    items.removeLast()
                }
            }
            return nil
        }
    }

    /// `runs` without the `characters` at their start, when `atStart`, or
    /// at their end, and without the runs left with no text.
    private static func trimming(_ runs: [Run], atStart: Bool, of characters: CharacterSet) -> [Run] {
        var runs = runs
        while let run = atStart ? runs.first : runs.last {
            var text = run.text.unicodeScalars
            if atStart {
                while let scalar = text.first, characters.contains(scalar) {
                    text.removeFirst()
                }
            } else {
                while let scalar = text.last, characters.contains(scalar) {
                    text.removeLast()
                }
            }
            if !text.isEmpty {
                runs[atStart ? 0 : runs.count - 1] = Run(String(text), marks: run.marks)
                break
            }
            if atStart {
                runs.removeFirst()
            } else {
                runs.removeLast()
            }
        }
        return runs
    }

    /// `blocks` as `init(blocks:)` keeps them, as reading their canonical
    /// HTML gives them back.
    private static func normalized(_ blocks: [Block]) -> [Block] {
        var joined: [Block] = []
        for block in blocks {
            switch block {
            case .paragraph(let runs):
                if case .paragraph(let previous)? = joined.last {
                    joined[joined.count - 1] = .paragraph(previous + [Run("\n")] + runs)
                } else {
                    joined.append(.paragraph(runs))
                }
            case .list(let style, let items):
                joined.append(.list(style, items: items.map { withoutSpacesAtTheEnd(cleaned($0)) }))
            }
        }
        var normalized: [Block] = []
        for (place, block) in joined.enumerated() {
            guard case .paragraph(let runs) = block else {
                normalized.append(block)
                continue
            }
            // A paragraph that isn't the last comes before a list.
            let kept = place + 1 < joined.count ? withoutSpacesAtTheEnd(cleaned(runs)) : cleaned(runs)
            if !kept.isEmpty {
                normalized.append(.paragraph(kept))
            }
        }
        return normalized
    }

    /// `runs` with each no-break space a space, as reading HTML gives it,
    /// without the empty ones, and with adjacent ones with the same marks as
    /// one.
    private static func cleaned(_ runs: [Run]) -> [Run] {
        merged(
            runs.map { run in
                let text = run.text.unicodeScalars.map { $0 == "\u{A0}" ? " " : $0 }
                return Run(String(String.UnicodeScalarView(text)), marks: run.marks)
            })
    }

    /// `runs` without the spaces at their end, and without the runs left
    /// with no text.
    private static func withoutSpacesAtTheEnd(_ runs: [Run]) -> [Run] {
        trimming(runs, atStart: false, of: CharacterSet(charactersIn: " "))
    }

    /// The runs of `read`'s text from `start` up to `end`, without the line
    /// break a list's tag made at its end, each as long as its characters
    /// have the same marks.
    private static func runs(of read: MarkedText, from start: Int, to end: Int) -> [Run] {
        let end = end > start && read.listBreaks.contains(end - 1) ? end - 1 : end
        var runs: [Run] = []
        var runStart = start
        while runStart < end {
            let marks = read.marks[runStart]
            var runEnd = runStart + 1
            while runEnd < end, read.marks[runEnd] == marks {
                runEnd += 1
            }
            runs.append(Run(String(String.UnicodeScalarView(read.text[runStart..<runEnd])), marks: marks))
            runStart = runEnd
        }
        return runs
    }

    /// The canonical HTML of `runs`, a paragraph's or an item's, which start
    /// a line, with adjacent runs with the same marks as one and empty ones
    /// left out.
    private static func html(ofLine runs: [Run]) -> String {
        var html = ""
        // The character before, on this line, and whether it was written as
        // a space, which reading HTML collapses with the next one.
        var previous: Unicode.Scalar?
        var previousIsSpace = false
        let runs = merged(runs)
        let line = runs.flatMap { Array($0.text.unicodeScalars) }
        var place = 0
        for run in runs {
            let wrapping = tags(of: run.marks)
            html += wrapping.open
            for scalar in run.text.unicodeScalars {
                place += 1
                let next = place < line.count ? line[place] : nil
                var isSpace = false
                switch scalar {
                case " ":
                    // Reading HTML keeps a space, with the marks where it
                    // is, only between two characters on the same line.
                    isSpace = previous != nil && previous != "\n" && !previousIsSpace && next != nil && next != "\n"
                    html += isSpace ? " " : "&nbsp;"
                case "\n":
                    // A `<br>` would take away the space before it.
                    html += previous == " " ? "&#10;" : "<br>"
                case "&":
                    html += "&amp;"
                case "<":
                    html += "&lt;"
                case ">":
                    html += "&gt;"
                default:
                    if scalar.properties.isWhitespace {
                        html += "&#x" + String(scalar.value, radix: 16, uppercase: true) + ";"
                    } else {
                        html.unicodeScalars.append(scalar)
                    }
                }
                previous = scalar
                previousIsSpace = isSpace
            }
            html += wrapping.close
        }
        return html
    }

    /// `runs` without the empty ones, and with adjacent ones with the same
    /// marks as one.
    private static func merged(_ runs: [Run]) -> [Run] {
        var merged: [Run] = []
        for run in runs where !run.text.isEmpty {
            if let last = merged.last, last.marks == run.marks {
                merged[merged.count - 1] = Run(last.text + run.text, marks: run.marks)
            } else {
                merged.append(run)
            }
        }
        return merged
    }

    /// The tags that open and close a run with `marks` in canonical HTML: a
    /// `<span style="…">` for its color, font and size, then `<b>`, then
    /// `<i>`.
    private static func tags(of marks: Marks) -> (open: String, close: String) {
        var open = ""
        var close = ""
        var style: [String] = []
        if let color = marks.color {
            style.append("color: " + color.hex)
        }
        if let family = marks.font.cssName {
            style.append("font-family: " + family)
        }
        if let size = marks.size.cssName {
            style.append("font-size: " + size)
        }
        if !style.isEmpty {
            open += "<span style=\"" + style.joined(separator: "; ") + "\">"
            close = "</span>"
        }
        if marks.isBold {
            open += "<b>"
            close = "</b>" + close
        }
        if marks.isItalic {
            open += "<i>"
            close = "</i>" + close
        }
        return (open, close)
    }

    /// A paragraph of runs, or a list of items, each its runs.
    public enum Block: Sendable, Equatable {
        case paragraph([Run])
        case list(ListStyle, items: [[Run]])
    }

    /// A list's kind: bulleted, `ul`, or numbered, `ol`.
    public enum ListStyle: Sendable, Hashable, Codable {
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
    /// size. The Mac's card form and editor keep them on the text the user
    /// types, as an attribute of its own (FichaData's `FichaMarksAttribute`),
    /// whose value an `AttributedString` asks to be hashable and, to encode
    /// it, codable, as their parts are. AppKit's rich text on the pasteboard
    /// can't carry it, so text copied there may come back without them.
    public struct Marks: Sendable, Hashable, Codable {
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

        /// These marks, bold.
        func with(isBold: Bool) -> Marks {
            Marks(isBold: isBold, isItalic: isItalic, color: color, font: font, size: size)
        }

        /// These marks, in italics.
        func with(isItalic: Bool) -> Marks {
            Marks(isBold: isBold, isItalic: isItalic, color: color, font: font, size: size)
        }

        /// These marks with what `style`, an HTML element's `style`
        /// attribute, sets in place of theirs: its `color`, its
        /// `font-family`, the first of its families Ficha knows, and its
        /// `font-size`, `large`, `medium` or `small`, the last of each it
        /// names. A property Ficha doesn't know, or a value it can't read,
        /// sets nothing.
        func styled(by style: String) -> Marks {
            var color = self.color
            var font = self.font
            var size = self.size
            for declaration in style.split(separator: ";") {
                guard let colon = declaration.firstIndex(of: ":") else {
                    continue
                }
                let property = declaration[..<colon].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                var value = declaration[declaration.index(after: colon)...]
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if value.lowercased().hasSuffix("!important") {
                    value = value.dropLast("!important".count).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                switch property {
                case "color":
                    color = Color(css: value) ?? color
                case "font-family":
                    font = FontDesign(cssFamilies: value) ?? font
                case "font-size":
                    size = TextSize(css: value) ?? size
                default:
                    break
                }
            }
            return Marks(isBold: isBold, isItalic: isItalic, color: color, font: font, size: size)
        }
    }

    /// One of the four fonts, the system's own designs, as HTML's
    /// `font-family` names them: `system-ui`, by default, `serif`,
    /// `ui-rounded` and `monospace`.
    public enum FontDesign: Sendable, Hashable, Codable, CaseIterable {
        case system
        case serif
        case rounded
        case monospaced

        /// The first of the families `value`, a `font-family`'s, names,
        /// separated by commas, that Ficha knows: `system-ui`, `sans-serif`
        /// and `-apple-system` the system's, `serif` and `ui-serif` serif,
        /// `ui-rounded` rounded, and `monospace` and `ui-monospace`
        /// monospaced; or nil when it knows none.
        init?(cssFamilies value: String) {
            let quotesAndSpaces = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'"))
            for family in value.split(separator: ",") {
                switch family.trimmingCharacters(in: quotesAndSpaces).lowercased() {
                case "system-ui", "sans-serif", "-apple-system":
                    self = .system
                case "serif", "ui-serif":
                    self = .serif
                case "ui-rounded":
                    self = .rounded
                case "monospace", "ui-monospace":
                    self = .monospaced
                default:
                    continue
                }
                return
            }
            return nil
        }

        /// The family canonical HTML writes, or nil for the system's, which
        /// it leaves out.
        var cssName: String? {
            switch self {
            case .system: nil
            case .serif: "serif"
            case .rounded: "ui-rounded"
            case .monospaced: "monospace"
            }
        }
    }

    /// One of the three sizes, as HTML's `font-size` names them: `large`,
    /// `medium`, by default, and `small`.
    public enum TextSize: Sendable, Hashable, Codable, CaseIterable {
        case title
        case body
        case small

        /// The size `value`, a `font-size`'s, names, or nil for any other.
        init?(css value: String) {
            switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "large": self = .title
            case "medium": self = .body
            case "small": self = .small
            default: return nil
            }
        }

        /// The size canonical HTML writes, or nil for the body's, which it
        /// leaves out.
        var cssName: String? {
            switch self {
            case .title: "large"
            case .body: nil
            case .small: "small"
            }
        }
    }

    /// A run's color, in sRGB, 0 to 255 for each channel, its alpha too.
    public struct Color: Sendable, Hashable, Codable {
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

        /// The color whose sRGB channels, its alpha too, are these, from 0
        /// to 1, as the system's color panel picks them: each to the nearest
        /// whole number of 255, and clamped to sRGB's range, which a color
        /// from the panel can go beyond (#643); a channel that's no number
        /// at all is 0, so it never stops the app.
        public init(sRGBRed red: Double, green: Double, blue: Double, alpha: Double) {
            func channel(_ value: Double) -> UInt8 {
                guard !value.isNaN else { return 0 }
                return UInt8((min(max(value, 0), 1) * 255).rounded())
            }
            self.init(red: channel(red), green: channel(green), blue: channel(blue), alpha: channel(alpha))
        }

        /// The card's background in dark mode, which a color reads on at
        /// night: macOS's dark window background, `#1e1e1e` (provisional),
        /// near those the review panel and the Cards window draw a side's
        /// formatting on in dark mode.
        public static let darkCard = Color(red: 0x1E, green: 0x1E, blue: 0x1E)

        /// The contrast ratio WCAG 2 asks of text on its background, which
        /// a color's night variant reads at on the dark card.
        static let readableContrast = 4.5

        /// The color as it shows in dark mode, opaque: the same hue and
        /// saturation, lighter, raising its HSL lightness until its contrast
        /// ratio with `darkCard` is 4.5:1 or more, by WCAG 2's formula; a
        /// color that already reads at 4.5:1 or more stays as it is. Its
        /// alpha is left out, since WCAG 2's ratio is that of opaque colors,
        /// and a translucent one would read less than its ratio says.
        public var nightVariant: Color {
            let opaque = Color(red: red, green: green, blue: blue)
            guard opaque.contrastRatio(with: .darkCard) < Self.readableContrast else {
                return opaque
            }
            let (hue, saturation, lightness) = opaque.hsl
            // The lightest, white, reads on the dark card, and each channel
            // only grows with the lightness, so the lightness that first
            // reads lies between the color's own and white's.
            var low = lightness
            var high = 1.0
            for _ in 0..<40 {
                let middle = (low + high) / 2
                let lighter = Color(hue: hue, saturation: saturation, lightness: middle, alpha: 255)
                if lighter.contrastRatio(with: .darkCard) >= Self.readableContrast {
                    high = middle
                } else {
                    low = middle
                }
            }
            return Color(hue: hue, saturation: saturation, lightness: high, alpha: 255)
        }

        /// The color as canonical HTML writes it: `#rrggbb`, in lowercase,
        /// or `#rrggbbaa` when it isn't opaque.
        var hex: String {
            let channels = alpha == 255 ? [red, green, blue] : [red, green, blue, alpha]
            return "#" + channels.map { $0 < 16 ? "0" + String($0, radix: 16) : String($0, radix: 16) }.joined()
        }

        /// The color a CSS color, `text`, names, in any case: `#rgb`,
        /// `#rgba`, `#rrggbb` or `#rrggbbaa`, `rgb()` or `rgba()` with
        /// numbers or percentages, `hsl()` or `hsla()`, with commas or with
        /// spaces and a `/` before the alpha, or one of CSS's 148 named
        /// colors. Nil for `transparent`, which is no color, and for what it
        /// can't read.
        init?(css text: String) {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if value.hasPrefix("#") {
                self.init(hex: value.dropFirst())
            } else if value.hasSuffix(")"), let open = value.firstIndex(of: "(") {
                self.init(
                    function: value[..<open].trimmingCharacters(in: .whitespaces),
                    arguments: value[value.index(after: open)..<value.index(before: value.endIndex)]
                        .split { $0 == "," || $0 == "/" || $0.isWhitespace })
            } else if let named = namedColors[value] {
                self.init(
                    red: UInt8(truncatingIfNeeded: named >> 16), green: UInt8(truncatingIfNeeded: named >> 8),
                    blue: UInt8(truncatingIfNeeded: named))
            } else {
                return nil
            }
        }

        /// The color `digits` writes in hexadecimal, 3, 4, 6 or 8 of them,
        /// the alpha last when there are 4 or 8.
        private init?(hex digits: Substring) {
            let digits = Array(digits.unicodeScalars)
            guard [3, 4, 6, 8].contains(digits.count), digits.allSatisfy({ $0.properties.isASCIIHexDigit }) else {
                return nil
            }
            let width = digits.count <= 4 ? 1 : 2
            var channels: [UInt8] = []
            for start in stride(from: 0, to: digits.count, by: width) {
                guard
                    let channel = UInt8(String(String.UnicodeScalarView(digits[start..<(start + width)])), radix: 16)
                else {
                    return nil
                }
                channels.append(width == 1 ? channel * 17 : channel)
            }
            self.init(
                red: channels[0], green: channels[1], blue: channels[2], alpha: channels.count == 4 ? channels[3] : 255)
        }

        /// The color CSS's `function`, `rgb`, `rgba`, `hsl` or `hsla`, makes
        /// of `arguments`, three, and the alpha fourth when it has one.
        private init?(function: String, arguments: [Substring]) {
            guard arguments.count == 3 || arguments.count == 4 else {
                return nil
            }
            let givenAlpha = arguments.count == 4 ? fraction(arguments[3]) : 1
            guard let alpha = givenAlpha else {
                return nil
            }
            switch function {
            case "rgb", "rgba":
                let channels = arguments.prefix(3).map(channelValue)
                guard let red = channels[0], let green = channels[1], let blue = channels[2] else {
                    return nil
                }
                self.init(red: byte(red / 255), green: byte(green / 255), blue: byte(blue / 255), alpha: byte(alpha))
            case "hsl", "hsla":
                guard let hue = degrees(arguments[0]), let saturation = percentage(arguments[1]),
                    let lightness = percentage(arguments[2])
                else {
                    return nil
                }
                self.init(hue: hue, saturation: saturation, lightness: lightness, alpha: byte(alpha))
            default:
                return nil
            }
        }

        /// The color with this hue, in degrees, and this saturation and
        /// lightness, from 0 to 1, in HSL, each channel to the nearest whole
        /// number, and `alpha`.
        private init(hue: Double, saturation: Double, lightness: Double, alpha: UInt8) {
            let saturation = min(max(saturation, 0), 1)
            let lightness = min(max(lightness, 0), 1)
            let chroma = (1 - abs(2 * lightness - 1)) * saturation
            let section = hue.truncatingRemainder(dividingBy: 360) / 60
            let wrapped = section < 0 ? section + 6 : section
            let second = chroma * (1 - abs(wrapped.truncatingRemainder(dividingBy: 2) - 1))
            let sides: (Double, Double, Double) =
                switch wrapped {
                case ..<1: (chroma, second, 0)
                case ..<2: (second, chroma, 0)
                case ..<3: (0, chroma, second)
                case ..<4: (0, second, chroma)
                case ..<5: (second, 0, chroma)
                default: (chroma, 0, second)
                }
            let lowest = lightness - chroma / 2
            self.init(
                red: byte(sides.0 + lowest), green: byte(sides.1 + lowest), blue: byte(sides.2 + lowest), alpha: alpha)
        }

        /// Its hue, in degrees, its saturation and its lightness, from 0 to
        /// 1, in HSL.
        private var hsl: (hue: Double, saturation: Double, lightness: Double) {
            let red = Double(self.red) / 255
            let green = Double(self.green) / 255
            let blue = Double(self.blue) / 255
            let highest = max(red, green, blue)
            let lowest = min(red, green, blue)
            let lightness = (highest + lowest) / 2
            let chroma = highest - lowest
            guard chroma > 0 else {
                return (0, 0, lightness)
            }
            let saturation = chroma / (1 - abs(2 * lightness - 1))
            let hue: Double
            if highest == red {
                hue = 60 * ((green - blue) / chroma).truncatingRemainder(dividingBy: 6)
            } else if highest == green {
                hue = 60 * ((blue - red) / chroma + 2)
            } else {
                hue = 60 * ((red - green) / chroma + 4)
            }
            return (hue < 0 ? hue + 360 : hue, saturation, lightness)
        }

        /// Its relative luminance, by WCAG 2, from 0, black, to 1, white.
        private var relativeLuminance: Double {
            func linear(_ channel: UInt8) -> Double {
                let value = Double(channel) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }

        /// Its contrast ratio with `other`, by WCAG 2, from 1 to 21.
        private func contrastRatio(with other: Color) -> Double {
            let (one, another) = (relativeLuminance, other.relativeLuminance)
            return (max(one, another) + 0.05) / (min(one, another) + 0.05)
        }
    }
}

/// `html`'s plain text, as `plainText(fromHTML:)` reads it, which
/// `Formatting.plainText` names, since its name hides the function's there.
private func plainTextOf(html: String) -> String {
    plainText(fromHTML: html)
}

/// `value`, from 0 to 1, as a channel from 0 to 255, to the nearest whole
/// number.
private func byte(_ value: Double) -> UInt8 {
    UInt8(min(max(value, 0), 1) * 255 + 0.5)
}

/// A number, or a percentage of 1, as CSS writes an alpha, or nil when
/// `text` is neither.
private func fraction(_ text: Substring) -> Double? {
    if text.hasSuffix("%") {
        return number(text.dropLast()).map { $0 / 100 }
    }
    return number(text)
}

/// A channel from 0 to 255, a number or a percentage of 255, or nil when
/// `text` is neither.
private func channelValue(_ text: Substring) -> Double? {
    if text.hasSuffix("%") {
        return number(text.dropLast()).map { $0 / 100 * 255 }
    }
    return number(text)
}

/// A saturation or a lightness, a percentage, or a number that stands for
/// one, as a fraction of 1, or nil when `text` is neither.
private func percentage(_ text: Substring) -> Double? {
    number(text.hasSuffix("%") ? text.dropLast() : text).map { $0 / 100 }
}

/// A hue, in degrees, as CSS writes it, a number of degrees or an angle in
/// `deg`, `grad`, `rad` or `turn`, or nil when `text` is neither.
private func degrees(_ text: Substring) -> Double? {
    let units: [(suffix: String, degrees: Double)] = [
        ("deg", 1), ("grad", 0.9), ("rad", 180 / Double.pi), ("turn", 360),
    ]
    for unit in units where text.hasSuffix(unit.suffix) {
        return number(text.dropLast(unit.suffix.count)).map { $0 * unit.degrees }
    }
    return number(text)
}

/// The finite number `text` writes, or nil when it writes none.
private func number(_ text: Substring) -> Double? {
    guard let value = Double(text), value.isFinite else {
        return nil
    }
    return value
}

/// CSS's named colors, the 148 of CSS Color 4, in lowercase, each as
/// `0xRRGGBB`.
private let namedColors: [String: UInt32] = [
    "aliceblue": 0xF0F8FF, "antiquewhite": 0xFAEBD7, "aqua": 0x00FFFF, "aquamarine": 0x7FFFD4, "azure": 0xF0FFFF,
    "beige": 0xF5F5DC, "bisque": 0xFFE4C4, "black": 0x000000, "blanchedalmond": 0xFFEBCD, "blue": 0x0000FF,
    "blueviolet": 0x8A2BE2, "brown": 0xA52A2A, "burlywood": 0xDEB887, "cadetblue": 0x5F9EA0,
    "chartreuse": 0x7FFF00, "chocolate": 0xD2691E, "coral": 0xFF7F50, "cornflowerblue": 0x6495ED,
    "cornsilk": 0xFFF8DC, "crimson": 0xDC143C, "cyan": 0x00FFFF, "darkblue": 0x00008B, "darkcyan": 0x008B8B,
    "darkgoldenrod": 0xB8860B, "darkgray": 0xA9A9A9, "darkgreen": 0x006400, "darkgrey": 0xA9A9A9,
    "darkkhaki": 0xBDB76B, "darkmagenta": 0x8B008B, "darkolivegreen": 0x556B2F, "darkorange": 0xFF8C00,
    "darkorchid": 0x9932CC, "darkred": 0x8B0000, "darksalmon": 0xE9967A, "darkseagreen": 0x8FBC8F,
    "darkslateblue": 0x483D8B, "darkslategray": 0x2F4F4F, "darkslategrey": 0x2F4F4F, "darkturquoise": 0x00CED1,
    "darkviolet": 0x9400D3, "deeppink": 0xFF1493, "deepskyblue": 0x00BFFF, "dimgray": 0x696969,
    "dimgrey": 0x696969, "dodgerblue": 0x1E90FF, "firebrick": 0xB22222, "floralwhite": 0xFFFAF0,
    "forestgreen": 0x228B22, "fuchsia": 0xFF00FF, "gainsboro": 0xDCDCDC, "ghostwhite": 0xF8F8FF,
    "gold": 0xFFD700, "goldenrod": 0xDAA520, "gray": 0x808080, "green": 0x008000, "greenyellow": 0xADFF2F,
    "grey": 0x808080, "honeydew": 0xF0FFF0, "hotpink": 0xFF69B4, "indianred": 0xCD5C5C, "indigo": 0x4B0082,
    "ivory": 0xFFFFF0, "khaki": 0xF0E68C, "lavender": 0xE6E6FA, "lavenderblush": 0xFFF0F5,
    "lawngreen": 0x7CFC00, "lemonchiffon": 0xFFFACD, "lightblue": 0xADD8E6, "lightcoral": 0xF08080,
    "lightcyan": 0xE0FFFF, "lightgoldenrodyellow": 0xFAFAD2, "lightgray": 0xD3D3D3, "lightgreen": 0x90EE90,
    "lightgrey": 0xD3D3D3, "lightpink": 0xFFB6C1, "lightsalmon": 0xFFA07A, "lightseagreen": 0x20B2AA,
    "lightskyblue": 0x87CEFA, "lightslategray": 0x778899, "lightslategrey": 0x778899,
    "lightsteelblue": 0xB0C4DE, "lightyellow": 0xFFFFE0, "lime": 0x00FF00, "limegreen": 0x32CD32,
    "linen": 0xFAF0E6, "magenta": 0xFF00FF, "maroon": 0x800000, "mediumaquamarine": 0x66CDAA,
    "mediumblue": 0x0000CD, "mediumorchid": 0xBA55D3, "mediumpurple": 0x9370DB, "mediumseagreen": 0x3CB371,
    "mediumslateblue": 0x7B68EE, "mediumspringgreen": 0x00FA9A, "mediumturquoise": 0x48D1CC,
    "mediumvioletred": 0xC71585, "midnightblue": 0x191970, "mintcream": 0xF5FFFA, "mistyrose": 0xFFE4E1,
    "moccasin": 0xFFE4B5, "navajowhite": 0xFFDEAD, "navy": 0x000080, "oldlace": 0xFDF5E6, "olive": 0x808000,
    "olivedrab": 0x6B8E23, "orange": 0xFFA500, "orangered": 0xFF4500, "orchid": 0xDA70D6,
    "palegoldenrod": 0xEEE8AA, "palegreen": 0x98FB98, "paleturquoise": 0xAFEEEE, "palevioletred": 0xDB7093,
    "papayawhip": 0xFFEFD5, "peachpuff": 0xFFDAB9, "peru": 0xCD853F, "pink": 0xFFC0CB, "plum": 0xDDA0DD,
    "powderblue": 0xB0E0E6, "purple": 0x800080, "rebeccapurple": 0x663399, "red": 0xFF0000,
    "rosybrown": 0xBC8F8F, "royalblue": 0x4169E1, "saddlebrown": 0x8B4513, "salmon": 0xFA8072,
    "sandybrown": 0xF4A460, "seagreen": 0x2E8B57, "seashell": 0xFFF5EE, "sienna": 0xA0522D, "silver": 0xC0C0C0,
    "skyblue": 0x87CEEB, "slateblue": 0x6A5ACD, "slategray": 0x708090, "slategrey": 0x708090, "snow": 0xFFFAFA,
    "springgreen": 0x00FF7F, "steelblue": 0x4682B4, "tan": 0xD2B48C, "teal": 0x008080, "thistle": 0xD8BFD8,
    "tomato": 0xFF6347, "turquoise": 0x40E0D0, "violet": 0xEE82EE, "wheat": 0xF5DEB3, "white": 0xFFFFFF,
    "whitesmoke": 0xF5F5F5, "yellow": 0xFFFF00, "yellowgreen": 0x9ACD32,
]
