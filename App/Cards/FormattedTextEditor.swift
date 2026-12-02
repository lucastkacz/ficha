import AppKit
import FichaCore
import SwiftUI

/// The text of a card's side as the user edits it, in the card form or the
/// editor, and its selection, which the side's `FormattedTextEditor` and the
/// `FormattingBar` share. The view that holds it keeps it, as the fields the
/// user types into, and hands the state its plain text and formatting
/// (`reading`) each time it changes.
struct EditedSide {
    var text: AttributedString
    var selection = AttributedTextSelection()

    /// A side whose text is `text`, with its `formatting`, or none.
    init(text: String, formatting: Formatting?) {
        self.text = EditedText.attributedString(of: formatting, text: text)
    }

    /// Its plain text and formatting, as the state takes them.
    var reading: EditedText.Reading {
        EditedText.read(text)
    }

    /// The marks where the user types, which the bar shows: those of the
    /// text before the insertion point, or at the selection's start.
    var marks: Formatting.Marks {
        selection.typingAttributes(in: text)[FichaMarksAttribute.self] ?? Formatting.Marks()
    }

    /// The style of the list the line at the selection's start is an item
    /// of, or nil when it's no list's item.
    var listStyle: Formatting.ListStyle? {
        guard let line = lineAtSelection, line.markerLength > 0 else {
            return nil
        }
        return line.item?.style
    }

    /// Changes the marks of the selected text, each run's as `change` makes
    /// it, or those the user types next at the insertion point.
    mutating func changeMarks(_ change: (Formatting.Marks) -> Formatting.Marks) {
        var text = self.text
        var selection = self.selection
        text.transformAttributes(in: &selection) { container in
            EditedText.setMarks(change(container[FichaMarksAttribute.self] ?? Formatting.Marks()), in: &container)
        }
        self.text = text
        self.selection = selection
    }

    /// Makes the lines the selection touches items of a list of `style`,
    /// each starting with its marker, the list above them when they follow
    /// one of that style; or, when they all are already, makes them text
    /// again, without their markers.
    mutating func switchList(_ style: Formatting.ListStyle) {
        let lines = EditedText.lines(of: text)
        let selected = selectedOffsets
        let touched = lines.indices.filter {
            lines[$0].start <= selected.upperBound && lines[$0].end >= selected.lowerBound
        }
        guard let first = touched.first else { return }
        let isList = touched.allSatisfy { lines[$0].item?.style == style && lines[$0].markerLength > 0 }
        let above = first > 0 ? lines[first - 1].item : nil
        let item: FichaListItem
        if let above, above.style == style {
            item = above
        } else {
            item = FichaListItem(style: style, list: (lines.compactMap { $0.item?.list }.max() ?? -1) + 1)
        }
        let marker = AttributedString(
            EditedText.marker(of: style, number: 1),
            attributes: EditedText.attributes(of: Formatting.Marks(), in: item))
        var text = self.text
        var selection = self.selection
        text.transform(updating: &selection) { text in
            // From the last line up, so each line's place stays as it was
            // read. Each place is found again after each change, which
            // leaves no index of the text as it was valid.
            for index in touched.reversed() {
                let line = lines[index]
                if isList {
                    text[Self.range(line.start, line.end, in: text)][FichaListItemAttribute.self] = nil
                    text.removeSubrange(Self.range(line.start, line.start + line.markerLength, in: text))
                    if line.start > 0 {
                        text[Self.range(line.start - 1, line.start, in: text)][FichaListItemAttribute.self] = nil
                    }
                } else {
                    text.removeSubrange(Self.range(line.start, line.start + line.markerLength, in: text))
                    text.insert(marker, at: Self.range(line.start, line.start, in: text).lowerBound)
                    let length = marker.unicodeScalars.count + line.characters.count - line.markerLength
                    text[Self.range(line.start, line.start + length, in: text)][FichaListItemAttribute.self] = item
                    // The line break before it joins it to the item above,
                    // in the list too.
                    if line.start > 0, index != first || above == item {
                        text[Self.range(line.start - 1, line.start, in: text)][FichaListItemAttribute.self] = item
                    }
                }
            }
        }
        self.text = text
        self.selection = selection
        numberItems()
    }

