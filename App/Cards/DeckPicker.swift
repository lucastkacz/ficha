import FichaCore
import FichaData
import SwiftUI

/// The pop-up of a card's deck, its Deck field, in the card form and in the
/// card editor: each deck the window offers, Default first, then the others
/// in the order of their whole names, a folder's together, each by its emoji,
/// when it has one, and its whole name, as “🗣️ Idiomas › Inglés”
/// (`GroupWithLook.title`), and last New Deck…, which asks for a new deck's
/// name, in the New Deck sheet, and leaves the deck as it was until one is
/// named. `label` names it for VoiceOver, since the label beside it is a
/// view of its own. As wide as its widest deck, or, where `fillsItsRow`,
/// as the card form's other fields, to the trailing edge of its row.
struct DeckPicker: View {
    /// The deck it holds, by its whole name, or Default's.
    let deck: String
    /// The decks it offers, as `CardsWindowState.deckFieldChoices(_:)` lists
    /// them.
    let decks: [Deck]
    let label: Text
    /// Whether it reaches the trailing edge of its row, as the card form's
    /// fields do (#676), rather than keep to its widest deck.
    var fillsItsRow = false
    /// Picks a deck, by its whole name, or Default's.
    let choose: (String) -> Void
    /// New Deck….
    let newDeck: () -> Void

    var body: some View {
        if fillsItsRow {
            picker
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            picker
                .fixedSize()
        }
    }

    /// The pop-up, at its ideal width until its frame says otherwise.
    private var picker: some View {
        Picker(selection: choice) {
            ForEach(decks, id: \.name) { deck in
                Text(verbatim: deck.title)
                    .tag(Choice.deck(deck.name))
            }
            Divider()
            Text(
                "New Deck…",
                comment: """
                    The last item of a menu of decks in the Cards window, a card's Deck field: it asks for a new \
                    deck's name.
                    """
            )
            .tag(Choice.newDeck)
        } label: {
            label
        }
        .labelsHidden()
    }

    /// An item of the pop-up: a deck, or New Deck….
    private enum Choice: Hashable {
        case deck(String)
        case newDeck
    }

    /// The item the pop-up shows, the card's deck, and what picking one does.
    private var choice: Binding<Choice> {
        Binding {
            .deck(deck)
        } set: { choice in
            switch choice {
            case .deck(let deck): choose(deck)
            case .newDeck: newDeck()
            }
        }
    }
}
