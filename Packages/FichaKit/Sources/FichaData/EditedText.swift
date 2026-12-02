import FichaCore
import Foundation

// The text of a card's side as the Mac's card form and editor edit it
// (ADR 0052, #621): an `AttributedString` made from a side's formatting, read
// back as one, and changed by the bar's list buttons and Option-Return. The
// app keeps only what SwiftUI draws it with, the font and the color the
// marks show with, and the selection, which it hands here as offsets.
//
// The text keeps Ficha's marks in an attribute of its own,
// `FichaMarksAttribute`, which the reading back takes alone. A `TextEditor`
// has no lists of its own, so a list's item is a line that starts with its
// marker, "• ", or its number and a period, "1. ", which the conversion
// writes, its characters carrying `FichaListMarkerAttribute`, and each of the
// item's characters `FichaListItemAttribute`. The reading back leaves every
// marker's character out, wherever it stands, so none reaches the side's
// text: a line with one starts an item; a line that starts with "• " or "1."
// without the attribute, as a card's plain text or a line break in an item
// can, is text; and a line whose list attribute has no marker goes on with
// the item above it, as a line break in it. Reading back the text built from
// a formatting the user didn't touch gives that formatting.

/// The marks of a run of the text the user edits, Ficha's own, which a run
/// without it has none of.
public enum FichaMarksAttribute: CodableAttributedStringKey {
    public typealias Value = Formatting.Marks
    public static let name = "com.lucastkacz.ficha.marks"
}

/// The list a line of the text the user edits is an item of.
public struct FichaListItem: Hashable, Codable, Sendable {
    public let style: Formatting.ListStyle
    /// Which of the side's lists, so that two lists of the same style, one
    /// after the other, stay two.
    public let list: Int
}

/// The list a character of the text the user edits is in, on each of its
/// item's characters, its marker's and the line break before it included.
public enum FichaListItemAttribute: CodableAttributedStringKey {
    public typealias Value = FichaListItem
    public static let name = "com.lucastkacz.ficha.listItem"
}

/// Whether a character of the text the user edits is one of its item's
/// marker's, which the conversion writes and the reading back leaves out.
/// What the user types beside a marker never takes it.
public enum FichaListMarkerAttribute: CodableAttributedStringKey {
    public typealias Value = Bool
    public static let name = "com.lucastkacz.ficha.listMarker"
    public static let inheritedByAddedText = false
}

/// A card's side as the user edits it: its text and the selection in it, in
/// Unicode scalars from the text's start, which the app turns into its own
/// and back.
public struct EditedText: Sendable {
    public var text: AttributedString
    /// Where the selection starts and ends, an empty range for an insertion
    /// point.
    public var selection: Range<Int>

    public init(text: AttributedString, selection: Range<Int>) {
        self.text = text
        self.selection = selection
    }

    /// What the reading of an edited text gives: the side's plain text, as
    /// the state takes it, and its formatting, or nil when it has none.
    public struct Reading: Sendable, Equatable {
        public let text: String
        public let formatting: Formatting?
    }

    /// Its plain text and formatting, as `read(_:)` reads them.
    public var reading: Reading {
        Self.read(text)
    }