    /// Starts a new item of the list the line at the insertion point is an
    /// item of, after it, as Option-Return does in a list, and returns
    /// whether it did: not in a line that's no list's item.
    mutating func startItem() -> Bool {
        guard let line = lineAtSelection, let item = line.item, line.markerLength > 0 else {
            return false
        }
        let attributes = EditedText.attributes(of: Formatting.Marks(), in: item)
        var inserted = AttributedString("\n", attributes: attributes)
        inserted.append(AttributedString(EditedText.marker(of: item.style, number: 1), attributes: attributes))
        var text = self.text
        var selection = self.selection
        text.replaceSelection(&selection, with: inserted)
        self.text = text
        self.selection = selection
        numberItems()
        return true
    }

    /// Writes each numbered list's numbers again, from 1, where an item
    /// was added or taken out.
    private mutating func numberItems() {
        var numbered: [(line: EditedText.Line, number: Int)] = []
        var list: FichaListItem?
        var number = 0
        for line in EditedText.lines(of: text) {
            guard let item = line.item, line.markerLength > 0 else {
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
            let marker = String(String.UnicodeScalarView(line.characters.prefix(line.markerLength).map(\.scalar)))
            if item.style == .numbered, marker != EditedText.marker(of: .numbered, number: number) {
                numbered.append((line: line, number: number))
            }
        }
        guard !numbered.isEmpty else { return }
        var text = self.text
        var selection = self.selection
        text.transform(updating: &selection) { text in
            for (line, number) in numbered.reversed() {
                let marker = AttributedString(
                    EditedText.marker(of: .numbered, number: number),
                    attributes: EditedText.attributes(of: Formatting.Marks(), in: line.item))
                text.replaceSubrange(Self.range(line.start, line.start + line.markerLength, in: text), with: marker)
            }
        }
        self.text = text
        self.selection = selection
    }

    /// The line the selection starts in.
    private var lineAtSelection: EditedText.Line? {
        let offset = selectedOffsets.lowerBound
        return EditedText.lines(of: text).last { $0.start <= offset }
    }

    /// Where the selection starts and ends, in Unicode scalars from the
    /// text's start, as `EditedText.Line` counts.
    private var selectedOffsets: Range<Int> {
        let scalars = text.unicodeScalars
        switch selection.indices(in: text) {
        case .insertionPoint(let index):
            let offset = scalars.distance(from: scalars.startIndex, to: index)
            return offset..<offset
        case .ranges(let ranges):
            guard let first = ranges.ranges.first, let last = ranges.ranges.last else {
                return 0..<0
            }
            let lower = scalars.distance(from: scalars.startIndex, to: first.lowerBound)
            let upper = scalars.distance(from: scalars.startIndex, to: last.upperBound)
            return lower..<upper
        }
    }

    /// The range of `text` from `start` up to `end`, in Unicode scalars
    /// from its start.
    private static func range(_ start: Int, _ end: Int, in text: AttributedString) -> Range<AttributedString.Index> {
        let scalars = text.unicodeScalars
        let lower = scalars.index(scalars.startIndex, offsetBy: start)
        return lower..<scalars.index(lower, offsetBy: end - start)
    }
}

/// The front and the back as the user edits them.
struct EditedSides {
    var front: EditedSide
    var back: EditedSide

    subscript(side: CardSide) -> EditedSide {
        get {
            switch side {
            case .front: front
            case .back: back
            }
        }
        set {
            switch side {
            case .front: front = newValue
            case .back: back = newValue
            }
        }
    }
}

/// A side's text in the card form and the editor: a `TextEditor` over its
/// `AttributedString`, which keeps Ficha's marks alone
/// (`FichaTextFormatting`), with no formatting controls of the system's, so
/// the `FormattingBar` above the sides is the one way to format it. Return
/// does what the form's or the editor's default button does, `submit`;
/// Option-Return starts a new line, and a new item in a list's; Escape does
/// what Close or Cancel does, `cancel`; and Tab and Shift-Tab move the focus
/// on and back, as in a text field, where a text view would type a tab. The
/// text follows its own direction (`alignedAsItReads(_:)`).
struct FormattedTextEditor: View {
    @Binding var side: EditedSide
    /// What VoiceOver names it: its row's label.
    let label: Text
    /// Its height, which scrolls what's taller.
    let height: CGFloat
    let submit: () -> Void
    let cancel: () -> Void

