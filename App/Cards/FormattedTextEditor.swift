import AppKit
import FichaCore
import FichaData
import SwiftUI

/// The text of a card's side as the user edits it, in the card form or the
/// editor, and its selection, which the side's `FormattedTextEditor` and the
/// `FormattingBar` share. The view that holds it keeps it, as the fields the
/// user types into, and hands the state its plain text and formatting
/// (`reading`) each time it changes, and before Add or Save. What a change
/// to it does, and what it reads as, is FichaData's `EditedText`: this keeps
/// the selection, SwiftUI's, which it hands there as offsets and back.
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
        edited.listStyle
    }

    /// Changes the marks of the selected text, each run's as `change` makes
    /// it, or those the user types next at the insertion point. The font and
    /// the color they show with follow (`FichaTextFormatting`).
    mutating func changeMarks(_ change: (Formatting.Marks) -> Formatting.Marks) {
        var text = self.text
        var selection = self.selection
        text.transformAttributes(in: &selection) { container in
            EditedText.setMarks(change(container[FichaMarksAttribute.self] ?? Formatting.Marks()), in: &container)
        }
        self.text = text
        self.selection = selection
    }

    /// Makes the lines the selection touches a list of `style`, or text
    /// again, as `EditedText.switchList(_:)` does.
    mutating func switchList(_ style: Formatting.ListStyle) {
        var edited = self.edited
        edited.switchList(style)
        take(edited)
    }

    /// Starts a new item of the list the line at the insertion point is an
    /// item of, as `EditedText.startItem()` does, and returns whether it did.
    mutating func startItem() -> Bool {
        var edited = self.edited
        guard edited.startItem() else {
            return false
        }
        take(edited)
        return true
    }

    /// Puts a line break in the selection's place, in the list the line is
    /// in, if any, as `EditedText.insertLineBreak()` does.
    mutating func insertLineBreak() {
        var edited = self.edited
        edited.insertLineBreak()
        take(edited)
    }

    /// Writes the lists' numbers and markers again, as
    /// `EditedText.numberItems()` does, when they're wrong, and else changes
    /// nothing, so that the text it changes, which comes back here, is left
    /// as it is.
    mutating func numberItems() {
        var edited = self.edited
        guard edited.needsNumbering else { return }
        edited.numberItems()
        take(edited)
    }

    /// The text and the selection as FichaData's `EditedText` takes them.
    private var edited: EditedText {
        EditedText(text: text, selection: selectedOffsets)
    }

    /// Takes the text and the selection `edited` made, with what the user
    /// types next in the list where the insertion point is, never in a
    /// marker.
    private mutating func take(_ edited: EditedText) {
        var typing = selection.typingAttributes(in: text)
        typing[FichaListMarkerAttribute.self] = nil
        typing[FichaListItemAttribute.self] = edited.listItemAtSelection
        text = edited.text
        let scalars = text.unicodeScalars
        let lower = scalars.index(scalars.startIndex, offsetBy: edited.selection.lowerBound)
        let upper = scalars.index(scalars.startIndex, offsetBy: edited.selection.upperBound)
        if lower == upper {
            selection = AttributedTextSelection(insertionPoint: lower, typingAttributes: typing)
        } else {
            selection = AttributedTextSelection(range: lower..<upper)
        }
    }

    /// Where the selection starts and ends, in Unicode scalars from the
    /// text's start, as `EditedText` counts.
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
/// `AttributedString`, which keeps Ficha's marks alone, and shows them as
/// they'll save (`FichaTextFormatting`), with no formatting controls of the
/// system's, so the `FormattingBar` above the sides is the one way to format
/// it. Return does what the form's or the editor's default button does,
/// `submit`; Option-Return and Shift-Return start a new line, and a new item
/// in a list's, and Control-Return a new line, in the item in a list's;
/// Escape does what Close or Cancel does, `cancel`; and Tab and
/// Shift-Tab move the focus on and back, as in a text field, where a text
/// view would type a tab. While an input method composes, as for an accent
/// or in Japanese, the text view's marked text, these keys go to it, which
/// commits or cancels the composition. As the user types, a numbered list's
/// numbers and the markers the user typed before or deleted part of are
/// repaired (`EditedText.numberItems()`). The text follows its own direction
/// (`alignedAsItReads(_:)`).
struct FormattedTextEditor: View {
    @Binding var side: EditedSide
    /// What VoiceOver names it: its row's label.
    let label: Text
    /// Its height at 100%, grown with the app's size, which scrolls what's
    /// taller.
    let height: CGFloat
    let submit: () -> Void
    let cancel: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    /// The app's size, which the text shows at.
    @Environment(\.appSize) private var appSize

    /// The marks' formatting, in the app's appearance and at its size.
    private var formatting: FichaTextFormatting {
        FichaTextFormatting(
            isDark: colorScheme == .dark, bodySize: appSize.scaled(FichaTextFormatting.normalBodySize))
    }

