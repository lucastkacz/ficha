import FichaCore
import Foundation
internal import GRDB

/// Statistics, the Cards window's view behind the switch in its toolbar
/// (ADR 0058, ADR 0060), as the window's state holds it
/// (`CardsWindowState.statistics`): what the sidebar picked, All Decks, a
/// folder or one of the user's decks, and the four numbers of what's picked,
/// which `Statistics` sums from the review log, a card in several decks
/// counting in each deck, and once in a folder and in All Decks; the
/// calendar of a year's days they were reviewed, the year shown, which two
/// buttons step back to the first review's year and forward to this one, and
/// the day its ring is on (#682, #686); the five cards forgotten most, every
/// card of what's picked with its numbers, which Show All lists, in the order
/// it opens with, and whether Show All shows that list in place of the rest
/// (#683). The card the user chose there is the window's, which shows it as
/// its Cards view does (#688). It reads them as the window reads its cards,
/// while the switch is on Statistics: as it turns on, on each of the
/// engine's changes, such as a review logged, and every minute, by the
/// engine's time, by Ficha's days as the settings that decide progress
/// start them.
public struct StatisticsState: Sendable {
    /// What the sidebar picks while the switch is on Statistics.
    public enum Pick: Sendable, Hashable {
        /// All Decks, each card once.
        case allDecks
        /// A folder, by its name, the cards of its decks, each once, as the
        /// Cards view lists them (`CardGroup.folder`).
        case folder(String)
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

    /// What the sidebar picked: All Decks until the window picks another.
    public private(set) var picked: Pick = .allDecks
    /// The four numbers of what's picked, as last read: zero each until the
    /// first read, and while there's no review.
    public private(set) var numbers = StatisticsNumbers.zero
    /// The calendar of the year shown of the days what's picked was
    /// reviewed, from the engine's calendar's first weekday (#682, #686), as
    /// last read: no day until the first read.
    public private(set) var reviewCalendar = ReviewCalendar.none
    /// The year the calendar shows: this year, by Ficha's day, as it opens,
    /// until a button steps it, and this year again once what's picked has
    /// no review in it.
    public private(set) var year: Int?
    /// The year of the first review of what's picked, by Ficha's day, as
    /// last read, which the calendar steps back to and no further: nil
    /// while it has none.
    public private(set) var firstYear: Int?
    /// This year, by today's Ficha's day, as last read, which the calendar
    /// steps forward to and no further.
    public private(set) var thisYear: Int?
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
    /// The cards of what's picked, each standing as the scheduler replays its
    /// review log, as last read: the card the user chose shows from them as
    /// the Cards view shows its own, with its actions (#688).
    private(set) var rows: [CardRow] = []
    /// Whether Show All shows the list of every card in place of the
    /// numbers, the calendar and Hardest cards,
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

    /// Statistics on `engine`, picking All Decks, before its first read.
    init(engine: Engine) {
        self.engine = engine
    }

    /// Whether the list has a Deck column, naming each card's home deck: in
    /// All Decks and in a folder, since in a deck it's that deck, or one the
    /// card is also in.
    public var showsDecks: Bool {
        if case .deck = picked { false } else { true }
    }

    /// The day the ring is on, with its reviews, while the calendar holds
    /// it.
    public var ringed: ReviewsOnADay? {
        reviewCalendar.days.first { $0.day == ringedDay }
    }

    /// Whether what's picked has no review yet, as last read, so its
    /// numbers are zero and the view says they fill in as the user answers
    /// cards.
    public var hasNoReview: Bool {
        numbers.reviews == 0
    }

    /// Whether the calendar offers its buttons that step a year: while what's
    /// picked has a review, and neither with none.
    public var offersYearSteps: Bool {
        firstYear != nil
    }

    /// Whether the button that steps back a year is on: while the year shown
    /// is after the year of the first review of what's picked.
    public var stepsBack: Bool {
        guard let year, let firstYear else { return false }
        return year > firstYear
    }

    /// Whether the button that steps forward a year is on: while what's
    /// picked has a review, and the year shown is before this one.
    public var stepsForward: Bool {
        guard let year, let thisYear, firstYear != nil else { return false }
        return year < thisYear
    }

    /// What reads the small pictures of the cards' fronts, which the list
    /// shows beside their names, one at a time, as each row appears, as the
    /// Cards window's tiles read theirs.
    public var tileImages: CardsWindowState.TileImages {
        CardsWindowState.TileImages(source: .engine(engine))
    }

    /// The line of the card with the id `cardID` among what's picked, while
    /// it's there.
    public func line(of cardID: Int64) -> CardLine? {
        lines.first { $0.id == cardID }
    }

