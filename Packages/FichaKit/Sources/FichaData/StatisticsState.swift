import FichaCore
import Foundation

/// The Statistics window while it's open (ADR 0058): what its pop-up picked,
/// All decks or one of the user's decks, the decks it offers, as the Cards
/// window's Your Decks lists them, by their whole names, and the four numbers
/// of what's picked, which `Statistics` sums from the review log, a card in
/// several decks counting in each, and once in All decks, and the calendar
/// of the days they were reviewed (#682). It reads them
/// whenever the window asks: as it opens, and again on each of the engine's
/// changes, such as a review logged, by the engine's time, by Ficha's days
/// as the settings that decide progress start them.
///
/// A stub until #675 fills it: it reads nothing yet.
public struct StatisticsState: Sendable {
    /// What the window's pop-up picks: every deck, or one.
    public enum Pick: Sendable, Hashable {
        /// All decks, each card once.
        case allDecks
        /// One of the user's decks, by its whole name, or `Deck.defaultName`
        /// for Default, its cards those whose home it is and those also in
        /// it (#622).
        case deck(String)
    }

    /// What the pop-up picked: the deck the window was opened on until the
    /// user picks another, and All decks once a deck picked is gone, deleted
    /// or renamed, as the next read finds.
    public private(set) var picked: Pick = .allDecks
    /// The user's decks the pop-up offers after All decks, by their whole
    /// names, in the order the Cards window's Your Decks lists them, Default
    /// while it lists it, as last read.
    public private(set) var decks: [String] = []
    /// The four numbers of what's picked, as last read: zero each until the
    /// first read, and while there's no review.
    public private(set) var numbers = StatisticsNumbers.zero
    /// The calendar of the days what's picked was reviewed, its last 12
    /// weeks to today's Ficha's day, from the engine's calendar's first
    /// weekday (#682), as last read: no week until the first read.
    ///
    /// A stub until #682 fills it on each read.
    public private(set) var reviewCalendar = ReviewCalendar(weeks: [])
    /// Why the last read failed, while it did, which the window says.
    public private(set) var failure: EngineError?
    /// The deck the window was asked to open on, or nil for All decks.
    let deckAskedFor: String?
    let engine: Engine

    init(engine: Engine, on deck: String?) {
        self.engine = engine
        deckAskedFor = deck
    }

    /// What the pop-up offers, in its order: All decks, then each of
    /// `decks`.
    ///
    /// A stub until #675 fills it: it offers All decks alone.
    public var pickable: [Pick] {
        [.allDecks]
    }

    /// Picks `pick` in the pop-up, and reads what it shows.
    ///
    /// A stub until #675 fills it: it picks nothing.
    public mutating func pick(_ pick: Pick) {}

    /// Reads the decks and what's picked shows again, from the cards and the
    /// review log as they are, at the engine's time, falling back to All
    /// decks when the deck picked is gone.
    ///
    /// A stub until #675 fills it: it reads nothing.
    public mutating func read() {}
}

extension Engine {
    /// Opens the Statistics window on the deck `deck`, by its whole name, as
    /// a deck's Statistics… does, or on All decks when it's nil, as the
    /// menu's Statistics… does. It reads once the window asks
    /// (`StatisticsState.read()`).
    public func openStatistics(on deck: String? = nil) -> StatisticsState {
        StatisticsState(engine: self, on: deck)
    }
}
