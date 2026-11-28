import FichaCore
import Foundation
internal import GRDB

// A deck's switch (ADR 0011, ADR 0024, ADR 0041): Set Aside takes the deck's
// cards, and those of every deck inside it, out of the user's reviews for
// now. The Cards window's deck menu sets it. Where a card stands reads the
// switch in `CardsInReviews.swift`, whose changes `make upload` lists; a
// deck still stored as a priority deck (`DeckSwitch.priority`, kept unread)
// reads as one with no switch on, and a tag's switch, kept from before
// decks, counts nowhere.

extension Deck {
    /// Whether it's set aside on its own: every card that lives in it, or in
    /// a deck inside it, is out of the user's reviews for now.
    public var isSetAside: Bool {
        switchedOn == .setAside
    }
}

extension Sequence<Deck> {
    /// The names of the decks among these set aside on their own.
    var setAsideNames: Set<String> {
        Set(filter(\.isSetAside).map(\.name))
    }
}

/// The name of the deck that sets aside the cards of the deck `name` while
/// the decks named `setAside` are set aside on their own: the innermost of
/// those that set aside a card in it (`CardStanding.setAsideDecks(of:among:)`),
/// itself when it's one, or else the nearest deck it sits inside that is;
/// nil while none is. The one rule for graying a deck.
func deckSettingAside(_ name: String, amongSetAside setAside: Set<String>) -> String? {
    CardStanding.setAsideDecks(of: name, among: setAside).last
}

extension Engine {
    /// Sets the deck `deck` aside, by its whole name, or Default by
    /// `Deck.defaultName`: every card that lives in it, or in a deck inside
    /// it, leaves the user's reviews for now, also cards that move in later,
    /// unless it's buried or flagged. Its cards keep their progress, and their
    /// intervals keep running. A deck that isn't there is made, as Change Deck
    /// makes one, and a name `makeDeck(named:)` refuses is refused.
    public func setAside(deck: String) throws(EngineError) {
        let deck = try checkedDeckOrDefault(deck)
        try write { db in
            try changeOwnDecks([deck], in: db) { $0.switchedOn = .setAside }
        }
    }

    /// Stops setting the deck `deck` aside: its cards come back to the user's
    /// reviews where they'd be without it, unless a deck it sits inside is
    /// set aside too. A deck that isn't set aside stays as it is.
    public func stopSettingAside(deck: String) throws(EngineError) {
        let deck = try checkedDeckOrDefault(deck)
        try write { db in
            try changeOwnDecks([deck], in: db) { own in
                if own.isSetAside {
                    own.switchedOn = nil
                }
            }
        }
    }
}
