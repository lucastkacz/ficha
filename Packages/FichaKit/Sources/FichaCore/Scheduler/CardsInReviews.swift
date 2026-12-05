import Foundation

/// The cards in Lucas's reviews, the only ones that show up, as the planners
/// pick from them: out of every card, the ways of those whose standing is in
/// his reviews, by card in the order they came in, with the queue of decks
/// their new ways come from, and the whole review log. The planners take nothing else, so which ways can show up, and
/// which come first, is decided here, from where each card stands and its
/// decks, and `make upload` lists its changes. A card in several decks has
/// its ways once, with one progress (#622).
public struct CardsInReviews: Sendable, Equatable {
    /// The ways in Lucas's reviews, by card in the order they came in:
    /// each card's front-first way, and then its back-first way, when it has
    /// one.
    let ways: [CardWay]
    /// Every way in Lucas's reviews, also when the planners pick from some of
    /// them alone, as the iPhone's planned appearances pick from the
    /// front-first ways: no new way comes while one of them waits for
    /// another day, past the reviews a day, whichever way it goes (ADR 0046).
    let waysInReviews: [CardWay]
    /// The cards in Lucas's reviews that go both ways and whose back-first
    /// way is still to come, once their front-first way has an entry, by id.
    let backFirstWaysToCome: Set<Int64>
    /// The decks each card in Lucas's reviews is in, its home first, by their
    /// whole names, but those set aside, by the card's id: the best of their
    /// places in the queue is the card's (ADR 0034, #622). A set-aside deck
    /// takes no turn, not even for a card that stays in his reviews through
    /// another of its decks. A folder takes no place: each deck in it takes
    /// its own (ADR 0052).
    let decks: [Int64: [String]]
    /// The decks that hold cards in Lucas's reviews, in their places' order,
    /// each with its place in the queue, a deck that holds only cards whose
    /// home is another deck too (#622), never a deck set aside.
    let queue: [PlacedDeck]
    /// The whole review log, in the order it was written.
    let log: [ReviewLogEntry]

    /// The cards in Lucas's reviews out of `cards`, every card by id with
    /// where it stands, its decks, by their whole names, its home first,
    /// whether it goes both ways and when it came in, in the order they came
    /// in, when the decks in `setAsideDecks` are set aside, along with `log`,
    /// the whole review log, in the order it was written.
    /// Each card in his reviews brings its front-first way, and, when it goes
    /// both ways, its back-first way, once its front-first way has any entry,
    /// its first review or a placement (ADR 0016): the card's standing is
    /// both ways'.
    /// The queue new ways come from holds each deck, by its whole name, at
    /// its place (ADR 0034): the one in `queuePlaces`, kept when a move put
    /// it there, or else when its first card came in, its home or another of
    /// its decks (#622), so that a deck that comes in goes last; but a deck
    /// Add to Deck… made, or gave older cards, takes its place from when the
    /// oldest card in it came in, not from when the deck was made, so it can
    /// go ahead of decks that came in after that card. Decks at the same
    /// place, such as two an import brought, or one a card was added to
    /// beside the card's home, go by name, as on every device. A deck in
    /// `setAsideDecks` takes no place: a card in Lucas's reviews comes with
    /// the first of its decks not set aside whose turn comes (#622). A folder
    /// takes no place: two decks in one take a turn each (ADR 0052).
    public init(
        _ cards: [(id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date)],
        queuePlaces: [String: Date] = [:],
        setAsideDecks: Set<String> = [],
        log: [ReviewLogEntry]
    ) {
        let inReviews = cards.filter { $0.standing == .inReviews }
        let metFrontFirst = Self.metCards(in: log)
        ways = inReviews.flatMap { card in
            let frontFirst = CardWay(cardID: card.id, way: .frontFirst)
            guard card.bothWays, metFrontFirst.contains(card.id) else {
                return [frontFirst]
            }
            return [frontFirst, CardWay(cardID: card.id, way: .backFirst)]
        }
        waysInReviews = ways
        backFirstWaysToCome = Set(inReviews.filter { $0.bothWays && !metFrontFirst.contains($0.id) }.map(\.id))
        // A card in Lucas's reviews has a deck that isn't set aside, whose
        // turn it comes with; its set-aside decks take none.
        decks = Dictionary(
            inReviews.map { card in (card.id, card.decks.filter { !setAsideDecks.contains($0) }) },
            uniquingKeysWith: { first, _ in first })
        // Each deck's first card to come in, out of every card in it, so
        // that its place stays as its cards are buried, flagged or set aside.
        var firstCameIn: [String: Date] = [:]
        for card in cards {
            for deck in card.decks {
                firstCameIn[deck] = min(firstCameIn[deck] ?? card.createdAt, card.createdAt)
            }
        }
        queue = Set(decks.values.joined())
            .map { PlacedDeck(deck: $0, place: queuePlaces[$0] ?? firstCameIn[$0] ?? .distantFuture) }
            .sorted()
        self.log = log
    }