    var body: some View {
        TextEditor(text: $side.text, selection: $side.selection)
            .attributedTextFormattingDefinition(FichaTextFormatting())
            .textInputFormattingControlVisibility(.hidden, for: .all)
            .font(.system(size: EditedText.bodySize))
            .scrollContentBackground(.hidden)
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
            .frame(height: height)
            .background(.background, in: RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.separator)
            }
            .accessibilityLabel(label)
            .alignedAsItReads(String(side.text.characters))
            // Shift-Tab types the back tab, U+0019.
            .onKeyPress(keys: [.return, .escape, .tab, KeyEquivalent("\u{19}")], phases: .down) { press in
                switch press.key {
                case .return:
                    return pressReturn(press.modifiers)
                case .escape:
                    cancel()
                    return .handled
                default:
                    moveFocus(backward: press.key != .tab || press.modifiers.contains(.shift))
                    return .handled
                }
            }
    }

    /// Return, alone, submits; Option-Return starts a new line, which the
    /// text view types, or a new item in a list's line.
    private func pressReturn(_ modifiers: EventModifiers) -> KeyPress.Result {
        // Caps Lock, and the keypad's Enter, change nothing.
        let modifiers = modifiers.subtracting([.capsLock, .numericPad, .function])
        if modifiers.isEmpty {
            submit()
            return .handled
        }
        if modifiers == .option, side.startItem() {
            return .handled
        }
        return .ignored
    }

    /// Moves the focus to the next view in the window, or back to the one
    /// before, as Tab does in a text field: AppKit's key view loop, which
    /// SwiftUI's focusable views are in.
    private func moveFocus(backward: Bool) {
        guard let window = NSApp.keyWindow else { return }
        if backward {
            window.selectPreviousKeyView(nil)
        } else {
            window.selectNextKeyView(nil)
        }
    }
}

/// What the card form's and the editor's text keeps (ADR 0052): Ficha's
/// marks and lists, and the font and the color they show with, and nothing
/// else, such as an underline or a background, which pasting can bring.
nonisolated struct FichaTextFormatting: AttributedTextFormattingDefinition {
    nonisolated struct Scope: AttributeScope {
        let marks: FichaMarksAttribute
        let listItem: FichaListItemAttribute
        let font: AttributeScopes.SwiftUIAttributes.FontAttribute
        let foregroundColor: AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute
    }

    var body: some AttributedTextFormattingDefinition<Scope> {
        NoMarksAreNone()
    }
}

/// Marks that are none are no marks at all, as a run with none of Ficha's
/// has, so the editor's text holds the same for both.
private nonisolated struct NoMarksAreNone: AttributedTextValueConstraint {
    typealias Scope = FichaTextFormatting.Scope
    typealias AttributeKey = FichaMarksAttribute

    func constrain(_ container: inout Attributes) {
        if container[FichaMarksAttribute.self] == Formatting.Marks() {
            container[FichaMarksAttribute.self] = nil
        }
    }
}

/// The bar over the front and the back in the card form and the editor,
/// which formats the side the user last typed in, `side`: Bold (⌘B), Italic
/// (⌘I), the font, System, Serif, Rounded or Mono, the size, Title, Body or
/// Small, a color from the system's color panel, or none, and a bulleted
/// or numbered list. Each acts on the selected text, or on what the user
/// types next at the insertion point, as the bar of Notes does; and shows
/// the marks there.
struct FormattingBar: View {
    @Binding var side: EditedSide
    @Environment(\.self) private var environment

