import AppKit
import FichaCore
import FichaData
import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// Import Cards…'s sheet over the view while the window `state` runs
    /// shows it, with `failure` as the alert over it (#674).
    func importCardsSheet(_ state: Binding<CardsWindowState>, failure: Binding<Failure?>) -> some View {
        sheetWithinWindow(
            isPresented: Binding(
                get: { state.wrappedValue.importSheet != nil },
                set: { if !$0 { state.wrappedValue.cancelQuestion() } })
        ) { maximumHeight in
            if let sheet = state.wrappedValue.importSheet {
                ImportCardsSheet(sheet: sheet, state: state, maximumHeight: maximumHeight)
                    .failureAlert(failure)
            }
        }
    }
}

/// Import Cards…'s sheet (#674, ADR 0058), as the desktop mock draws it:
/// "Import Cards into Mis palabras", then a box that takes a text file
/// dropped on it, Choose File…, which opens an open panel for
/// comma-separated, tab-separated and plain text, and Paste, ⌘V, which
/// pastes the pasteboard's text; once it has text, in the box's place, its
/// cards as tiles, a card the user already has dimmed, and the chosen one
/// whole beside them, with First row is titles and Swap, how many cards it
/// holds and where they're from, how many are new and how many the user
/// has, the deck's finish date with them, and the lines left out behind a
/// disclosure. Under it, Choose File… and Paste stay, to take another text,
/// beside Cancel, esc, and Import N Cards, ↩, off while none would come
/// in. A text that brings no card says why under the box. FichaData's
/// `CardsImport` decides all of it (`CardsWindowImportCards.swift`).
struct ImportCardsSheet: View {
    let sheet: CardsImport
    @Binding var state: CardsWindowState
    /// The tallest the sheet can be, within the window.
    let maximumHeight: CGFloat
    /// Whether the open panel shows, after Choose File….
    @State private var isChoosingFile = false
    /// Whether the lines left out show, under their disclosure.
    @State private var showsLeftOut = false
    /// Whether a file is dragged over the box.
    @State private var isTargeted = false
    @Environment(\.appSize) private var appSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(
                "Import Cards into \(Deck.shownName(sheet.deck))",
                comment: "The title of the Cards window's Import Cards… sheet, with the deck the cards come into."
            )
            .scaledFont(.title3, weight: .semibold)
            if let preview = sheet.preview {
                previewContent(preview)
                    .overlay {
                        if sheet.isReading {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
            } else {
                box
            }
            if let problem = sheet.problem {
                Label {
                    Text(verbatim: problem.localizedDescription)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .scaledFont(.callout)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
            }
            buttons
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .scaledFrame(minWidth: 640, idealWidth: 720, alignment: .leading)
        .frame(maxHeight: maximumHeight)
        .fileImporter(
            isPresented: $isChoosingFile, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText]
        ) { result in
            if case .success(let file) = result {
                run(state.readCardsFile(file))
            }
        }
    }

    /// The box the sheet shows until it has text: a file dropped on it, or
    /// the two buttons under it, give it one.
    private var box: some View {
        VStack(spacing: 10) {
            if sheet.isReading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: "tablecells")
                    .scaledFont(size: 32)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(
                    "Drop a CSV, TSV or text file here, or paste rows from a spreadsheet.",
                    comment: "In the box of the Cards window's Import Cards… sheet, before it has a text to read."
                )
                .scaledFont(.body)
                .multilineTextAlignment(.center)
                Text(
                    "Each line is a card: its front, then its back, separated by a tab, a comma or a semicolon.",
                    comment: "In the box of the Cards window's Import Cards… sheet, under what it takes."
                )
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .scaledFrame(minHeight: 200)
        .background(boxFill, in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .foregroundStyle(isTargeted ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator))
        }
        .dropDestination(for: URL.self) { files, _ in
            guard let file = files.first else { return false }
            run(state.readCardsFile(file))
            return true
        } isTargeted: { isTargeted in
            self.isTargeted = isTargeted
        }
    }