    /// The same cards as `cards`, with only the ways given.
    private init(_ cards: CardsInReviews, ways: [CardWay]) {
        self.ways = ways
        waysInReviews = cards.waysInReviews
        backFirstWaysToCome = cards.backFirstWaysToCome
        decks = cards.decks
        queue = cards.queue
        log = cards.log
    }

    /// The same cards as `cards`, with the decks in the queue at `queue`'s
    /// places.
    private init(_ cards: CardsInReviews, queue: [PlacedDeck]) {
        ways = cards.ways
        waysInReviews = cards.waysInReviews
        backFirstWaysToCome = cards.backFirstWaysToCome
        decks = cards.decks
        self.queue = queue
        log = cards.log
    }

    /// The same cards, with each deck in `places`, by its whole name, at
    /// its place there in the queue, as `Engine.moveInQueue(deck:to:)` saves
    /// a move's, and the other decks at theirs.
    func placing(_ places: [String: Date]) -> CardsInReviews {
        let held = Set(queue.map(\.deck))
        let moved = queue.map { PlacedDeck(deck: $0.deck, place: places[$0.deck] ?? $0.place) }
        let added = places.filter { !held.contains($0.key) }.map { PlacedDeck(deck: $0.key, place: $0.value) }
        return CardsInReviews(self, queue: (moved + added).sorted())
    }

    /// The same cards as if none went both ways: their front-first ways
    /// alone.
    var frontFirstOnly: CardsInReviews {
        CardsInReviews(self, ways: ways.filter { $0.way == .frontFirst })
    }

    /// Where each way stands with `scheduler`'s settings, by card in the
    /// order they came in, after the review log, with what the reviews a day
    /// weigh: the graduated ways in Lucas's reviews, `waysInReviews`, and the
    /// reviews of graduated ways in the log answered from `start` on, the
    /// start of the first of Ficha's days the planners count (ADR 0046).
    func standings(with scheduler: Scheduler, countingReviewsFrom start: Date) throws(SchedulingError) -> Standings {
        try scheduler.standings(of: ways, among: waysInReviews, countingReviewsFrom: start, after: log)
    }

    /// Those of `ways` whose cards are in the deck that goes first in the
    /// queue among theirs, in the order they had: the ways new cards come
    /// from, one deck at a time (ADR 0034). A card in several decks comes
    /// with the first of them whose turn comes (#622).
    func fromTheFirstDeck(_ ways: [CardWay]) -> [CardWay] {
        let rank = ranks(in: queue)
        guard let first = ways.map({ rank($0.cardID) }).min() else {
            return []
        }
        return ways.filter { rank($0.cardID) == first }
    }

    /// The place in `queue` of each card in Lucas's reviews, by its id: the
    /// first of its decks' places, from 0, or `Int.max` for a card in no
    /// deck of the queue, so that a card in several decks takes the turn of
    /// the first of them (#622).
    func ranks(in queue: [PlacedDeck]) -> (_ cardID: Int64) -> Int {
        let ranks = Dictionary(uniqueKeysWithValues: queue.enumerated().map { ($0.element.deck, $0.offset) })
        let decks = decks
        return { cardID in (decks[cardID] ?? []).compactMap { ranks[$0] }.min() ?? Int.max }
    }

    /// The new ways, those no entry of the log started yet, by card in the
    /// order they came in, each card's front-first way first.
    var newWays: [CardWay] {
        let started = Set(log.map { CardWay(cardID: $0.cardID, way: $0.way) })
        return ways.filter { !started.contains($0) }
    }

