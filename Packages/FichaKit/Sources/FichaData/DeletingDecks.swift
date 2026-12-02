import FichaCore
import Foundation
internal import GRDB

// Deleting a deck (ADR 0024), as Anki deletes one: the deck goes with every
// card in it alone, buried ones too, each as deleting a card deletes it
// (`Deleting.swift`), with its review log; and its row goes, with what it had
// of its own. A card in another deck too stays there, with its progress and
// its review log, the deck leaving its decks, its home moving to the first of
// its other decks when the deck was its home (#622). The deck alone: a deck
// whose name starts with its own, in the folder named as it, stays
// (ADR 0052). Default is never deleted.
// The deletion reaches every device as a change to the deck
// (`DeckChanges.swift`), which names the cards it deleted: each deletes them
// there, whether or not they sync, as Lucas decided on 2026-10-31, and of
// the other cards in it there, such as one this device never held, keeps
// those in another deck too, as here, deletes those that sync and moves
// those that don't to Default. Nothing undoes it, but the daily backups keep
// what it deleted.

/// What deleting a deck does on this device, as Delete…'s question says it
/// before, and the `ficha` CLI prints it after.
public struct DeckDeletion: Sendable, Equatable, Encodable {
    /// The deck deleted, by its whole name.
    public let deck: String
    /// How many cards on this device are in it alone, buried ones too, each
    /// of which is deleted, here and on every device.
    public let cards: Int
    /// How many cards on this device in it stay, buried ones too, each in
    /// another of its decks (#622).
    public let staying: Int

    /// Whether Delete…'s question says how many cards stay, each in another
    /// of its decks: only when some do (#622).
    public var saysWhatStays: Bool {
        staying > 0
    }
}

extension Engine {
    /// What deleting the deck `deck` would do on this device now, as Delete…
    /// asks before it deletes it. Refuses Default, and a deck that isn't
    /// there.
    public func deletion(ofDeck deck: String) throws(EngineError) -> DeckDeletion {
        try read { db in
            try checkDeckToChange(deck, in: db)
            return try DeckDeletion(of: deck, in: db)
        }
    }

    /// Deletes the deck `deck`, with every card in it alone, in one write,
    /// as the file's header says, and then their images and sounds that no
    /// other card uses: a card in another deck too stays there (#622). The
    /// deletion reaches the user's other devices as a change to the deck.
    /// Returns what it did. Refuses Default, and a deck that isn't there,
    /// deleting nothing.
    @discardableResult
    public func deleteDeck(_ deck: String) throws(EngineError) -> DeckDeletion {
        let (deletion, deleted) = try write { db in
            try checkDeckToChange(deck, in: db)
            let deletion = try DeckDeletion(of: deck, in: db)
            // The cards first, while the rows still say whether each syncs,
            // which decides whether its deletion is sent. The change names
            // them all, those that don't sync first, whose deletions reach
            // no other device otherwise, should there be more than it holds.
            let whatSyncs = try WhatSyncs(in: db)
            let cards = try cardsIn(deck: deck, in: db)
            let alone = cards.filter { $0.decks(leaving: deck) == nil }
            for card in cards {
                if let left = card.decks(leaving: deck) {
                    try setDecks(of: card.id, home: left.home, alsoIn: left.alsoIn, in: db)
                }
            }
            let deleted = try alone.map { try deleteCard($0.id, in: db) }
            try deleteRows(ofDeck: deck, in: db)
            let named =
                alone.filter { !whatSyncs.cardSyncs(inDecks: $0.decks) }
                + alone.filter { whatSyncs.cardSyncs(inDecks: $0.decks) }
            try recordDeckChange(.deletion(deck), deletedCards: named.map(\.uuid), in: db)
            return (deletion, deleted)
        }
        removeFilesNoCardUses(images: Set(deleted.flatMap(\.images)), sounds: Set(deleted.flatMap(\.sounds)))
        return deletion
    }
}

extension DeckDeletion {
    /// What deleting the deck `deck` does in `db` now.
    fileprivate init(of deck: String, in db: Database) throws {
        self.deck = deck
        let inIt = try cardsIn(deck: deck, in: db)
        staying = inIt.count { $0.decks(leaving: deck) != nil }
        cards = inIt.count - staying
    }
}
