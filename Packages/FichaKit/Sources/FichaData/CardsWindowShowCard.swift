import Foundation

extension CardsWindowState {
    /// Shows the card with the id `cardID` in the deck `deck`, by its whole
    /// name, as the Statistics window's Open in Cards asks (#683): the
    /// window chooses the deck, with no search, selects the card and
    /// scrolls to it, as `showRepeatedCard()` does.
    public mutating func showCard(_ cardID: Int64, inDeck deck: String) {
        choose(.cards(.deck(deck)))
        search(for: "")
        select([cardID])
        cardToReveal = cardID
    }
}
