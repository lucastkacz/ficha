import FichaCore
import Foundation

/// When a deck's next card comes, as the bar above its cards in the Cards
/// window says it, small, after where the deck stands (#691, ADR 0059).
public enum DeckNextCard: Sendable, Equatable {
    /// "Next card due now": one of its cards the user met is due.
    case dueNow
    /// "Next card today": it's the deck new cards come from, and today still
    /// brings one of them.
    case newCardToday
    /// "Next card today at 3:00 PM": the soonest of its cards the user met
    /// is due later in today's Ficha's day, at this time.
    case today(at: Date)
    /// "Next card on Thu, Dec 24": its next card comes on a later Ficha's
    /// day, as the start of the calendar day it starts on, written with its
    /// year too unless `inThisYear`.
    case on(Date, inThisYear: Bool)
    /// "New cards wait their turn": its cards in the user's reviews are new,
    /// and new cards come from another deck first.
    case newCardsWaitTheirTurn
}

extension CardsWindowState {
    /// When the next card of the deck the sidebar chose comes, as the bar
    /// above its cards says it: nil while the sidebar chose no deck, and for
    /// a deck set aside or with no cards.
    public var chosenDeckNextCard: DeckNextCard? {
        // Stub for the tests first (#691).
        nil
    }
}
