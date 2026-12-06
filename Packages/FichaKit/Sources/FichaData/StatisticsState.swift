import FichaCore
import Foundation
internal import GRDB

/// The Statistics window while it's open (ADR 0058): what its pop-up picked,
/// All decks or one of the user's decks, the decks it offers, as the Cards
/// window's Your Decks lists them, by their whole names, and the four numbers
/// of what's picked, which `Statistics` sums from the review log, a card in
/// several decks counting in each, and once in All decks, and the calendar
/// of the days they were reviewed, with the day its ring is on (#682); the
/// five cards forgotten most, every card of what's picked with its numbers,
/// which Show All lists, in the order it opens with, whether Show All shows
/// that list in the window's place, and the card the user chose in either,
/// shown whole beside them, with the deck and the card Open in Cards opens
/// the Cards window on (#683). It reads them whenever the window asks: as it
/// opens, again on each of the engine's changes, such as a review logged,
/// and every minute, by the engine's time, by Ficha's days as the settings
/// that decide progress start them.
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
        /// uses (`CardRow.Wording.Back`), or that it's new, flagged or set
        /// aside, which the list's Back shows (ADR 0058).
        public let back: Back
        /// Where it sorts when the list sorts by Back: by the time it's back,
        /// the soonest first, then new, flagged and set aside.
        public let backOrder: BackOrder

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
    /// The day of the calendar the ring is on, as the start of its calendar
    /// day, which the arrow keys move while the calendar has the keyboard:
    /// none until it first takes it, or a day is clicked, and none again once
    /// the day leaves the calendar.
    public private(set) var ringedDay: Date?
    /// Hardest cards: the five cards of what's picked forgotten most, in
    /// `lines`' order, fewer when fewer were forgotten, and none when none
    /// was, as last read.
    public private(set) var hardest: [CardLine] = []
    /// Every card of what's picked, which Show All lists, in the order the
    /// list opens with: by Forgot, the most first, as
    /// `Statistics.forgotCounts` orders the cards forgotten, then those
    /// never forgotten by name, as the Mac sorts text; as last read. The
    /// view keeps the order the user sorts it by.
    public private(set) var lines: [CardLine] = []
    /// The card the user chose, in Hardest cards or the list, shown whole
    /// beside them, as last read, while `lines` has it: none once what's
    /// picked no longer holds it.
    public private(set) var chosenCard: CardLine?
    /// The images on the chosen card's sides, by name, as Ficha keeps them,
    /// or why each couldn't be read, which the card shown whole draws; none
    /// for an image on its way from another device, which it shows without.
    public private(set) var chosenCardImages: [ImageName: Result<Data, EngineError>] = [:]
    /// Whether Show All shows the list of every card in the window's place,
    /// until its Back goes back to the numbers, the calendar and Hardest
    /// cards.
    public private(set) var showsAll = false
    /// The engine's time at the last read, which the list's small pictures
    /// read again at, as the Cards window's tiles do while they couldn't
    /// show theirs.
    public private(set) var readAt = Date.distantPast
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

    /// Whether the list has a Deck column, naming each card's home deck: in
    /// All decks alone, since in a deck it's that deck, or one the card is
    /// also in.
    public var showsDecks: Bool {
        picked == .allDecks
    }

    /// The day the ring is on, with its reviews, while the calendar holds
    /// it.
    public var ringed: ReviewsOnADay? {
        reviewCalendar.weeks.joined().first { $0.day == ringedDay }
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
    public var openInCards: CardToOpen? {
        guard let chosenCard else { return nil }
        switch picked {
        case .allDecks: return CardToOpen(deck: chosenCard.card.deck, cardID: chosenCard.id)
        case .deck(let deck): return CardToOpen(deck: deck, cardID: chosenCard.id)
        }
    }

    /// What reads the small pictures of the cards' fronts, which the list
    /// shows beside their names, one at a time, as each row appears, as the
    /// Cards window's tiles read theirs.
    public var tileImages: CardsWindowState.TileImages {
        CardsWindowState.TileImages(source: .engine(engine))
    }

    /// Chooses the card with the id `cardID`, which the window shows whole,
    /// or none when it's nil, or when what's picked doesn't hold it, as a
    /// click on a row of Hardest cards or the list does.
    public mutating func choose(_ cardID: Int64?) {
        chosenCard = cardID.flatMap { id in lines.first { $0.id == id } }
        readChosenCardImages()
    }

    /// Moves the choice in Hardest cards to the next card, `forward`, or the
    /// one before, as the arrow keys do there: to the first while none of
    /// them is chosen, and staying at either end.
    public mutating func moveChoiceInHardest(forward: Bool) {
        guard !hardest.isEmpty else { return }
        guard let chosenCard, let place = hardest.firstIndex(where: { $0.id == chosenCard.id }) else {
            choose(hardest[0].id)
            return
        }
        let next = min(max(place + (forward ? 1 : -1), 0), hardest.count - 1)
        choose(hardest[next].id)
    }

    /// Puts the calendar's ring on today, unless it's on a day already, as
    /// the calendar does when it takes the keyboard.
    public mutating func startRing() {
        if ringed == nil {
            ringedDay = reviewCalendar.weeks.last?.last?.day
        }
    }

    /// Puts the calendar's ring on the day that starts at `day`, as a click
    /// on it does, or on none when the calendar doesn't hold it.
    public mutating func ring(_ day: Date) {
        ringedDay = reviewCalendar.weeks.joined().first { $0.day == day }?.day
    }

    /// Moves the calendar's ring as `move` says, as the arrow keys do there,
    /// from today while it's on no day (`ReviewCalendar.day(_:from:)`).
    public mutating func moveRing(_ move: ReviewCalendar.Move) {
        ringedDay = reviewCalendar.day(move, from: ringedDay)?.day
    }

    /// Show All, which shows the list of every card in the window's place,
    /// or its Back, when `shows` is false, which shows the numbers, the
    /// calendar and Hardest cards again. The card chosen stays chosen.
    public mutating func showAll(_ shows: Bool) {
        showsAll = shows
    }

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
        readAt = reading.now
        decks = reading.decks
        if case .deck(let deck) = picked, !decks.contains(deck) {
            picked = .allDecks
        }
        let rows = rowsPicked(among: reading.rows)
        let cards = Set(rows.map(\.id))
        numbers = Statistics.numbers(
            of: reading.log, cards: cards, calendar: engine.calendar, dayStartsAtHour: reading.dayStartsAtHour)
        reviewCalendar = Statistics.reviewCalendar(
            of: reading.log, cards: cards, now: reading.now, calendar: engine.calendar,
            dayStartsAtHour: reading.dayStartsAtHour)
        if ringed == nil {
            ringedDay = nil
        }
        lines = Self.lines(
            of: rows, forgot: Statistics.forgotCounts(of: reading.log, cards: cards), now: reading.now,
            calendar: engine.calendar, dayStartsAtHour: reading.dayStartsAtHour)
        hardest = Array(lines.filter { $0.forgot > 0 }.prefix(5))
        choose(chosenCard?.id)
    }

    /// The rows of what's picked among `rows`: every card in All decks, and
    /// in a deck those whose home it is and those also in it (#622).
    private func rowsPicked(among rows: [CardRow]) -> [CardRow] {
        switch picked {
        case .allDecks: rows
        case .deck(let deck): rows.filter { $0.card.decks.contains(deck) }
        }
    }

    /// The lines of `rows`, in the order the list opens with: those
    /// `forgot` counts, in its order, the most forgotten first, then the
    /// others by name, as the Mac sorts text, and by id where two names are
    /// the same; each saying when it's back at `now`, by Ficha's days in
    /// `calendar`, which start at the hour `dayStartsAtHour`.
    private static func lines(
        of rows: [CardRow], forgot: [ForgotCount], now: Date, calendar: Calendar, dayStartsAtHour: Int
    ) -> [CardLine] {
        let timesForgotten = Dictionary(uniqueKeysWithValues: forgot.map { ($0.cardID, $0.times) })
        let unsorted = rows.map { row in
            let back = CardLine.Back(of: row, at: now, calendar: calendar, dayStartsAtHour: dayStartsAtHour)
            return CardLine(
                card: row.card, name: name(of: row.card), seen: row.reviews, forgot: timesForgotten[row.id] ?? 0,
                back: back, backOrder: CardLine.BackOrder(of: back, due: row.soonerDue))
        }
        let byID = Dictionary(uniqueKeysWithValues: unsorted.map { ($0.id, $0) })
        let forgotten = forgot.compactMap { byID[$0.cardID] }
        let neverForgotten = unsorted.filter { $0.forgot == 0 }.sorted { first, second in
            switch first.name.localizedStandardCompare(second.name) {
            case .orderedAscending: true
            case .orderedDescending: false
            case .orderedSame: first.id < second.id
            }
        }
        return forgotten + neverForgotten
    }

    /// A card's name in Hardest cards and the list: its front's text, or
    /// its back's first line when its front has a picture, whose text is
    /// the question a picture deck's fronts share (ADR 0054), or no text,
    /// as a front with a sound alone; and its front's text still when its
    /// back has none, as a back with a picture alone. Empty only when
    /// neither side has text.
    private static func name(of card: Card) -> String {
        guard card.frontImage != nil || card.front.isEmpty else {
            return card.front
        }
        let firstLine = card.back.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let backsName = firstLine.trimmingCharacters(in: .whitespaces)
        return backsName.isEmpty ? card.front : backsName
    }

    /// Reads the images on the chosen card's sides, and lets go of the last
    /// one's.
    private mutating func readChosenCardImages() {
        var images: [ImageName: Result<Data, EngineError>] = [:]
        for name in chosenCard?.card.images ?? [] {
            images[name] = engine.imageToShow(name)
        }
        chosenCardImages = images
    }
}

