import FichaCore
import FichaData
import SwiftUI

extension View {
    /// The Change Deck sheet over the view while the window `state` runs asks
    /// which deck the selected cards move to, with `failure` as the alert
    /// over it.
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
/// OK and Move take (`CardsWindowDecks.swift`).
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
        .frame(width: 360)
        .failureAlert(failure)
    }

    /// The list of decks, with New Deck…, Cancel and Move.
    @ViewBuilder
    private var choosing: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Change Deck", comment: "The title of the Cards window's sheet that moves cards to another deck.")
                .font(.headline)
            Text(
                "Move \(state.deckChange?.cards.count ?? 0) cards to the deck you choose.",
                comment:
                    "Under the title of the Cards window's sheet that moves cards to another deck, with how many."
            )
            .foregroundStyle(.secondary)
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
        .frame(height: 220)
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
                String(
                    localized: "Move",
                    comment:
                        "The button of the Cards window's Change Deck sheet that moves the cards to the chosen deck."
                )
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
