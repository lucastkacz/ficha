import FichaCore
import FichaData
import SwiftUI

extension View {
    /// The Cards window's way to create cards: New Card in its toolbar, and
    /// ⌘N, which open the card form on a new card, and the form itself, a
    /// sheet over the window while `state` has it open. `failure` is the alert
    /// over the sheet.
    func creatingCards(_ state: Binding<CardsWindowState>, failure: Binding<Failure?>) -> some View {
        modifier(CreatingCards(state: state, failure: failure))
    }
}

/// New Card, ⌘N and the card form's sheet, as `creatingCards` says.
private struct CreatingCards: ViewModifier {
    @Binding var state: CardsWindowState
    let failure: Binding<Failure?>

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        state.openNewCardForm()
                    } label: {
                        Label {
                            Text("New Card", comment: "The Cards window's toolbar button that opens the card form.")
                        } icon: {
                            Image(systemName: "plus")
                        }
                    }
                    .help(
                        Text(
                            "New Card (⌘N)",
                            comment: "The tooltip of the Cards window's toolbar button that opens the card form."))
                }
            }
            .background {
                // ⌘N, as ⌘F, works through a hidden button: the app has no
                // main menu, whose File menu would hold it.
                Button {
                    state.openNewCardForm()
                } label: {
                    Text("New Card", comment: "A hidden button of the Cards window: ⌘N, which opens the card form.")
                }
                .keyboardShortcut("n")
                .hidden()
            }
            .sheetWithinWindow(
                isPresented: Binding(get: { state.cardForm != nil }, set: { if !$0 { state.closeCardForm() } })
            ) { maximumHeight in
                CardFormSheet(state: $state, maximumHeight: maximumHeight, failure: failure)
            }
    }
}

/// The card form, a sheet over the Cards window: the deck the card goes to,
/// which starts as `CardsWindowState` says, with New Deck… to name one in the
/// New Deck sheet (`NewDeckSheet.swift`), the formatting bar
/// (`FormattingBar`), which formats the side the user last typed in, a front
/// and a back, each with its text and its formatting (`FormattedTextEditor`),
/// an image and a sound, dragged or pasted under it, an image also with ⌘V in
/// its text while the clipboard holds no text, and Both ways. No type, no tags
/// and no source: the card it adds has none of them (#538, #607). Add saves
/// the card and keeps the form open, with the front and the back cleared, their
/// formatting too, for the next one, as Anki's Add window does; Return adds
/// too, Option-Return and Shift-Return start a new line, or a new item in a
/// list, and Escape closes, as Close does. While the front repeats another
/// card's, the form says so under it, with Show Card (⌘R), which sets the form
/// aside, as it is, until it's opened the same way again, and selects that
/// card in the window. Each field reaches the sheet's trailing margin, as
/// Close and Add do, at every size (#676). A form taller than the window
/// scrolls above Close and Add. `CardsWindowState` decides what the form
/// holds after each change, whether Add is on and what it warns about; the
/// sheet draws it, keeps which field has the focus, and keeps the text the
/// user types in each side, which it hands the state as the side's plain
/// text and formatting each time it changes, and again as Add adds. When a
/// card can't be added, an alert says why, and the fields stay as the user
/// left them.
private struct CardFormSheet: View {
    @Binding var state: CardsWindowState
    /// The tallest the sheet gets, as `sheetWithinWindow` hands it.
    let maximumHeight: CGFloat
    /// What couldn't be saved, as the alert over the sheet says it.
    let failure: Binding<Failure?>
    /// The front and the back as the user types them.
    @State private var sides: EditedSides
    /// The side whose text has the focus.
    @FocusState private var focusedText: CardSide?
    /// The side the bar formats: the one the user last typed in.
    @State private var barSide = CardSide.front
    /// The part of the form that has the focus, which it scrolls to.
    @FocusedValue(\.cardFormPart) private var focusedPart
    /// The space between the form's parts, and around them.
    private let spacing: CGFloat = 16
    private let padding: CGFloat = 20
    /// The sheet's width at 100%, which grows with the app's size.
    private let width: CGFloat = 460
    /// The width each row's label takes, measured: the widest label's, so
    /// that the labels line up at their trailing edge and the fields at
    /// their leading one, each to the sheet's trailing margin (#676). A
    /// `Grid` gave its column of fields no more than its cells' ideal
    /// width, whatever width it was offered.
    @State private var labelWidths: [String: CGFloat] = [:]
    /// The width the scroll view shows, a scroll bar left out, which a
    /// mouse can keep in sight, once it's known: what scrolls is as wide,
    /// since the scroll view offers it no width of its own.
    @State private var shownWidth: CGFloat?
    /// The height of Close and Add at 100%, which stay in view under what
    /// scrolls, and grow with the app's size above it.
    private let buttonsHeight: CGFloat = 28
    /// The app's size, which Close and Add grow with.
    @Environment(\.appSize) private var appSize
    /// The space Close and Add keep under what scrolls: their height, grown
    /// with the app's size above 100%, and the padding below them.
    private var buttonsSpace: CGFloat {
        padding + max(buttonsHeight, CGFloat(appSize.scaled(buttonsHeight)))
    }