    /// The box's fill: the accent's, faint, while a file is dragged over it.
    private var boxFill: AnyShapeStyle {
        isTargeted ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.fill.quaternary)
    }

    /// The text's cards, once read, in the box's place: the tiles beside the
    /// chosen card, the switches and the counts.
    @ViewBuilder
    private func previewContent(_ preview: CardsImport.Preview) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ScrollView {
                FichaDeckGrid(
                    tiles: preview.tiles, chosenIndex: preview.chosenIndex, images: preview.tileImages,
                    label: Text(
                        "Cards to import",
                        comment: "What VoiceOver names the grid of cards in the Cards window's Import Cards… sheet."),
                    yours: preview.yours
                ) { index in
                    state.chooseImportCard(index)
                } move: { move, perRow in
                    state.moveImportChoice(move, tilesPerRow: perRow)
                }
                .padding(4)
            }
            .scrollBarOnlyWhenItOverflows()
            .frame(maxWidth: .infinity)
            if let card = preview.chosenCard {
                VStack(alignment: .leading, spacing: 6) {
                    if let chosen = preview.chosenIndex, preview.yours.contains(chosen) {
                        FichaDeckGrid.alreadyYours
                            .scaledFont(.callout)
                            .foregroundStyle(.secondary)
                    }
                    FichaDeckCardView(card: card, margin: 0, imageHeight: 200) { _ in nil }
                }
                .scaledFrame(width: 260)
            }
        }
        .scaledFrame(minHeight: 220)
        HStack(spacing: 16) {
            Toggle(
                isOn: Binding(get: { sheet.firstRowIsTitles }, set: { state.setFirstRowIsTitles($0) })
            ) {
                Text(
                    "First row is titles",
                    comment: """
                        A switch of the Cards window's Import Cards… sheet: the text's first row names its columns, \
                        so it doesn't come in as a card.
                        """)
            }
            Toggle(isOn: Binding(get: { sheet.isSwapped }, set: { state.setImportSwapped($0) })) {
                Text(
                    "Swap front and back",
                    comment: "A switch of the Cards window's Import Cards… sheet: the second column is the front.")
            }
        }
        .toggleStyle(.checkbox)
        .scaledFont(.body)
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: sourceLine(preview))
            Text(verbatim: countLine(preview))
                .foregroundStyle(.secondary)
            if let finish = preview.finish {
                Text(
                    "With them, \(Deck.shownName(sheet.deck)) is on track for \(finish.text).",
                    comment: """
                        In the Cards window's Import Cards… sheet, under its cards: when the deck's cards will all \
                        be met at the user's pace, once the new ones come in.
                        """
                )
                .foregroundStyle(.secondary)
            }
            if !preview.leftOut.isEmpty {
                DisclosureGroup(isExpanded: $showsLeftOut) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(preview.leftOut, id: \.line) { line in
                            Text(verbatim: line.text)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } label: {
                    Text(
                        "\(preview.leftOut.count) lines left out",
                        comment: """
                            In the Cards window's Import Cards… sheet: a disclosure that shows the lines of the text \
                            that make no card, each with why.
                            """)
                }
            }
        }
        .scaledFont(.callout)
    }

    /// Choose File… and Paste, which give the sheet a text, or another,
    /// then Cancel and Import N Cards.
    private var buttons: some View {
        HStack {
            Button {
                isChoosingFile = true
            } label: {
                Text(
                    "Choose File…",
                    comment: """
                        A button of the Cards window's Import Cards… sheet: it opens an open panel for a CSV, TSV or \
                        text file of cards.
                        """)
            }
            Button {
                run(state.readPastedCards(NSPasteboard.general.string(forType: .string) ?? ""))
            } label: {
                KeyLabel(
                    title: Text(
                        "Paste Text",
                        comment: """
                            A button of the Cards window's Import Cards… sheet: it reads the pasteboard's text, such \
                            as rows copied from a spreadsheet.
                            """),
                    key: "⌘V")
            }
            .keyboardShortcut("v")
            Spacer()
            Button {
                state.cancelQuestion()
            } label: {
                KeyLabel(
                    title: Text("Cancel"),
                    key: String(localized: "esc", comment: "The Esc key's name, next to the button it presses."))
            }
            .keyboardShortcut(.cancelAction)
            Button {
                _ = state.importChosenCards()
            } label: {
                KeyLabel(
                    title: Text(
                        "Import \(sheet.preview?.newCount ?? 0) Cards",
                        comment: """
                            The button of the Cards window's Import Cards… sheet that brings the text's new cards \
                            into the deck, with how many.
                            """),
                    key: "↩")
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(!sheet.canImport)
        }
    }

    /// "42 cards in palabras.csv", or "42 cards · pasted text".
    private func sourceLine(_ preview: CardsImport.Preview) -> String {
        switch preview.source {
        case .file(let name):
            String(
                localized: "\(preview.cardCount) cards in \(name)",
                comment: """
                    In the Cards window's Import Cards… sheet, under its cards: how many cards the text holds, and \
                    the file's name.
                    """)
        case .pasted:
            String(
                localized: "\(preview.cardCount) cards · pasted text",
                comment: """
                    In the Cards window's Import Cards… sheet, under its cards: how many cards the pasted text holds.
                    """)
        }
    }

    /// "39 new · 3 you already have".
    private func countLine(_ preview: CardsImport.Preview) -> String {
        guard preview.yoursCount > 0 else {
            return String(
                localized: "\(preview.newCount) new",
                comment: """
                    In the Cards window's Import Cards… sheet, under its cards: how many come in, while none repeats \
                    a card the user already has.
                    """)
        }
        return String(
            localized: "\(preview.newCount) new · \(preview.yoursCount) you already have",
            comment: """
                In the Cards window's Import Cards… sheet, under its cards: how many come in, and how many repeat \
                cards the user already has, which stay as they are.
                """)
    }

    /// Runs `work`, which the state started, away from the main actor, and
    /// hands what it read back to the state.
    private func run(_ work: CardsTextWork?) {
        guard let work else { return }
        Task {
            state.finishCardsText(await readAwayFromTheMainActor(work))
        }
    }
}

