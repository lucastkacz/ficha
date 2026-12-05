import Foundation
import Testing

@testable import FichaCore

/// The queue new cards come from (ADR 0034) over generated cases, each from
/// its own seed, so a case that fails comes out the same when it runs again:
/// cards in a few decks, Default among them, each with a home and maybe other
/// decks, some set aside on their own, some met, some going both ways, with
/// some decks set aside and some at a place a move gave them (#622).
struct QueueRuleTests {
    @Test(
        "in every generated case, the queue holds no set-aside deck, and each card in reviews brings its new way once, with one of its decks not set aside, the first of them whose turn comes",
        .bug(id: 622), .timeLimit(.minutes(1)), arguments: 0..<300)
    func aSetAsideDeckTakesNoTurn(seed: Int) throws {
        let generated = GeneratedQueueCase(seed: seed)
        let cards = CardsInReviews(
            generated.cards, queuePlaces: generated.queuePlaces, setAsideDecks: generated.setAsideDecks,
            log: generated.log)
        let decks = Dictionary(uniqueKeysWithValues: generated.cards.map { ($0.id, $0.decks) })
        let queued = cards.decksInQueueOrder
        let rank = cards.ranks(in: cards.queue)

        // Drains the queue as the review panel brings new ways, one deck's
        // turn at a time.
        var remaining = cards.newWays
        var came: [CardWay] = []
        while true {
            let turn = cards.fromTheFirstDeck(remaining)
            guard let first = turn.first else {
                break
            }
            let place = rank(first.cardID)
            try #require(place < queued.count, "seed \(seed): card \(first.cardID) comes with no deck in the queue")
            let deck = queued[place]
            for way in turn {
                let wayDecks = decks[way.cardID] ?? []
                #expect(wayDecks.contains(deck), "seed \(seed): card \(way.cardID) came with \(deck)")
                // The first of its decks whose turn comes.
                let firstOfItsDecks = wayDecks.compactMap { queued.firstIndex(of: $0) }.min()
                #expect(firstOfItsDecks == place, "seed \(seed): card \(way.cardID)")
            }
            came += turn
            remaining.removeAll { turn.contains($0) }
        }

        let cameCards = came.map { $0.cardID }
        #expect(queued.allSatisfy { !generated.setAsideDecks.contains($0) }, "seed \(seed)")
        #expect(Set(cameCards).count == came.count, "seed \(seed): a card came twice")
        #expect(Set(came) == generated.newWaysInReviews, "seed \(seed)")
        for card in generated.cards where card.standing == .inReviews {
            let notSetAside = card.decks.filter { !generated.setAsideDecks.contains($0) }
            #expect(!notSetAside.isEmpty, "seed \(seed): card \(card.id)")
            #expect(notSetAside.allSatisfy { queued.contains($0) }, "seed \(seed): card \(card.id)")
        }
    }