    init(state: Binding<CardsWindowState>, maximumHeight: CGFloat, failure: Binding<Failure?>) {
        _state = state
        self.maximumHeight = maximumHeight
        self.failure = failure
        // The form as Show Card set it aside, or a new one.
        let draft = state.wrappedValue.cardForm?.draft ?? CardsWindowState.CardForm.Draft()
        _sides = State(initialValue: EditedSides(draft))
    }

    var body: some View {
        if let form = state.cardForm {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: spacing) {
                                Text("New Card", comment: "The title of the Cards window's card form.")
                                    .scaledFont(.headline)
                                fields(form)
                            }
                            .frame(width: shownWidth.map { $0 - 2 * padding }, alignment: .leading)
                            .padding([.horizontal, .top], padding)
                            .padding(.bottom, spacing)
                        }
                        .onScrollGeometryChange(for: CGFloat.self) { geometry in
                            geometry.containerSize.width
                        } action: { _, width in
                            shownWidth = width
                        }
                        .frame(maxHeight: maximumHeight - buttonsSpace)
                        .fixedSize(horizontal: false, vertical: true)
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollBarOnlyWhenItOverflows()
                        // Tab, and Add going back to the front, can reach a
                        // part out of view.
                        .onChange(of: focusedPart) {
                            if let focusedPart {
                                proxy.scrollTo(focusedPart)
                            }
                        }
                    }
                    footer(form)
                        .padding([.horizontal, .bottom], padding)
                }
                .scaledFrame(width: width)
            }
            .fixedSize(horizontal: false, vertical: true)
            .onAppear {
                focusedText = .front
            }
            // Back to the front, cleared, for the next card.
            .onChange(of: form.addedCards.count) {
                sides = EditedSides(form.draft)
                focusedText = .front
            }
            .onChange(of: sides.front.text) {
                takeSide(.front)
            }
            .onChange(of: sides.back.text) {
                takeSide(.back)
            }
            .onChange(of: focusedText) {
                if let focusedText {
                    barSide = focusedText
                }
            }
            .failureAlert(failure)
            .newDeckSheet(for: .form, $state)
        }
    }

    private func fields(_ form: CardsWindowState.CardForm) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            let deckLabel = Text("Deck", comment: "In the Cards window's card form, the label of the card's deck.")
            row("deck", deckLabel) {
                DeckPicker(
                    deck: form.draft.deck, decks: state.deckFieldChoices(.form), label: deckLabel, fillsItsRow: true
                ) { deck in
                    draft(\.deck).wrappedValue = deck
                } newDeck: {
                    state.askForNewDeck(in: .form)
                }
                .cardFormPart(.deck)
            }
            row("bar", nil) {
                FormattingBar(side: $sides[barSide])
            }
            let frontLabel = Text("Front", comment: "In the Cards window's card form, the label of the card's front.")
            row("front", frontLabel) {
                VStack(alignment: .leading, spacing: 6) {
                    sideEditor(.front, label: frontLabel, height: 56)
                        .cardFormPart(.text(.front))
                        .pastesImages(while: focusedPart == .text(.front)) { image in
                            state.putImageInForm(image, on: .front)
                        }
                    if let warning = form.frontWarning {
                        FrontWarningView(warning: warning) {
                            state.showRepeatedCard()
                        }
                    }
                    imageWell(on: .front, of: form)
                    soundWell(on: .front, of: form)
                }
            }
            let backLabel = Text("Back", comment: "In the Cards window's card form, the label of the card's back.")
            row("back", backLabel) {
                VStack(alignment: .leading, spacing: 6) {
                    sideEditor(.back, label: backLabel, height: 112)
                        .cardFormPart(.text(.back))
                        .pastesImages(while: focusedPart == .text(.back)) { image in
                            state.putImageInForm(image, on: .back)
                        }
                    imageWell(on: .back, of: form)
                    soundWell(on: .back, of: form)
                }
            }
            row("bothWays", BothWaysToggle.label) {
                BothWaysToggle(bothWays: draft(\.bothWays))
                    .cardFormPart(.bothWays)
            }
        }
    }

    /// A row of the form: its label, secondary, at the trailing edge of the
    /// labels' width, or that width empty with none, then `field`, which
    /// fills the rest of the row, to the sheet's trailing margin, at its
    /// leading side. `id` names the label among those measured.
    private func row<Field: View>(_ id: String, _ label: Text?, @ViewBuilder field: () -> Field) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Group {
                if let label {
                    label
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.size.width
                        } action: { width in
                            labelWidths[id] = width
                        }
                } else {
                    Color.clear
                        .frame(height: 0)
                }
            }
            .frame(width: labelWidths.values.max(), alignment: .trailing)
            field()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The text of `side`, named `label` for VoiceOver, `height` tall, whose
    /// Return adds and Escape closes, as the default button and Close do,
    /// since a focused text view keeps them from reaching them.
    private func sideEditor(_ side: CardSide, label: Text, height: CGFloat) -> some View {
        FormattedTextEditor(side: $sides[side], label: label, height: height) {
            add()
        } cancel: {
            state.closeCardForm()
        }
        .focused($focusedText, equals: side)
    }

    /// Hands the state the plain text and formatting of `side`, as the user
    /// typed or formatted it.
    private func takeSide(_ side: CardSide) {
        guard var draft = state.cardForm?.draft else { return }
        let reading = sides[side].reading
        switch side {
        case .front:
            draft.front.text = reading.text
            draft.front.formatting = reading.formatting
        case .back:
            draft.back.text = reading.text
            draft.back.formatting = reading.formatting
        }
        state.changeDraft(draft)
    }

    /// Adds the card, once the state holds both sides as the user left
    /// them, so that a change the sides' `onChange` hasn't handed it yet
    /// still goes in, the formatting with its text.
    private func add() {
        takeSide(.front)
        takeSide(.back)
        state.addCard()
    }

    /// The last card added, Close and Add.
    private func footer(_ form: CardsWindowState.CardForm) -> some View {
        HStack(alignment: .firstTextBaseline) {
            if let added = form.addedCards.last {
                Label {
                    Text(
                        "Added “\(added.front)”",
                        comment: "In the Cards window's card form, after Add, with the front of the card it added.")
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                state.closeCardForm()
            } label: {
                Text("Close", comment: "The button that closes the Cards window's card form.")
            }
            .keyboardShortcut(.cancelAction)
            Button {
                add()
            } label: {
                Text("Add", comment: "The button of the Cards window's card form that saves the card.")
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!form.canAdd)
        }
    }

    /// The place for the image on `side` of the card the form makes.
    private func imageWell(on side: CardSide, of form: CardsWindowState.CardForm) -> some View {
        ImageWell(
            image: side == .front ? form.draft.front.image : form.draft.back.image, images: state.images
        ) { dropped in
            state.putImageInForm(dropped, on: side)
        } remove: {
            state.removeImageFromForm(on: side)
        }
        .cardFormPart(.image(side))
    }

    /// The place for the sound on `side` of the card the form makes.
    private func soundWell(on side: CardSide, of form: CardsWindowState.CardForm) -> some View {
        SoundWell(
            sound: side == .front ? form.draft.front.sound : form.draft.back.sound, sounds: state.sounds,
            isComingIn: form.isSoundComingIn(on: side), isPlaying: state.isPlaying(at: .form(side))
        ) {
            state.playOrStopSound(at: .form(side))
        } put: { file in
            convert(state.putSoundInForm(file, on: side), for: $state)
        } remove: {
            state.removeSoundFromForm(on: side)
        }
        .cardFormPart(.sound(side))
    }

    /// A field of the form's draft, which the state changes as the user types.
    private func draft<Value>(_ field: WritableKeyPath<CardsWindowState.CardForm.Draft, Value>) -> Binding<Value> {
        Binding {
            // The form is open while the sheet shows it.
            (state.cardForm?.draft ?? CardsWindowState.CardForm.Draft())[keyPath: field]
        } set: { value in
            guard var draft = state.cardForm?.draft else { return }
            draft[keyPath: field] = value
            state.changeDraft(draft)
        }
    }
}