/// What `work` read, read away from the main actor: a big file takes a while,
/// while the window goes on answering.
@concurrent
private func readAwayFromTheMainActor(_ work: CardsTextWork) async -> CardsTextWork.Done {
    await work.run()
}

extension LeftOutLine {
    /// The line and why it makes no card, as Import Cards…'s sheet lists it:
    /// "Line 17 has no back."
    fileprivate var text: String {
        switch reason {
        case .oneColumn:
            String(
                localized: "Line \(line) has one column, with no back.",
                comment: "In Import Cards…'s lines left out: a line with no separator.")
        case .blankFront:
            String(
                localized: "Line \(line) has no front.",
                comment: "In Import Cards…'s lines left out: a line whose front is blank.")
        case .blankBack:
            String(
                localized: "Line \(line) has no back.",
                comment: "In Import Cards…'s lines left out: a line whose back is blank.")
        case .unknownType(let type):
            String(
                localized: "Line \(line) names a card type Ficha doesn't have, “\(type)”.",
                comment: "In Import Cards…'s lines left out: a line whose Type column names no type.")
        case .unclosedQuote:
            String(
                localized: "Line \(line) opens a quote it never closes.",
                comment: "In Import Cards…'s lines left out: a line whose quoted field never ends.")
        case .strayQuote:
            String(
                localized: "Line \(line) has a quote inside a quoted field that isn't doubled.",
                comment: "In Import Cards…'s lines left out: a line with a stray quote.")
        case .missingImage(let name), .notAnImage(let name):
            String(
                localized: "Line \(line) has a side with only an image, “\(name)”, and images don't come in.",
                comment: "In Import Cards…'s lines left out: a line whose side is only an image, which a text lacks.")
        case .missingSound(let name), .notASound(let name):
            String(
                localized: "Line \(line) has a side with only a sound, “\(name)”, and sounds don't come in.",
                comment: "In Import Cards…'s lines left out: a line whose side is only a sound, which a text lacks.")
        }
    }
}
