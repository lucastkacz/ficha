import Foundation

/// Where a card stands: in Lucas's reviews, flagged and waiting in its deck to
/// be fixed, buried, or set aside with its deck (ADR 0024, ADR 0052). Out of his reviews, each of its ways keeps its
/// `WayStanding`, so it comes back as it was when it's fixed, unburied, or its
/// deck is no longer set aside.
public enum CardStanding: Sendable, Equatable {
    /// In Lucas's reviews: new, or waiting its interval until it's due.
    case inReviews
    /// Flagged: out of Lucas's reviews, waiting in its deck to be fixed, as
    /// his flag says.
    case flagged(Flag)
    /// Set aside on its own since `at`, which the engine keeps as its burial
    /// (#539): out of Lucas's reviews until he puts it back, flagged or not,
    /// and no longer waiting to be fixed. With the flag it had, if any, since
    /// putting it back brings it back flagged.
    case buried(at: Date, flag: Flag?)
    /// Set aside by these decks, the card's own alone, since a folder sets
    /// nothing aside and a deck takes nothing from another (ADR 0052): out
    /// of Lucas's reviews for now, while it's set aside (ADR 0011,
    /// ADR 0024).
    case setAside(by: [String])
}

extension CardStanding {
    /// Where a card with this flag, burial date and set-aside decks, as
    /// `setAsideDecks(of:among:)` picks them, stands, the first of these that
    /// holds: set aside on its own (buried), flagged, set aside by a deck, or
    /// in Lucas's reviews. Setting a card aside on its own wins over a flag:
    /// a flagged card Lucas sets aside no longer waits to be fixed. Both win
    /// over a deck set aside, which never hides a card Lucas needs to fix or
    /// brings back one he set aside on its own.
    public init(flag: Flag?, buriedAt: Date?, setAsideBy setAsideDecks: [String]) {
        if let buriedAt {
            self = .buried(at: buriedAt, flag: flag)
        } else if let flag {
            self = .flagged(flag)
        } else if !setAsideDecks.isEmpty {
            self = .setAside(by: setAsideDecks)
        } else {
            self = .inReviews
        }
    }

    /// The card's `deck`, by its whole name, when it's among the decks in
    /// `setAsideDecks`, or none, whether the card is buried, flagged or
    /// neither: when it's neither, its deck sets it aside. A deck's set aside
    /// covers it alone: Idiomas set aside sets nothing aside of
    /// Idiomas::Inglés, a deck of its own in the folder Idiomas (ADR 0052).
    /// A card's tags never set it aside.
    public static func setAsideDecks(of deck: String, among setAsideDecks: Set<String>) -> [String] {
        setAsideDecks.contains(deck) ? [deck] : []
    }

    /// Every one of `decks`, all the decks a card is in, when each is among
    /// `setAsideDecks`, or none while any isn't (#622). A stub of the tests'
    /// first round: none yet.
    public static func setAsideDecks(of decks: [String], among setAsideDecks: Set<String>) -> [String] {
        []
    }
}

// What a way's standing means depends on where its card stands: out of
// Lucas's reviews, it keeps its progress, but it won't show up.
extension CardStanding {
    /// When the way is due, standing as `wayStanding` says: nil unless the
    /// card is in Lucas's reviews and the way started.
    public func due(given wayStanding: WayStanding) -> Date? {
        guard case .inReviews = self else {
            return nil
        }
        return wayStanding.due
    }

    /// Whether the way is due at `time`, standing as `wayStanding` says: the
    /// card in Lucas's reviews, and the way's interval over.
    public func isDue(at time: Date, given wayStanding: WayStanding) -> Bool {
        guard case .inReviews = self else {
            return false
        }
        return wayStanding.isDue(at: time)
    }

    /// Whether the way is new in Lucas's reviews, as `wayStanding` says.
    public func isNew(given wayStanding: WayStanding) -> Bool {
        guard case .inReviews = self else {
            return false
        }
        return wayStanding == .new
    }
}