/// A part of the card form that takes the focus, which the form scrolls to
/// when it does.
private enum CardFormPart: Hashable {
    case deck
    case text(CardSide)
    case image(CardSide)
    case sound(CardSide)
    case bothWays
}

extension EditedSides {
    /// The front and the back as `draft` holds them.
    fileprivate init(_ draft: CardsWindowState.CardForm.Draft) {
        self.init(
            front: EditedSide(text: draft.front.text, formatting: draft.front.formatting),
            back: EditedSide(text: draft.back.text, formatting: draft.back.formatting))
    }
}

extension FocusedValues {
    /// The part of the card form that has the focus, or a view in it.
    @Entry fileprivate var cardFormPart: CardFormPart?
}

extension View {
    /// Marks the view as `part` of the card form, for the form to scroll to
    /// it once it, or a view in it, has the focus.
    fileprivate func cardFormPart(_ part: CardFormPart) -> some View {
        id(part)
            .focusedValue(\.cardFormPart, part)
    }
}

/// What the card form says under the front: the card whose front it repeats,
/// with Show Card, or that it couldn't check.
private struct FrontWarningView: View {
    let warning: CardsWindowState.CardForm.FrontWarning
    /// Shows the card it repeats in the window.
    let show: () -> Void

    var body: some View {
        switch warning {
        case .repeats(let card):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text(
                    "Another card has this front: “\(card.front)”.",
                    comment:
                        "In the Cards window's card form, under a front that repeats another card's, with its front."
                )
                .lineLimit(2)
                Button(action: show) {
                    Text(
                        "Show Card",
                        comment: "In the Cards window's card form: closes it and selects the card the front repeats.")
                }
                .buttonStyle(.link)
                .keyboardShortcut("r")
                .help(
                    Text(
                        "Show Card (⌘R)",
                        comment: "The tooltip of the card form's button that shows the card the front repeats."))
            }
            .scaledFont(.callout)
        case .uncheckable(let error):
            Label {
                Text(
                    "Couldn't check whether another card has this front. \(error.localizedDescription)",
                    comment: "In the Cards window's card form, under the front, with why it couldn't be checked.")
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
            .scaledFont(.callout)
            .foregroundStyle(.secondary)
        }
    }
}