    /// The text the user edits for a side whose text is `text`, with its
    /// `formatting`, or `text` alone when it has none.
    public static func attributedString(of formatting: Formatting?, text: String) -> AttributedString {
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
                for (number, runs) in items.enumerated() {
                    if number > 0 {
                        edited.append(AttributedString("\n", attributes: attributes(of: Formatting.Marks(), in: item)))
                    }
                    edited.append(marker(of: item, number: number + 1))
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
    /// the user typed them, without a marker's; else it's the formatting's
    /// plain text, so that the side's text is always its formatting's.
    public static func read(_ edited: AttributedString) -> Reading {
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
        let lines = Self.lines(of: edited)
        for line in lines {
            let lineRuns = runs(of: line.text)
            let lineBreak = line.lineBreakBefore.map { Formatting.Run("\n", marks: $0.marks) }
            if line.startsItem, let item = line.item {
                if list != item {
                    endBlock()
                    list = item
                }
                items.append(lineRuns)
            } else if let item = line.item, item == list, let lineBreak, !items.isEmpty {
                // A line break in the item above.
                items[items.count - 1] += [lineBreak] + lineRuns
            } else if let runs = paragraph, let lineBreak {
                paragraph = runs + [lineBreak] + lineRuns
            } else {
                endBlock()
                paragraph = lineRuns
            }
        }
        endBlock()
        let formatting = Formatting(blocks: blocks)
        guard formatting.hasFormatting else {
            var scalars = String.UnicodeScalarView()
            for (place, line) in lines.enumerated() {
                if place > 0 {
                    scalars.append("\n")
                }
                scalars.append(contentsOf: line.text.map(\.scalar))
            }
            return Reading(text: String(scalars), formatting: nil)
        }
        return Reading(text: formatting.plainText, formatting: formatting)
    }

    /// Sets `marks` in `container`, or takes them out when they're none,
    /// as a run with none of Ficha's has.
    public static func setMarks(_ marks: Formatting.Marks, in container: inout AttributeContainer) {
        container[FichaMarksAttribute.self] = marks == Formatting.Marks() ? nil : marks
    }

    /// The style of the list the line at the selection's start is an item
    /// of, or nil when it's no list's item.
    public var listStyle: Formatting.ListStyle? {
        guard let line = lineAtSelection, line.startsItem else {
            return nil
        }
        return line.item?.style
    }

    /// The list the line at the selection's start is in, which what the
    /// user types there goes in, or nil when it's in none.
    public var listItemAtSelection: FichaListItem? {
        lineAtSelection?.item
    }

    /// Makes the lines the selection touches items of a list of `style`,
    /// each starting with its marker, the list above them when they follow
    /// one of that style; or, when they all are already, makes them text
    /// again, without their markers. An insertion point at a line's start
    /// goes past the marker it gets, so that what the user types next goes
    /// in the item.
    public mutating func switchList(_ style: Formatting.ListStyle) {
        let lines = Self.lines(of: text)
        let touched = lines.indices.filter {
            lines[$0].start <= selection.upperBound && lines[$0].end >= selection.lowerBound
        }
        guard let first = touched.first else { return }
        let isList = touched.allSatisfy { lines[$0].startsItem && lines[$0].item?.style == style }
        let above = first > 0 ? lines[first - 1].item : nil
        let item: FichaListItem
        if let above, above.style == style {
            item = above
        } else {
            item = FichaListItem(style: style, list: (lines.compactMap { $0.item?.list }.max() ?? -1) + 1)
        }
        // From the last line up, so each line's place stays as it was read.
        for index in touched.reversed() {
            let line = lines[index]
            if isList {
                replace(line, in: nil, marker: nil)
                setLineBreak(before: line, in: nil)
            } else {
                replace(line, in: item, marker: Self.marker(of: item, number: 1))
                // The line break before it joins it to the item above, in
                // the list too.
                if index != first || above == item {
                    setLineBreak(before: line, in: item)
                }
            }
        }
        numberItems()
    }

    /// Starts a new item of the list the line at the selection is an item
    /// of, in the selection's place, as Option-Return and Shift-Return do in
    /// a list, with the insertion point after its marker, and returns
    /// whether it did: not in a line that's no list's item.
    public mutating func startItem() -> Bool {
        guard let line = lineAtSelection, line.startsItem, let item = line.item else {
            return false
        }
        // Never inside the line's marker.
        let markerEnd = line.start + line.leadingMarkerCount
        let lower = max(selection.lowerBound, markerEnd)
        let upper = max(selection.upperBound, lower)
        var inserted = AttributedString("\n", attributes: Self.attributes(of: Formatting.Marks(), in: item))
        inserted.append(Self.marker(of: item, number: 1))
        text.replaceSubrange(Self.range(lower, upper, in: text), with: inserted)
        let end = lower + inserted.unicodeScalars.count
        selection = end..<end
        numberItems()
        return true
    }

    /// Writes each numbered list's numbers again, from 1, and puts each
    /// item's marker back at its line's start, whole, where an item was
    /// added or taken out, or the user typed in or before its marker.
    mutating func numberItems() {
        var wrong: [(line: Line, item: FichaListItem, marker: AttributedString)] = []
        var list: FichaListItem?
        var number = 0
        for line in Self.lines(of: text) {
            guard line.startsItem, let item = line.item else {
                // A line break in an item keeps its list going.
                if line.item == nil || line.item != list {
                    list = nil
                }
                continue
            }
            if item != list {
                list = item
                number = 0
            }
            number += 1
            let marker = Self.marker(of: item, number: number)
            let written = line.characters.prefix(line.leadingMarkerCount).map(\.scalar)
            let isWhole = line.leadingMarkerCount == line.characters.count(where: { $0.isMarker })
            if !isWhole || written != Array(marker.unicodeScalars) {
                wrong.append((line, item, marker))
            }
        }
        for (line, item, marker) in wrong.reversed() {
            replace(line, in: item, marker: marker)
        }
    }

    /// Replaces `line`'s characters with themselves, without their markers,
    /// in the list of `item`, or in none, after `marker`, when there's one,
    /// and moves the selection with them.
    private mutating func replace(_ line: Line, in item: FichaListItem?, marker: AttributedString?) {
        var content = AttributedString(text[Self.range(line.start, line.end, in: text)])
        // Where the line's markers were, from its start, taken out from the
        // last, each place found again, since a change leaves no index valid.
        let removed = line.characters.indices.filter { line.characters[$0].isMarker }
        for place in removed.reversed() {
            content.removeSubrange(Self.range(place, place + 1, in: content))
        }
        content[FichaListItemAttribute.self] = item
        if let marker {
            content.insert(marker, at: content.startIndex)
        }
        text.replaceSubrange(Self.range(line.start, line.end, in: text), with: content)
        let inserted = marker?.unicodeScalars.count ?? 0
        func moved(_ offset: Int) -> Int {
            if offset < line.start {
                return offset
            }
            if offset > line.end {
                return offset - removed.count + inserted
            }
            let local = offset - line.start
            return line.start + local - removed.count(where: { $0 < local }) + inserted
        }
        selection = moved(selection.lowerBound)..<moved(selection.upperBound)
    }

    /// Puts the line break before `line`, if there's one, in the list of
    /// `item`, or in none.
    private mutating func setLineBreak(before line: Line, in item: FichaListItem?) {
        guard line.start > 0 else { return }
        text[Self.range(line.start - 1, line.start, in: text)][FichaListItemAttribute.self] = item
    }

    /// The marker of the item `number` of a list of `item`'s: a bullet, or
    /// the number, each with a space after it.
    private static func marker(of item: FichaListItem, number: Int) -> AttributedString {
        let marker =
            switch item.style {
            case .bulleted: "• "
            case .numbered: "\(number). "
            }
        var attributes = Self.attributes(of: Formatting.Marks(), in: item)
        attributes[FichaListMarkerAttribute.self] = true
        return AttributedString(marker, attributes: attributes)
    }

    /// The attributes of a run with `marks`, in a list's `item` or none.
    private static func attributes(of marks: Formatting.Marks, in item: FichaListItem? = nil) -> AttributeContainer {
        var container = AttributeContainer()
        setMarks(marks, in: &container)
        container[FichaListItemAttribute.self] = item
        return container
    }

    /// The line the selection starts in.
    private var lineAtSelection: Line? {
        Self.lines(of: text).last { $0.start <= selection.lowerBound }
    }

    /// A character of the text the user edits, a Unicode scalar, with its
    /// marks, the list it's in and whether it's a marker's.
    struct EditedCharacter: Equatable {
        let scalar: Unicode.Scalar
        let marks: Formatting.Marks
        let item: FichaListItem?
        let isMarker: Bool
    }

    /// A line of the text the user edits.
    struct Line {
        /// Where it starts, in Unicode scalars from the text's start.
        let start: Int
        /// Its characters, without the line break after it.
        let characters: [EditedCharacter]
        /// The line break before it, or nil for the first line.
        let lineBreakBefore: EditedCharacter?

        /// Whether it starts an item: one of its characters is a marker's
        /// in a list.
        var startsItem: Bool {
            characters.contains { $0.isMarker && $0.item != nil }
        }

        /// The list it's in: its marker's, when it has one; else its first
        /// character's, or its line break's when it's empty, as a line
        /// break that ends an item leaves it; nil when it's in none.
        var item: FichaListItem? {
            if let marker = characters.first(where: { $0.isMarker && $0.item != nil }) {
                return marker.item
            }
            guard let first = characters.first else {
                return lineBreakBefore?.item
            }
            return first.item
        }

        /// Its characters without its markers', as the side's text has them.
        var text: [EditedCharacter] {
            characters.filter { !$0.isMarker }
        }

        /// How many of the characters it starts with are a marker's.
        var leadingMarkerCount: Int {
            characters.prefix { $0.isMarker }.count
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
            let isMarker = run[FichaListMarkerAttribute.self] == true
            for scalar in edited.unicodeScalars[run.range] {
                characters.append(EditedCharacter(scalar: scalar, marks: marks, item: item, isMarker: isMarker))
            }
        }
        var lines: [Line] = []
        var start = 0
        var lineBreak: EditedCharacter?
        for (place, character) in characters.enumerated() where character.scalar == "\n" {
            lines.append(Line(start: start, characters: Array(characters[start..<place]), lineBreakBefore: lineBreak))
            lineBreak = character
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

    /// The range of `text` from `start` up to `end`, in Unicode scalars
    /// from its start.
    private static func range(_ start: Int, _ end: Int, in text: AttributedString) -> Range<AttributedString.Index> {
        let scalars = text.unicodeScalars
        let lower = scalars.index(scalars.startIndex, offsetBy: start)
        return lower..<scalars.index(lower, offsetBy: end - start)
    }
}
