import FichaCore
import FichaData
import Foundation
import Testing

/// Creates one word card with this front and these tags, moves it to
/// `deck` with Change Deck, unless it's Default, where a card lives when it
/// has no other, and returns the card as it is then: a new card, after the
/// ones before it.
@discardableResult
func newCardInDeck(
    _ front: String, deck: String = Deck.defaultName, tags: [String] = [], in engine: Engine
) throws -> Card {
    let created = try newCard(
        card(.word, front: front, back: "Lo que quiere decir «\(front)».", tags: tags), in: engine)
    guard deck != Deck.defaultName else {
        return created
    }
    try engine.changeDeck(of: [created.id], to: deck)
    return try #require(try engine.cards().first { $0.id == created.id })
}

extension CardsWindowState.DeckRow {
    /// The row in a line: its title, or Default's name, its due count and
    /// " grayed" when it's grayed.
    var outline: String {
        let shown = deck.isDefault ? "Default" : title
        return "\(shown) \(counts.due)" + (isGrayed ? " grayed" : "")
    }
}

extension [CardsWindowState.DeckRow] {
    /// A line per deck in its order, as `CardsWindowState.DeckRow.outline`
    /// says it.
    var outline: [String] {
        map(\.outline)
    }
}

extension [CardsWindowState.SidebarRow] {
    /// Your Decks, a line per row in its order: a deck as
    /// `CardsWindowState.DeckRow.outline` says it, and a folder as its name
    /// in brackets, its due count and " grayed" when it's grayed, then its
    /// decks, each indented two spaces (ADR 0052).
    var outline: [String] {
        flatMap { row -> [String] in
            switch row {
            case .deck(let deck):
                [deck.outline]
            case .folder(let folder):
                ["[\(folder.name)] \(folder.counts.due)" + (folder.isGrayed ? " grayed" : "")]
                    + folder.decks.map { "  " + $0.outline }
            }
        }
    }
}
