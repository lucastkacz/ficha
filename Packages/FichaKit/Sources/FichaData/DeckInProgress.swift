import FichaCore
import Foundation

// The menu's deck line (#541): the deck the user is meeting, the queue's
// first deck with new cards left (ADR 0034), with how far it is, as the
// Cards window's row of that deck says it, "Arte argentino · 9 of 50".
//
// A stub for #541's tests first round: it reads nothing, so the tests of the
// deck line fail until the code round reads it, sharing the Cards window's
// reading of its deck rows (`CardsWindowDecks.swift`).

/// The deck in progress, as the menu's deck line says it: the queue's first
/// deck with new cards left, with its cards met of all its cards, those of
/// the decks inside it counted, as the Cards window's row says "9 of 14"
/// (`CardsWindowState.DeckRow.Line.first(met:of:finish:)`).
public struct DeckInProgress: Sendable, Equatable {
    /// The deck at the top of the tree, by its whole name, or `""` for
    /// Default, as the queue names it.
    public let deck: String
    /// How many of its cards are met, as `CardsInReviews.metCards(in:)` says,
    /// whatever their standing.
    public let met: Int
    /// How many cards it has, with those of the decks inside it, whatever
    /// their standing.
    public let of: Int

    /// The deck `deck`, with `met` of its `of` cards met.
    public init(deck: String, met: Int, of: Int) {
        self.deck = deck
        self.met = met
        self.of = of
    }
}

extension Engine {
    /// The deck in progress now, as the menu's deck line says it: the first
    /// deck of the queue new cards come from, with the settings the Cards
    /// window reads the queue with (`cardsWindowQueueSettings(activeHours:)`)
    /// and `activeHours`, the app's; nil while no deck has new cards left.
    ///
    /// A stub for #541: it always returns nil.
    public func deckInProgress(activeHours: ActiveHours) throws(EngineError) -> DeckInProgress? {
        nil
    }
}
