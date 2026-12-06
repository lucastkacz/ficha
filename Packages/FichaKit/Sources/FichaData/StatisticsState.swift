import FichaCore
import Foundation
internal import GRDB

/// The Statistics window while it's open (ADR 0058): what its pop-up picked,
/// All decks or one of the user's decks, the decks it offers, as the Cards
/// window's Your Decks lists them, by their whole names, and the four numbers
/// of what's picked, which `Statistics` sums from the review log, a card in
/// several decks counting in each, and once in All decks, and the calendar
/// of the days they were reviewed (#682); the five cards forgotten most,
/// every card of what's picked with its numbers, which Show All lists, in
/// the order it opens with, and the card the user chose in either, shown
/// whole beside them, with the deck and the card Open in Cards opens the
/// Cards window on (#683). It reads them
/// whenever the window asks: as it opens, and again on each of the engine's
/// changes, such as a review logged, by the engine's time, by Ficha's days
/// as the settings that decide progress start them.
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

    /// A card of what's picked, as Hardest cards and Show All's list show
    /// it (#683).
    public struct CardLine: Sendable, Equatable, Identifiable {
        /// The card, whole, as the window shows it once chosen, its front's
        /// picture too.
        public let card: Card
        /// Its name: its front's text, or its back's first line when its
        /// front has a picture, whose text is the question a picture deck's
        /// fronts share (ADR 0054).
        public let name: String
        /// How many times it was reviewed, both ways, which the list's Seen
        /// shows.
        public let seen: Int
        /// How many times it was forgotten, as `Statistics.forgotCounts`
        /// counts, which the list's Forgot and "forgot 6×" show.
        public let forgot: Int
        /// When it's back, in the words a card's detail in the Cards window
        /// uses (`CardRow.Wording`), which the list's Back shows.
        public let back: CardRow.Wording

        public var id: Int64 {
            card.id
        }
    }

    /// A card in a deck, which Open in Cards opens the Cards window on.
    public struct CardToOpen: Sendable, Equatable {
        /// The deck, by its whole name, or `Deck.defaultName` for Default.
        public let deck: String
        public let cardID: Int64

        public init(deck: String, cardID: Int64) {
            self.deck = deck
            self.cardID = cardID
        }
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
    public private(set) var reviewCalendar = ReviewCalendar(weeks: [])
    /// Hardest cards: the five cards of what's picked forgotten most, in
    /// `lines`' order, fewer when fewer were forgotten, and none when none
    /// was, as last read.
    ///
    /// A stub until #683 fills it on each read.
    public private(set) var hardest: [CardLine] = []
    /// Every card of what's picked, which Show All lists, in the order the
    /// list opens with: by Forgot, the most first, as
    /// `Statistics.forgotCounts` orders the cards forgotten, then those
    /// never forgotten by name, as the Mac sorts text; as last read. The
    /// view keeps the order the user sorts it by.
    ///
    /// A stub until #683 fills it on each read.
    public private(set) var lines: [CardLine] = []
    /// The card the user chose, in Hardest cards or the list, shown whole
    /// beside them, as last read, while `lines` has it.
    ///
    /// A stub until #683 fills it.
    public private(set) var chosenCard: CardLine?
    /// Why the last read failed, while it did, which the window says.
    public private(set) var failure: EngineError?
    let engine: Engine

    /// The window on `engine`, picking the deck `deck`, by its whole name,
    /// or All decks when it's nil.
    init(engine: Engine, on deck: String?) {
        self.engine = engine
        picked = deck.map(Pick.deck) ?? .allDecks
    }

    /// What the pop-up offers, in its order: All decks, then each of
    /// `decks`.
    public var pickable: [Pick] {
        [.allDecks] + decks.map(Pick.deck)
    }

    /// Whether what's picked has no review yet, as last read, so its
    /// numbers are zero and the window says they fill in as the user
    /// answers cards.
    public var hasNoReview: Bool {
        numbers.reviews == 0
    }

    /// The card Open in Cards opens the Cards window on, the chosen card,
    /// in the deck picked, or in its home deck in All decks; nil while no
    /// card is chosen.
    ///
    /// A stub until #683 fills it: it's nil yet.
    public var openInCards: CardToOpen? {
        nil
    }

    /// Chooses the card with the id `cardID`, which the window shows whole,
    /// or none when it's nil, as a click on a row of Hardest cards or the
    /// list does.
    ///
    /// A stub until #683 fills it: it chooses nothing.
    public mutating func choose(_ cardID: Int64?) {}

    /// Picks `pick` in the pop-up, and reads what it shows.
    public mutating func pick(_ pick: Pick) {
        picked = pick
        read()
    }

    /// Reads the decks and what's picked shows again, from the cards and the
    /// review log as they are, at the engine's time, falling back to All
    /// decks when the deck picked is gone. When they can't be read, what the
    /// window shows stays as it was, and `failure` says why.
    public mutating func read() {
        let reading: StatisticsReading
        do throws(EngineError) {
            reading = try engine.readStatistics()
        } catch {
            failure = error
            return
        }
        failure = nil
        decks = reading.decks
        if case .deck(let deck) = picked, !decks.contains(deck) {
            picked = .allDecks
        }
        let cards = cardIDs(of: reading.cards)
        numbers = Statistics.numbers(
            of: reading.log, cards: cards, calendar: engine.calendar, dayStartsAtHour: reading.dayStartsAtHour)
        reviewCalendar = Statistics.reviewCalendar(
            of: reading.log, cards: cards, now: engine.now, calendar: engine.calendar,
            dayStartsAtHour: reading.dayStartsAtHour)
    }

    /// The ids of the cards of what's picked among `cards`: every card in
    /// All decks, and in a deck those whose home it is and those also in it
    /// (#622).
    private func cardIDs(of cards: [Card]) -> Set<Int64> {
        switch picked {
        case .allDecks: Set(cards.map(\.id))
        case .deck(let deck): Set(cards.filter { $0.decks.contains(deck) }.map(\.id))
        }
    }
}

/// What the Statistics window reads, in one read, so its decks, its cards
/// and their review log agree.
struct StatisticsReading: Sendable {
    /// The decks `Engine.decks()` lists, by their whole names, in its order.
    let decks: [String]
    /// Every card on this device.
    let cards: [Card]
    /// Every review and placement.
    let log: [ReviewLogEntry]
    /// The hour Ficha's day starts at, as the settings that decide progress
    /// say.
    let dayStartsAtHour: Int
}

extension Engine {
    /// The decks, the cards, the review log and the hour Ficha's day starts
    /// at, as the Statistics window reads them, in one read.
    func readStatistics() throws(EngineError) -> StatisticsReading {
        try read { db in
            let cards = try allCards(in: db)
            return StatisticsReading(
                decks: try listedDeckNames(of: OwnDecks(in: db), livedInBy: cards, in: db), cards: cards,
                log: try logEntries(in: db), dayStartsAtHour: try FichaData.progressSettings(in: db).dayStartsAtHour)
        }
    }

    /// Opens the Statistics window on the deck `deck`, by its whole name, as
    /// a deck's Statistics… does, or on All decks when it's nil, as the
    /// menu's Statistics… does. It reads once the window asks
    /// (`StatisticsState.read()`).
    public func openStatistics(on deck: String? = nil) -> StatisticsState {
        StatisticsState(engine: self, on: deck)
    }
}
