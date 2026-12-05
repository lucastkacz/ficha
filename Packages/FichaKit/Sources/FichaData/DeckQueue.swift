import FichaCore
import Foundation
internal import GRDB

// The queue new cards come from (ADR 0034): the decks, each at its place, a
// deck in a folder as any other, never the folder (ADR 0052), the first
// one's new cards first, at the pace. A
// deck takes its place when its first card came in, so a deck that comes in
// goes last; the user can move it, and then it keeps the place it moved to,
// and the decks it passed theirs, or those it parted from a deck that came in
// at once, a field of each that syncs. Which cards come first is decided in
// FichaCore's `CardsInReviews` and `DeckQueue.swift`, whose changes
// `make upload` lists.

extension Engine {
    /// The queue new cards come from now, with `settings`' pace: each deck
    /// that still has new cards, in the order they come,
    /// with its finish date, by the engine's calendar.
    public func queue(_ settings: ReviewSettings) throws(EngineError) -> [QueuedDeck] {
        let now = time.now
        return try read { db in
            settings.queue(of: try cardsThatShowUp(in: db).inReviews, now: now, calendar: calendar)
        }
    }

    /// The decks the user has met in full now, out of
    /// the queue new cards come from, as `CardsInReviews.decksMetInFull`
    /// says, by their whole names, or Default by `Deck.defaultName`.
    public func decksMetInFull() throws(EngineError) -> Set<String> {
        try read { db in try cardsThatShowUp(in: db).inReviews.decksMetInFull }
    }

    /// Moves `deck` to `position` in the queue new cards come from, among
    /// the other decks that have new cards, as `queue(_:)` lists them, from
    /// the next appearance, review now or "See more" on: the deck alone, a
    /// deck in a folder too, never its folder (ADR 0052). The decks it passes take each other's places, and those
    /// it parts from a deck that came in at once take new ones, as
    /// `CardsInReviews.places(putting:at:now:)` shares them out. Each keeps
    /// its place while it's set aside, and the places wait to be sent to the
    /// user's other devices. A deck that isn't there is made, as
    /// `setAside(deck:)` says.
    public func moveInQueue(deck: String, to position: QueuePosition) throws(EngineError) {
        let deck = try checkedDeckOrDefault(deck)
        let now = time.now
        try write { db in
            let places = try cardsThatShowUp(in: db).inReviews.places(putting: deck, at: position, now: now)
            for (name, place) in places.sorted(by: { $0.key < $1.key }) {
                try changeOwnDecks([name], in: db) { $0.queuePlace = place }
            }
        }
    }

    /// Moves `decks`, by their whole names, first in the queue new cards
    /// come from, or, when `first` is false, last, in their order, in one
    /// write, as `moveInQueue(deck:to:)` would move one after another, the
    /// last first to put them first (`CardsInReviews.places(putting:first:now:)`):
    /// how one of Ficha's folders comes in in its order (#645). A deck with
    /// no new card in the user's reviews takes no move.
    func moveInQueue(decks: [String], first: Bool) throws(EngineError) {
        let now = time.now
        try write { db in
            let places = try cardsThatShowUp(in: db).inReviews.places(putting: decks, first: first, now: now)
            for (name, place) in places.sorted(by: { $0.key < $1.key }) {
                try changeOwnDecks([name], in: db) { $0.queuePlace = place }
            }
        }
    }
}
