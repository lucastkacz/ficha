import FichaCore
import Foundation
internal import GRDB

// The menu's deck line (#541): the deck the user is meeting, the queue's
// first deck with new cards left (ADR 0034), with how far it is, as the
// Cards window's row of that deck says it, "Arte argentino · 9 of 50". Its
// count is the row's (`metCounts(of:met:)`, in `CardsWindowDecks.swift`),
// and its queue the one the Cards window reads, with the same settings.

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
    /// and `activeHours`, the app's, with its cards met of all its cards, as
    /// its row in the Cards window counts them; nil while no deck has new
    /// cards left.
    public func deckInProgress(activeHours: ActiveHours) throws(EngineError) -> DeckInProgress? {
        let settings = try cardsWindowQueueSettings(activeHours: activeHours)
        let now = time.now
        return try read { db -> DeckInProgress? in
            let inReviews = try cardsThatShowUp(in: db).inReviews
            guard let first = settings.queue(of: inReviews, now: now, calendar: calendar).first else {
                return nil
            }
            let met = CardsInReviews.metCards(in: try logEntries(in: db))
            let count = metCounts(of: try allCards(in: db), met: met)[first.deck, default: (0, 0)]
            return DeckInProgress(deck: first.deck, met: count.met, of: count.of)
        }
    }
}