/// What the Statistics window reads, in one read, so its decks, its cards
/// and their review log agree.
struct StatisticsReading: Sendable {
    /// The decks `Engine.decks()` lists, by their whole names, in its order.
    let decks: [String]
    /// Every card on this device, each standing as the settings that decide
    /// progress have the scheduler replay its review log, in the order they
    /// came in.
    let rows: [CardRow]
    /// Every review and placement.
    let log: [ReviewLogEntry]
    /// The hour Ficha's day starts at, as the settings that decide progress
    /// say.
    let dayStartsAtHour: Int
    /// The engine's time it read at.
    let now: Date
}

extension Engine {
    /// The decks, the cards, each standing as the scheduler replays its
    /// review log, the log, and the hour Ficha's day starts at, as the
    /// Statistics window reads them, in one read, at the engine's time.
    func readStatistics() throws(EngineError) -> StatisticsReading {
        let now = self.now
        return try read { db in
            let cards = try allCards(in: db)
            let log = try logEntries(in: db)
            let settings = try FichaData.progressSettings(in: db)
            return StatisticsReading(
                decks: try listedDeckNames(of: OwnDecks(in: db), livedInBy: cards, in: db),
                rows: try FichaData.cardRows(of: cards, after: log, with: settings.scheduler, at: now), log: log,
                dayStartsAtHour: settings.dayStartsAtHour, now: now)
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