    var body: some View {
        TextEditor(text: $side.text, selection: $side.selection)
            .attributedTextFormattingDefinition(formatting)
            .textInputFormattingControlVisibility(.hidden, for: .all)
            .scaledFont(size: FichaTextFormatting.normalBodySize)
            .scrollContentBackground(.hidden)
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
            .frame(height: CGFloat(appSize.scaled(height)))
            .background(.background, in: RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.separator)
            }
            .accessibilityLabel(label)
            .alignedAsItReads(String(side.text.characters))
            // Shift-Tab types the back tab, U+0019.
            .onKeyPress(keys: [.return, .escape, .tab, KeyEquivalent("\u{19}")], phases: .down) { press in
                guard !isComposing else {
                    return .ignored
                }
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
            // Only when they're wrong, so the change it makes, which comes
            // back here, changes nothing more; never while an input method
            // composes, whose marked text a change would cut short.
            .onChange(of: side.text) {
                if !isComposing {
                    side.numberItems()
                }
            }
    }

    /// Whether an input method is composing in the text view that has the
    /// focus: it has marked text.
    private var isComposing: Bool {
        (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() == true
    }

    /// Return, alone, submits; Option-Return and Shift-Return start a new
    /// item in a list's line, and elsewhere a new line, as Control-Return
    /// does everywhere, which `EditedText` types: the text view would type
    /// U+2028 for Shift-Return and Control-Return. Its result names
    /// SwiftUI's `KeyPress`, since the render tool, which compiles this
    /// file, has a `KeyPress` of its own.
    private func pressReturn(_ modifiers: EventModifiers) -> SwiftUI.KeyPress.Result {
        // Only the modifiers a user holds down for a shortcut count: Caps
        // Lock, the keypad's Enter and the fn key change nothing. The fn
        // key's own member is deprecated, so it's left out by keeping these.
        let modifiers = modifiers.intersection([.shift, .control, .option, .command])
        if modifiers.isEmpty {
            submit()
            return .handled
        }
        if modifiers == .option || modifiers == .shift, side.startItem() {
            return .handled
        }
        if modifiers == .option || modifiers == .shift || modifiers == .control {
            side.insertLineBreak()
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
/// marks and lists, and the font and the color its marks show with, which
/// follow the marks alone, so that what the user sees is what the side
/// saves: a font or a color pasted, or put by a menu, without Ficha's marks
/// shows as the editor's own. Nothing else stays, such as an underline or a
/// background, which pasting can bring. In dark mode a color shows as its
/// night variant (`Formatting.Color.nightVariant`), as the review panel and
/// the Cards window show it, and the marks keep the color itself.
nonisolated struct FichaTextFormatting: AttributedTextFormattingDefinition {
    /// The size of the editor's text at Body at 100%, in points, as the card
    /// form's fields had it.
    static let normalBodySize: CGFloat = 13

    /// Whether the editor is in dark mode.
    let isDark: Bool
    /// The size of the editor's text at Body, in points, at the app's size.
    let bodySize: CGFloat

    nonisolated struct Scope: AttributeScope {
        let marks: FichaMarksAttribute
        let listItem: FichaListItemAttribute
        let listMarker: FichaListMarkerAttribute
        let font: AttributeScopes.SwiftUIAttributes.FontAttribute
        let foregroundColor: AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute
    }

    var body: some AttributedTextFormattingDefinition<Scope> {
        NoMarksAreNone()
        FontFollowsMarks(bodySize: bodySize)
        ColorFollowsMarks(isDark: isDark)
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

/// A run's font is its marks', or the editor's own when it has none, as
/// Apple's sample's `IngredientsAreGreen` makes a color follow an attribute.
private nonisolated struct FontFollowsMarks: AttributedTextValueConstraint {
    typealias Scope = FichaTextFormatting.Scope
    typealias AttributeKey = AttributeScopes.SwiftUIAttributes.FontAttribute

    /// The size of the editor's text at Body, in points.
    let bodySize: CGFloat

    func constrain(_ container: inout Attributes) {
        let marks = container[FichaMarksAttribute.self]
        container[AttributeScopes.SwiftUIAttributes.FontAttribute.self] = marks.map {
            $0.swiftUIFont(bodySize: bodySize, weight: .regular)
        }
    }
}

/// A run's color is its marks', its night variant in dark mode, or the
/// editor's own when they have none.
private nonisolated struct ColorFollowsMarks: AttributedTextValueConstraint {
    typealias Scope = FichaTextFormatting.Scope
    typealias AttributeKey = AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute

    /// Whether the editor is in dark mode.
    let isDark: Bool

    func constrain(_ container: inout Attributes) {
        let color = container[FichaMarksAttribute.self]?.color
        container[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] = color.map {
            (isDark ? $0.nightVariant : $0).swiftUIColor
        }
    }
}

/// The bar over the front and the back in the card form and the editor,
/// which formats the side the user last typed in, `side`: Bold (⌘B), Italic
/// (⌘I), the font, System, Serif, Rounded or Mono, the size, Title, Body or
/// Small, a color from the system's color panel, which opens beside the
/// Cards window and closes as the edit ends (`TextColorWell`), or none, and
/// a bulleted or numbered list. Each acts on the selected text, or on what the user
/// types next at the insertion point, as the bar of Notes does; and shows
/// the marks there. In one row, or in more where one doesn't fit: in two,
/// the marks, the font and the size, then the color and the lists; or, as
/// in the Cards window's detail at its narrowest, about 200 points, in
/// three, the marks, then the font and the size, then the color and the
/// lists, none wider than about 170 points at the small control size: two
/// buttons of about 24 points each, two menus of about 70 to 90 points, and
/// a color well of 44.
struct FormattingBar: View {
    @Binding var side: EditedSide

    // `ViewThatFits` shows one of its layouts alone, the first that fits,
    // so Bold's and Italic's shortcuts, ⌘B and ⌘I, which each layout has,
    // are the shown one's, once.
    var body: some View {
        let marks = side.marks
        let listStyle = side.listStyle
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                boldAndItalic(marks)
                fontAndSize(marks)
                colorAndLists(marks, listStyle: listStyle)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    boldAndItalic(marks)
                    fontAndSize(marks)
                }
                HStack(spacing: 6) {
                    colorAndLists(marks, listStyle: listStyle)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    boldAndItalic(marks)
                }
                HStack(spacing: 6) {
                    fontAndSize(marks)
                }
                HStack(spacing: 6) {
                    colorAndLists(marks, listStyle: listStyle)
                }
            }
        }
        .toggleStyle(.button)
        .buttonStyle(.borderless)
        .smallControlsAtTheAppSize()
    }

    /// Bold and Italic.
    @ViewBuilder
    private func boldAndItalic(_ marks: Formatting.Marks) -> some View {
        Toggle(
            isOn: Binding(get: { marks.isBold }, set: { isBold in side.changeMarks { $0.changing(isBold: isBold) } })
        ) {
            Image(systemName: "bold")
        }
        .keyboardShortcut("b")
        .accessibilityLabel(Text("Bold", comment: "The card form's and the editor's button that makes text bold."))
        .help(Text("Bold (⌘B)", comment: "The tooltip of the card form's and the editor's Bold button."))
        let italic = Text("Italic", comment: "The card form's and the editor's button that puts text in italics.")
        Toggle(
            isOn: Binding(
                get: { marks.isItalic }, set: { isItalic in side.changeMarks { $0.changing(isItalic: isItalic) } })
        ) {
            Image(systemName: "italic")
        }
        .keyboardShortcut("i")
        .accessibilityLabel(italic)
        .help(Text("Italic (⌘I)", comment: "The tooltip of the card form's and the editor's Italic button."))
    }

    /// The font and the size.
    @ViewBuilder
    private func fontAndSize(_ marks: Formatting.Marks) -> some View {
        Picker(selection: Binding(get: { marks.font }, set: { font in side.changeMarks { $0.changing(font: font) } })) {
            ForEach(Formatting.FontDesign.allCases, id: \.self) { font in
                font.name
                    .tag(font)
            }
        } label: {
            Text("Font", comment: "The card form's and the editor's menu of the text's font, for VoiceOver.")
        }
        .labelsHidden()
        .fixedSize()
        Picker(selection: Binding(get: { marks.size }, set: { size in side.changeMarks { $0.changing(size: size) } })) {
            ForEach(Formatting.TextSize.allCases, id: \.self) { size in
                size.name
                    .tag(size)
            }
        } label: {
            Text("Text Size", comment: "The card form's and the editor's menu of the text's size, for VoiceOver.")
        }
        .labelsHidden()
        .fixedSize()
    }

    /// The color, No Color, and the two lists.
    @ViewBuilder
    private func colorAndLists(_ marks: Formatting.Marks, listStyle: Formatting.ListStyle?) -> some View {
        colorWell(marks)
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
            .scaledFrame(height: 16)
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

    /// The color of the text, from the system's color panel, opaque, which
    /// opens beside the Cards window (`TextColorWell`).
    private func colorWell(_ marks: Formatting.Marks) -> some View {
        let textColor = Text(
            "Text Color", comment: "The card form's and the editor's color well that colors the text, and its tooltip.")
        return TextColorWell(color: marks.color) { picked in
            side.changeMarks { $0.changing(color: picked) }
        }
        .scaledFrame(width: 44, height: 20)
        .accessibilityLabel(textColor)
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