    /// The cards met, by id, out of `log`, the whole review log: those whose
    /// front-first way has any entry, its first review or a placement
    /// (ADR 0016), as a card that goes both ways brings its back-first way
    /// once it's met. The Cards window's deck rows count these too: "9 of
    /// 14".
    public static func metCards(in log: [ReviewLogEntry]) -> Set<Int64> {
        Set(log.filter { $0.way == .frontFirst }.map(\.cardID))
    }

    /// The first reviews of new ways Lucas answered in the Ficha's day `now`
    /// is in, for a day that starts at the hour `hour`, by `calendar`, in the
    /// order they were written: the new cards a day count these (ADR 0045).
    func firstReviews(onTheFichasDayOf now: Date, startingAt hour: Int, calendar: Calendar) -> [ReviewLogEntry] {
        let start = calendar.startOfFichasDay(for: now, startingAt: hour)
        let end = calendar.startOfNextFichasDay(after: now, startingAt: hour)
        return log.filter { $0.isFirstReview && start <= $0.answeredAt && $0.answeredAt < end }
    }
}

/// Where the ways the planners pick from stand, as the scheduler works it
/// out from the review log, with what the reviews a day weigh (ADR 0046):
/// when each graduated way in Lucas's reviews is due, either way, and when he
/// answered each review in the log that came while its way stood graduated,
/// from the start the planners gave on.
struct Standings {
    /// Each way and where it stands, by card in the order they came in, each
    /// card's front-first way first.
    let ways: [(way: CardWay, standing: WayStanding)]
    /// When each graduated way in Lucas's reviews is due, in order.
    private let graduatedDueTimes: [Date]
    /// When Lucas answered each review in the log that came while its way
    /// stood graduated, a lapse included, from the start the planners gave
    /// on, in order.
    private let graduatedReviewTimes: [Date]

    /// `ways`, standing as each says, with the graduated ways in Lucas's
    /// reviews due at `graduatedDueTimes` and the reviews of graduated ways
    /// answered at `graduatedReviewTimes`, each in any order.
    init(ways: [(way: CardWay, standing: WayStanding)], graduatedDueTimes: [Date], graduatedReviewTimes: [Date]) {
        self.ways = ways
        self.graduatedDueTimes = graduatedDueTimes.sorted()
        self.graduatedReviewTimes = graduatedReviewTimes.sorted()
    }

    /// How many graduated ways in Lucas's reviews, either way, are due by
    /// `horizon`.
    func graduatedDue(by horizon: Date) -> Int {
        Self.count(of: graduatedDueTimes, while: { $0 <= horizon })
    }

    /// How many reviews of graduated ways Lucas answered in the Ficha's day
    /// `now` is in, for a day that starts at the hour `hour`, by `calendar`:
    /// those the reviews a day count, on every device, once they sync, and
    /// of cards no longer in his reviews too. A day before the start the
    /// planners gave counts none.
    func graduatedReviews(onTheFichasDayOf now: Date, startingAt hour: Int, calendar: Calendar) -> Int {
        let start = calendar.startOfFichasDay(for: now, startingAt: hour)
        let end = calendar.startOfNextFichasDay(after: now, startingAt: hour)
        return Self.count(of: graduatedReviewTimes, while: { $0 < end })
            - Self.count(of: graduatedReviewTimes, while: { $0 < start })
    }

    /// How many of `times`, in order, `isEarly` holds for, as it holds for
    /// those before some time alone: found by halving, so a widget's 200
    /// looks stay quick however long the log is.
    private static func count(of times: [Date], while isEarly: (Date) -> Bool) -> Int {
        var low = 0
        var high = times.count
        while low < high {
            let middle = (low + high) / 2
            if isEarly(times[middle]) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}

/// A deck in the queue new ways come from, at its place (ADR 0034).
struct PlacedDeck: Sendable, Comparable {
    /// The deck's whole name, or `""` for Default.
    let deck: String
    /// Its place: the queue goes from the earliest to the latest.
    let place: Date

    /// Whether `first` goes before `second` in the queue: at an earlier
    /// place, or at the same one, such as two decks an import brought, by
    /// name, as on every device.
    static func < (first: PlacedDeck, second: PlacedDeck) -> Bool {
        (first.place, first.deck) < (second.place, second.deck)
    }
}