    // Some of the case's decks, in an order the seed picks, go first, then
    // last, as one of Ficha's folders comes in (#645). A card in several
    // decks comes with the first of them whose turn comes, so where a deck
    // is listed follows the cards it shares, not its place alone (#622):
    // where each deck goes is checked with each card in its home alone, and
    // the rest with the cards as the case made them too.
    @Test(
        "in every generated case, decks put first or last in their order come so among the decks with new cards, the others keeping their order, as one move after another of each would put them, and when they go first, the finish date of the last of them is that deck's in the queue after the move",
        .bug(id: 645), .timeLimit(.minutes(1)), arguments: 0..<300)
    func decksPutFirstOrLastComeInTheirOrder(seed: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        let now = start + 2 * day
        let settings = ReviewSettings.defaults
        let generated = GeneratedQueueCase(seed: seed)
        var random = SeededGenerator(seed: seed + 1_000)
        let picked = GeneratedQueueCase.decks.filter { _ in Bool.random(using: &random) }.shuffled(using: &random)
        let homesAlone: [(id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date)] =
            generated.cards.map { card in (card.id, card.standing, [card.decks[0]], card.bothWays, card.createdAt) }

        for inHomesAlone in [false, true] {
            let cards = CardsInReviews(
                inHomesAlone ? homesAlone : generated.cards, queuePlaces: generated.queuePlaces,
                setAsideDecks: generated.setAsideDecks, log: generated.log)
            let before = cards.decksWithNewWays().map(\.deck)
            let moved = picked.filter(before.contains)
            let others = before.filter { !moved.contains($0) }
            for first in [true, false] {
                let label = "seed \(seed), \(inHomesAlone ? "homes alone" : "as made"), \(first ? "first" : "last")"
                let placed = cards.placing(cards.places(putting: picked, first: first, now: now))
                var stepped = cards
                for deck in first ? Array(moved.reversed()) : moved {
                    stepped = stepped.placing(stepped.places(putting: deck, at: first ? .first : .last, now: now))
                }
                let after = placed.decksWithNewWays().map(\.deck)

                #expect(placed == stepped, "\(label): picked \(picked)")
                if inHomesAlone {
                    let expected = first ? moved + others : others + moved
                    #expect(after == expected, "\(label): picked \(picked), before \(before)")
                }
                if first {
                    let finish = settings.finishDate(
                        ofTheLastOf: picked, first: true, in: cards, now: now, calendar: calendar)
                    let lastOfThem = settings.queue(of: placed, now: now, calendar: calendar)
                        .last { moved.contains($0.deck) }
                    #expect(finish == lastOfThem?.finish, "\(label): picked \(picked)")
                }
            }
        }
    }
}

/// A case the seed makes, with the new ways the test expects of it worked
/// out from how it was made.
private struct GeneratedQueueCase {
    static let decks = ["", "Arte", "Historia", "Idiomas::Inglés", "Idiomas::Francés", "Música"]

    let cards: [(id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date)]
    let setAsideDecks: Set<String>
    let queuePlaces: [String: Date]
    let log: [ReviewLogEntry]
    /// Each card in Lucas's reviews' new way: its front-first way, or, once
    /// it was met, its back-first way, when it goes both ways.
    let newWaysInReviews: Set<CardWay>

    init(seed: Int) {
        var random = SeededGenerator(seed: seed)
        let setAsideDecks = Set(Self.decks.filter { _ in Int.random(in: 0..<3, using: &random) == 0 })
        var queuePlaces: [String: Date] = [:]
        for deck in Self.decks where Int.random(in: 0..<4, using: &random) == 0 {
            queuePlaces[deck] = start + TimeInterval(Int.random(in: 0..<30, using: &random))
        }
        var cards: [(id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date)] = []
        var log: [ReviewLogEntry] = []
        var newWays: Set<CardWay> = []
        for id in Int64(1)...Int64.random(in: 1...20, using: &random) {
            let home = Self.decks[Int.random(in: 0..<Self.decks.count, using: &random)]
            let others = Self.decks.filter { $0 != home && Int.random(in: 0..<3, using: &random) == 0 }
                .shuffled(using: &random)
            let decks = [home] + others
            let buriedAt: Date? = Int.random(in: 0..<10, using: &random) == 0 ? start : nil
            let standing = CardStanding(
                flag: nil, buriedAt: buriedAt,
                setAsideBy: CardStanding.setAsideDecks(of: decks, among: setAsideDecks))
            let bothWays = Bool.random(using: &random)
            // Cards that came in at once too, whose decks go by name.
            let createdAt = start + TimeInterval(Int(id) / 2)
            cards.append((id: id, standing: standing, decks: decks, bothWays: bothWays, createdAt: createdAt))
            let met = Int.random(in: 0..<3, using: &random) == 0
            if met {
                log.append(review(.good, at: start + day, cardID: id, uuid: fixedID(at: start, kind: Int(id))))
            }
            guard standing == .inReviews else {
                continue
            }
            if !met {
                newWays.insert(CardWay(cardID: id, way: .frontFirst))
            } else if bothWays {
                newWays.insert(CardWay(cardID: id, way: .backFirst))
            }
        }
        self.cards = cards
        self.setAsideDecks = setAsideDecks
        self.queuePlaces = queuePlaces
        self.log = log
        newWaysInReviews = newWays
    }
}

/// SplitMix64: numbers that look random, the same for the same seed in
/// every run.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}