    /// Puts the calendar's ring where the arrow keys start, unless it's on a
    /// day already, as the calendar does when it takes the keyboard: on
    /// today, or on the year's last day in a year before this one.
    mutating func startRing() {
        if ringed == nil {
            ringedDay = reviewCalendar.firstRinged?.day
        }
    }

    /// Puts the calendar's ring on the day that starts at `day`, as a click
    /// on it does, or on none when the calendar doesn't hold it.
    mutating func ring(_ day: Date) {
        ringedDay = reviewCalendar.days.first { $0.day == day }?.day
    }

    /// Moves the calendar's ring as `move` says, as the arrow keys do there,
    /// from where they start while it's on no day
    /// (`ReviewCalendar.day(_:from:)`).
    mutating func moveRing(_ move: ReviewCalendar.Move) {
        ringedDay = reviewCalendar.day(move, from: ringedDay)?.day
    }

    /// Show All, which shows the list of every card in place of the
    /// numbers, the calendar and Hardest cards, or its Back, when `shows` is
    /// false, which shows them again.
    mutating func showAll(_ shows: Bool) {
        showsAll = shows
    }

    /// Steps the calendar a year forward, or back when `forward` is false,
    /// while that button is on, and reads it again.
    mutating func stepYear(forward: Bool) {
        guard let year, forward ? stepsForward : stepsBack else { return }
        self.year = year + (forward ? 1 : -1)
        read()
    }

    /// Shows this year again, as Statistics opens on it, and reads it.
    mutating func showThisYear() {
        year = nil
        read()
    }

    /// Picks `pick`, as the sidebar chose it, and reads what it shows. The
    /// year shown stays while the reviews of what's picked reach it, and
    /// goes to this year otherwise.
    mutating func pick(_ pick: Pick) {
        picked = pick
        read()
    }

    /// Reads what's picked shows again, from the cards and the review log as
    /// they are, at the engine's time. The year shown goes to this year when
    /// it's none yet, and when what's picked has no review in it, or none
    /// at all. When they can't be read, what it shows stays as it was, and
    /// `failure` says why.
    mutating func read() {
        let reading: StatisticsReading
        do throws(EngineError) {
            reading = try engine.readStatistics()
        } catch {
            failure = error
            return
        }
        failure = nil
        readAt = reading.now
        rows = rowsPicked(among: reading.rows)
        let cards = Set(rows.map(\.id))
        let hour = reading.dayStartsAtHour
        numbers = Statistics.numbers(of: reading.log, cards: cards, calendar: engine.calendar, dayStartsAtHour: hour)
        let thisYear = Statistics.year(ofFichasDayOf: reading.now, calendar: engine.calendar, dayStartsAtHour: hour)
        let firstYear = Statistics.firstYear(
            of: reading.log, cards: cards, calendar: engine.calendar, dayStartsAtHour: hour)
        self.thisYear = thisYear
        self.firstYear = firstYear
        let shown = year.flatMap { year in firstYear.flatMap { year >= $0 && year <= thisYear ? year : nil } }
        year = shown ?? thisYear
        reviewCalendar = Statistics.reviewCalendar(
            of: reading.log, cards: cards, year: shown ?? thisYear, now: reading.now, calendar: engine.calendar,
            dayStartsAtHour: hour)
        if ringed == nil {
            ringedDay = nil
        }
        lines = Self.lines(
            of: rows, forgot: Statistics.forgotCounts(of: reading.log, cards: cards), now: reading.now,
            calendar: engine.calendar, dayStartsAtHour: hour)
        hardest = Array(lines.filter { $0.forgot > 0 }.prefix(5))
    }

    /// The rows of what's picked among `rows`: every card in All Decks, in
    /// a folder those in any of its decks, and in a deck those whose home it
    /// is and those also in it (#622), as the Cards view lists them.
    private func rowsPicked(among rows: [CardRow]) -> [CardRow] {
        switch picked {
        case .allDecks: rows
        case .folder(let folder): rows.filter { CardGroup.folder(folder).holds($0) }
        case .deck(let deck): rows.filter { CardGroup.deck(deck).holds($0) }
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
}

/// What Statistics reads, in one read, so its cards and their review log
/// agree.
struct StatisticsReading: Sendable {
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
    /// The cards, each standing as the scheduler replays its review log, the
    /// log, and the hour Ficha's day starts at, as Statistics reads them, in
    /// one read, at the engine's time.
    func readStatistics() throws(EngineError) -> StatisticsReading {
        let now = self.now
        return try read { db in
            let cards = try allCards(in: db)
            let log = try logEntries(in: db)
            let settings = try FichaData.progressSettings(in: db)
            return StatisticsReading(
                rows: try FichaData.cardRows(of: cards, after: log, with: settings.scheduler, at: now), log: log,
                dayStartsAtHour: settings.dayStartsAtHour, now: now)
        }
    }
}