    var body: some View {
        let marks = side.marks
        let listStyle = side.listStyle
        HStack(spacing: 6) {
            Toggle(
                isOn: Binding(
                    get: { marks.isBold }, set: { isBold in side.changeMarks { $0.changing(isBold: isBold) } })
            ) {
                Image(systemName: "bold")
            }
            .keyboardShortcut("b")
            .accessibilityLabel(Text("Bold", comment: "The card form's and the editor's button that makes text bold."))
            .help(Text("Bold (⌘B)", comment: "The tooltip of the card form's and the editor's Bold button."))
            Toggle(
                isOn: Binding(
                    get: { marks.isItalic }, set: { isItalic in side.changeMarks { $0.changing(isItalic: isItalic) } })
            ) {
                Image(systemName: "italic")
            }
            .keyboardShortcut("i")
            .accessibilityLabel(
                Text("Italic", comment: "The card form's and the editor's button that puts text in italics."))
            .help(Text("Italic (⌘I)", comment: "The tooltip of the card form's and the editor's Italic button."))
            Picker(
                selection: Binding(get: { marks.font }, set: { font in side.changeMarks { $0.changing(font: font) } })
            ) {
                ForEach(Formatting.FontDesign.allCases, id: \.self) { font in
                    font.name
                        .tag(font)
                }
            } label: {
                Text("Font", comment: "The card form's and the editor's menu of the text's font, for VoiceOver.")
            }
            .labelsHidden()
            .fixedSize()
            Picker(
                selection: Binding(get: { marks.size }, set: { size in side.changeMarks { $0.changing(size: size) } })
            ) {
                ForEach(Formatting.TextSize.allCases, id: \.self) { size in
                    size.name
                        .tag(size)
                }
            } label: {
                Text("Text Size", comment: "The card form's and the editor's menu of the text's size, for VoiceOver.")
            }
            .labelsHidden()
            .fixedSize()
            colorPicker(marks)
            let noColor = Text(
                "No Color", comment: "The card form's and the editor's button that takes the text's color off.")
            Button {
                side.changeMarks { $0.changing(color: nil) }
            } label: {
                Image(systemName: "circle.slash")
            }
            .disabled(marks.color == nil)
            .accessibilityLabel(noColor)
            .help(noColor)
            Divider()
                .frame(height: 16)
            let bulletedList = Text(
                "Bulleted List",
                comment: "The card form's and the editor's button that makes lines a bulleted list, or text again.")
            Toggle(isOn: Binding(get: { listStyle == .bulleted }, set: { _ in side.switchList(.bulleted) })) {
                Image(systemName: "list.bullet")
            }
            .accessibilityLabel(bulletedList)
            .help(bulletedList)
            let numberedList = Text(
                "Numbered List",
                comment: "The card form's and the editor's button that makes lines a numbered list, or text again.")
            Toggle(isOn: Binding(get: { listStyle == .numbered }, set: { _ in side.switchList(.numbered) })) {
                Image(systemName: "list.number")
            }
            .accessibilityLabel(numberedList)
            .help(numberedList)
        }
        .toggleStyle(.button)
        .buttonStyle(.borderless)
        .controlSize(.small)
    }

    /// The color of the text, from the system's color panel, opaque.
    private func colorPicker(_ marks: Formatting.Marks) -> some View {
        let textColor = Text(
            "Text Color", comment: "The card form's and the editor's color well that colors the text, and its tooltip.")
        return ColorPicker(
            selection: Binding {
                marks.color?.swiftUIColor ?? .primary
            } set: { color in
                let picked = Formatting.Color(color.resolve(in: environment))
                side.changeMarks { $0.changing(color: picked) }
            },
            supportsOpacity: false
        ) {
            textColor
        }
        .labelsHidden()
        .help(textColor)
    }
}

extension Formatting.FontDesign {
    /// The font's name in the bar's menu (ADR 0052's words, provisional).
    fileprivate var name: Text {
        switch self {
        case .system: Text("System", comment: "In the card form's and the editor's font menu: the system's font.")
        case .serif: Text("Serif", comment: "In the card form's and the editor's font menu: the system's serif font.")
        case .rounded:
            Text("Rounded", comment: "In the card form's and the editor's font menu: the system's rounded font.")
        case .monospaced:
            Text("Mono", comment: "In the card form's and the editor's font menu: the system's monospaced font.")
        }
    }
}

extension Formatting.TextSize {
    /// The size's name in the bar's menu.
    fileprivate var name: Text {
        switch self {
        case .title: Text("Title", comment: "In the card form's and the editor's size menu: the largest text.")
        case .body: Text("Body", comment: "In the card form's and the editor's size menu: the usual text.")
        case .small: Text("Small", comment: "In the card form's and the editor's size menu: the smallest text.")
        }
    }
}
