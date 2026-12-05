import FichaCore
import FichaData
import SwiftUI

extension View {
    /// The Change Deck sheet over the view while the window `state` runs asks
    /// which deck the selected cards move to, or are put in too, with
    /// `failure` as the alert over it.
    func changeDeckSheet(_ state: Binding<CardsWindowState>, failure: Binding<Failure?>) -> some View {
        sheet(
            isPresented: Binding(
                get: { state.wrappedValue.deckChange != nil },
                set: { if !$0 { state.wrappedValue.cancelQuestion() } })
        ) {
            ChangeDeckSheet(state: state, failure: failure)
        }
    }
}

/// The sheet Change Deck… opens: every deck, Default first, each by its whole
/// name, as “Idiomas › Inglés” for a deck in a folder (ADR 0052), in which
/// Lucas picks the deck the selected cards move to, with the arrow keys or a
/// click, and Move, or Return, moves them there. New Deck…, or ⌘N, asks for a
/// new deck's name in the sheet's place, and OK, or Return, lists it,
/// chosen, for Move to make it as it moves the cards; Cancel, or Escape, goes
/// back to the list. `CardsWindowState` decides what the list holds and what
/// OK and Move take (`CardsWindowDecks.swift`). Add to Deck… opens it in its
/// add mode, titled Add to Deck, on no deck, with Add in Move's place, which
/// puts the cards in the deck chosen too, where they are (#622).
struct ChangeDeckSheet: View {
    @Binding var state: CardsWindowState
    /// What couldn't be saved, as the alert over the sheet says it.
    let failure: Binding<Failure?>
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isListFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if state.deckChange?.isNamingNewDeck == true {
                naming
            } else {
                choosing
            }
        }
        .padding(20)
        .scaledFrame(width: 360)
        .failureAlert(failure)
    }

    /// Whether the sheet asks in its add mode, for Add to Deck….
    private var isAdding: Bool {
        state.deckChange?.mode == .add
    }

    /// The list of decks, with New Deck…, Cancel and Move, or Add.
    @ViewBuilder
    private var choosing: some View {
        let count = state.deckChange?.cards.count ?? 0
        VStack(alignment: .leading, spacing: 4) {
            if isAdding {
                Text(
                    "Add to Deck",
                    comment: "The title of the Cards window's sheet that puts cards in another deck too."
                )
                .scaledFont(.headline)
                Text(
                    "Put \(count) cards in the deck you choose too, keeping them where they are.",
                    comment: """
                        Under the title of the Cards window's sheet that puts cards in another deck too, with how \
                        many.
                        """
                )
                .foregroundStyle(.secondary)
            } else {
                Text("Change Deck", comment: "The title of the Cards window's sheet that moves cards to another deck.")
                    .scaledFont(.headline)
                Text(
                    "Move \(count) cards to the deck you choose.",
                    comment:
                        "Under the title of the Cards window's sheet that moves cards to another deck, with how many."
                )
                .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        List(selection: chosenDeck) {
            ForEach(state.deckChoices) { row in
                Label {
                    Text(verbatim: row.shownTitle)
                } icon: {
                    row.deck.symbol
                }
                .tag(row.id)
            }
        }
        .scaledFrame(height: 220)
        .focused($isListFocused)
        .task {
            isListFocused = true
        }
        HStack {
            Button(
                String(
                    localized: "New Deck…",
                    comment: "A button of the Cards window's Change Deck sheet: it asks for a new deck's name."
                )
            ) {
                state.askForNewDeck()
            }
            .keyboardShortcut("n", modifiers: .command)
            .help(
                Text(
                    "New Deck… (⌘N)",
                    comment: "The tooltip of the Change Deck sheet's button that asks for a new deck's name."))
            Spacer()
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            Button(
                isAdding
                    ? String(
                        localized: "Add",
                        comment: """
                            The button of the Cards window's Add to Deck sheet that puts the cards in the chosen deck \
                            too.
                            """)
                    : String(
                        localized: "Move",
                        comment: """
                            The button of the Cards window's Change Deck sheet that moves the cards to the chosen \
                            deck.
                            """)
            ) {
                state.changeDeck()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(state.deckChange?.canMove != true)
        }
    }

    /// The new deck's name field, with Cancel and OK.
    private var naming: some View {
        NewDeckName { name in
            state.newDeckEntry(name)
        } choose: { name in
            state.chooseNewDeck(name)
        } cancel: {
            state.cancelNewDeck()
        }
    }

    /// The deck the list has chosen, which choosing another changes.
    private var chosenDeck: Binding<String?> {
        Binding {
            state.deckChange?.chosenDeck
        } set: { deck in
            if let deck {
                state.chooseInDeckChange(deck)
            }
        }
    }
}
