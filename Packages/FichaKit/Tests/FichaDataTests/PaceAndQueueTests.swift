import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the pace and the queue of decks new cards come from (ADR 0034):
/// the new cards a day, for every deck together, come from the first deck in
/// the queue alone, and each deck in the queue has a finish date. They start
/// at 9 in the morning of Wednesday the 14th in Buenos Aires, when active
/// hours start, on a new install, with Ficha's settings.
/// `mockups/tools/check-engine.js` copies some of these cases into the web
/// mocks' toy engine: run it after changing one (`mockups/README.md`).
struct PaceAndQueueTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let settings = ReviewSettings.defaults

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    @Test(
        "a new install starts at Steady, of Chill, Steady and Faster, 1, 2 and 4 new cards a day, with a desired retention of 85%",
        .bug(id: 490))
    func aNewInstallStartsAtSteady() throws {
        let progress = try engine.progressSettings()

        #expect(Pace.allCases.map(\.newCardsPerDay) == [1, 2, 4])
        #expect([1, 2, 4, 5].map { Pace(newCardsPerDay: $0) } == [.chill, .steady, .faster, nil])
        #expect(Pace(newCardsPerDay: progress.newCardsPerDay) == .steady)
        #expect(progress.scheduler.desiredRetention == 0.85)
        #expect(progress == settings.progress)
    }

    // Lenguaje's ubuntu was met the day before. Two of Arte's cards come in,
    // Historia's one a minute later, and Arte's third a minute after that:
    // Arte came in first, so all its cards go ahead of Historia's.
    @Test(
        "at Steady, new cards come from the first deck in the queue alone, 2 a day, until it has none left, and then from the next, while the cards already met keep coming from every deck",
        .bug(id: 490))
    func newCardsComeFromTheFirstDeckAlone() throws {
        time.move(to: try morning(of: 13, in: calendar))
        let ubuntu = try newCardInDeck("ubuntu", deck: "Lenguaje", in: engine)
        try engine.meet(ubuntu)
        time.move(to: try morning(of: 14, in: calendar))
        var arte = try ["La Gioconda", "Las Meninas"].map { try newCardInDeck($0, deck: "Arte", in: engine) }
        time.advance(by: minutes(1))
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        time.advance(by: minutes(1))
        arte.append(try newCardInDeck("El Grito", deck: "Arte", in: engine))

        let firstDay = try meetEachNewCard()
        time.move(to: try morning(of: 15, in: calendar))
        let reviewsNextDay = try engine.reviewNow(settings).filter { !$0.isNew }.map(\.card.id)
        let secondDay = try meetEachNewCard()

        #expect(firstDay == arte.prefix(2).map(\.id))
        #expect(reviewsNextDay == [ubuntu.id] + arte.prefix(2).map(\.id))
        #expect(secondDay == [arte[2].id, coliseo.id])
    }

    // Idiomas::Inglés' hello comes in, Idiomas::Francés' bonjour a minute
    // later, and Inglés' goodbye a minute after that: two decks in the
    // folder Idiomas, Inglés first, so both its cards go ahead of bonjour.
    @Test(
        "two decks in one folder each take their own turn in the queue of new cards, the first deck's cards all ahead of the second's, never the folder's",
        .bug(id: 620))
    func decksInAFolderTakeTheirOwnTurns() throws {
        let hello = try newCardInDeck("hello", deck: "Idiomas::Inglés", in: engine)
        time.advance(by: minutes(1))
        let bonjour = try newCardInDeck("bonjour", deck: "Idiomas::Francés", in: engine)
        time.advance(by: minutes(1))
        let goodbye = try newCardInDeck("goodbye", deck: "Idiomas::Inglés", in: engine)

        let queued = try queuedDecks()
        let firstDay = try meetEachNewCard()
        time.move(to: try morning(of: 15, in: calendar))
        let secondDay = try meetEachNewCard()

        #expect(queued == ["Idiomas::Inglés", "Idiomas::Francés"])
        #expect(firstDay == [hello.id, goodbye.id])
        #expect(secondDay == [bonjour.id])
    }

    // Each deck comes in a minute after the one before it; Arte::Barroco,
    // in the folder Arte, comes in as a deck of its own, and Música with it,
    // after it by name.
    @Test(
        "a deck that comes in goes last in the queue, or first when asked, and can move to any place, a deck in a folder too",
        .bug(id: 490), .bug(id: 620))
    func aDeckThatComesInGoesLast() throws {
        try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        time.advance(by: minutes(1))
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        time.advance(by: minutes(1))
        try newCardInDeck("Las Meninas", deck: "Arte::Barroco", in: engine)
        let inAFolder = try queuedDecks()
        try newCardInDeck("Bach", deck: "Música", in: engine)
        let lastIn = try queuedDecks()
        time.advance(by: minutes(1))
        let ubuntu = try newCardInDeck("ubuntu", deck: "Lenguaje", in: engine)
        try engine.moveInQueue(deck: "Lenguaje", to: .first)
        let firstIn = try queuedDecks()
        let newCards = try engine.reviewNow(settings)
        try engine.moveInQueue(deck: "Lenguaje", to: .at(2))
        let third = try queuedDecks()
        try engine.moveInQueue(deck: "Arte", to: .last)

        #expect(inAFolder == ["Arte", "Historia", "Arte::Barroco"])
        #expect(lastIn == ["Arte", "Historia", "Arte::Barroco", "Música"])
        #expect(firstIn == ["Lenguaje", "Arte", "Historia", "Arte::Barroco", "Música"])
        #expect(newCards == [.new(ubuntu)])
        #expect(third == ["Arte", "Historia", "Lenguaje", "Arte::Barroco", "Música"])
        #expect(try queuedDecks() == ["Historia", "Lenguaje", "Arte::Barroco", "Música", "Arte"])
    }

    // Each deck comes in a minute after the one before it: Arte with La
    // Gioconda, Historia with Coliseo, Música with Bach, which is then put
    // in Arte too, and Coliseo in Viajes, which holds no card of its own.
    @Test(
        "a card in two decks comes new once, with the first of its decks whose turn comes, and a deck holding only cards of other decks takes a place in the queue",
        .bug(id: 622))
    func aCardInTwoDecksComesWithTheFirstOfThem() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        time.advance(by: minutes(1))
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        time.advance(by: minutes(1))
        let bach = try newCardInDeck("Bach", deck: "Música", in: engine)
        try engine.addToDeck([bach.id], deck: "Arte")
        try engine.addToDeck([coliseo.id], deck: "Viajes")

        let queued = try queuedDecks()
        let firstDay = try meetEachNewCard()
        time.move(to: try morning(of: 15, in: calendar))
        let secondDay = try meetEachNewCard()

        #expect(queued.contains("Viajes"))
        #expect(firstDay == [gioconda.id, bach.id])
        #expect(secondDay == [coliseo.id])
        #expect(try engine.reviewLog().filter { $0.cardID == bach.id }.count == 1)
    }

    // Each deck comes in a minute after the one before it: Arte with La
    // Gioconda, Historia with Coliseo, Música with Bach, which is then put
    // in Arte too. Arte is set aside, so Bach stays in reviews through
    // Música, and comes on Música's turn, after Coliseo, not on Arte's.
    @Test(
        "a set-aside deck takes no turn in the queue, not even for a card that stays in reviews through another of its decks, which comes on that deck's turn",
        .bug(id: 622))
    func aSetAsideDeckTakesNoTurnForACardInAnotherDeck() throws {
        try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        time.advance(by: minutes(1))
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        time.advance(by: minutes(1))
        let bach = try newCardInDeck("Bach", deck: "Música", in: engine)
        try engine.addToDeck([bach.id], deck: "Arte")
        try engine.setAside(deck: "Arte")

        let queued = try queuedDecks()
        let firstDay = try meetEachNewCard()

        #expect(queued == ["Historia", "Música"])
        #expect(firstDay == [coliseo.id, bach.id])
    }

    // Each deck comes in a minute after the one before it.
    @Test("a set-aside deck leaves the queue and comes back to its place", .bug(id: 490))
    func aSetAsideDeckLeavesTheQueue() throws {
        try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        time.advance(by: minutes(1))
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        time.advance(by: minutes(1))
        try newCardInDeck("Bach", deck: "Música::Barroco", in: engine)

        try engine.setAside(deck: "Arte")
        let setAside = try queuedDecks()
        let newWhileSetAside = try engine.reviewNow(settings)
        try engine.stopSettingAside(deck: "Arte")
        let back = try queuedDecks()

        #expect(setAside == ["Historia", "Música::Barroco"])
        #expect(newWhileSetAside == [.new(coliseo)])
        #expect(back == ["Arte", "Historia", "Música::Barroco"])
    }

    // Nothing is met yet today, so today still brings 2 new cards: Arte's 3
    // are met tomorrow, the 15th, if every day has appearances, or by the
    // 16th if five days in seven do; Historia's 4, after them, by the 17th,
    // or the 19th.
    @Test(
        "a deck's finish date is a range from the pace and the new cards of the decks ahead of it in the queue, and moves later as days go by without appearances",
        .bug(id: 490))
    func aDecksFinishDate() throws {
        for front in ["La Gioconda", "Las Meninas", "El Grito"] {
            try newCardInDeck(front, deck: "Arte", in: engine)
        }
        time.advance(by: minutes(1))
        for front in ["Coliseo", "Partenón", "Machu Picchu", "Chichén Itzá"] {
            try newCardInDeck(front, deck: "Historia", in: engine)
        }
        var faster = settings
        faster.newCardsPerDay = Pace.faster.newCardsPerDay
        var noNewCards = settings
        noNewCards.newCardsPerDay = 0

        let today = try engine.queue(settings)
        let atFaster = try engine.queue(faster)
        let withNoNewCards = try engine.queue(noNewCards)
        time.move(to: try morning(of: 17, in: calendar))

        #expect(
            try today == [
                QueuedDeck(deck: "Arte", newCards: 3, finish: finish(15, 16)),
                QueuedDeck(deck: "Historia", newCards: 4, finish: finish(17, 19)),
            ])
        #expect(
            try atFaster == [
                QueuedDeck(deck: "Arte", newCards: 3, finish: finish(14, 14)),
                QueuedDeck(deck: "Historia", newCards: 4, finish: finish(15, 16)),
            ])
        #expect(withNoNewCards.map(\.finish) == [nil, nil])
        #expect(
            try engine.queue(settings) == [
                QueuedDeck(deck: "Arte", newCards: 3, finish: finish(18, 19)),
                QueuedDeck(deck: "Historia", newCards: 4, finish: finish(20, 22)),
            ])
    }

    // La Gioconda goes both ways, so its back-first way, still to come,
    // counts beside it: Arte has 3 new ways, of which today brings 2 at
    // Steady, and the last tomorrow, the 15th; at Faster, all 3 today. Met
    // front first, it leaves its back-first way and Las Meninas, and today
    // still brings 1 at Steady, 3 at Faster. At 22:00, when active hours
    // end, today brings none.
    @Test(
        "a deck's finish date counts a card's back-first way still to come and the new cards met today, and today brings none once active hours are over",
        .bug(id: 490))
    func aDecksFinishDateCountsWhatTodayStillBrings() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        let bothWays = try #require(try engine.setBothWays(true, of: [gioconda.id]).first)
        var faster = settings
        faster.newCardsPerDay = Pace.faster.newCardsPerDay

        let beforeMeetingIt = try engine.queue(settings)
        let beforeMeetingItAtFaster = try engine.queue(faster)
        try engine.meet(bothWays)
        let afterMeetingIt = try engine.queue(settings)
        let afterMeetingItAtFaster = try engine.queue(faster)
        time.advance(by: hours(13))

        #expect(try beforeMeetingIt == [QueuedDeck(deck: "Arte", newCards: 3, finish: finish(15, 16))])
        #expect(try beforeMeetingItAtFaster == [QueuedDeck(deck: "Arte", newCards: 3, finish: finish(14, 14))])
        #expect(try afterMeetingIt == [QueuedDeck(deck: "Arte", newCards: 2, finish: finish(15, 16))])
        #expect(try afterMeetingItAtFaster == [QueuedDeck(deck: "Arte", newCards: 2, finish: finish(14, 14))])
        #expect(try engine.queue(faster) == [QueuedDeck(deck: "Arte", newCards: 2, finish: finish(15, 16))])
    }

    // Música, Historia and Arte come in at once, as an import's decks do.
    @Test("decks that came in at once go in the queue by name, and a move parts them", .bug(id: 490))
    func decksThatCameInAtOnceGoByName() throws {
        for deck in ["Música", "Historia", "Arte"] {
            try newCardInDeck("Una de \(deck)", deck: deck, in: engine)
        }
        let atOnce = try queuedDecks()
        try engine.moveInQueue(deck: "Música", to: .at(1))

        #expect(atOnce == ["Arte", "Historia", "Música"])
        #expect(try queuedDecks() == ["Arte", "Música", "Historia"])
    }

    // Arte, Biología and Música come in at once, as an import's decks do,
    // and Historia a minute later. Historia moves last, where it is, while
    // Música is set aside, so the move passes no deck: back, Música goes
    // between Biología and Historia again.
    @Test("a move that passes no deck changes no place, not even of decks that came in at once", .bug(id: 490))
    func aMoveThatPassesNoDeckChangesNoPlace() throws {
        for deck in ["Arte", "Biología", "Música"] {
            try newCardInDeck("Una de \(deck)", deck: deck, in: engine)
        }
        time.advance(by: minutes(1))
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)

        try engine.setAside(deck: "Música")
        try engine.moveInQueue(deck: "Historia", to: .last)
        try engine.stopSettingAside(deck: "Música")

        #expect(try queuedDecks() == ["Arte", "Biología", "Música", "Historia"])
    }

    // Arte, Biología, Historia and Música come in at once, and Música is set
    // aside. Arte moves after Biología, which goes a second earlier, so
    // Historia keeps its place: back, Música goes last again.
    @Test("a move among decks that came in at once parts those it passes, not the deck after them", .bug(id: 490))
    func aMoveAmongDecksThatCameInAtOncePartsThoseItPasses() throws {
        for deck in ["Arte", "Biología", "Historia", "Música"] {
            try newCardInDeck("Una de \(deck)", deck: deck, in: engine)
        }

        try engine.setAside(deck: "Música")
        try engine.moveInQueue(deck: "Arte", to: .at(1))
        try engine.stopSettingAside(deck: "Música")

        #expect(try queuedDecks() == ["Biología", "Arte", "Historia", "Música"])
    }

    // Arte, Biología, Historia, Música and Zoología come in at once, and
    // Zoología is set aside. Biología moves after Historia, with Arte before
    // them and Música after them at the same place as them, so Biología and
    // Música go later: back, Zoología goes ahead of them.
    @Test("a move with decks at one place on either side of those it passes parts those after them too", .bug(id: 490))
    func aMoveWithDecksAtOnePlaceOnEitherSidePartsTheDecksAfterThem() throws {
        for deck in ["Arte", "Biología", "Historia", "Música", "Zoología"] {
            try newCardInDeck("Una de \(deck)", deck: deck, in: engine)
        }

        try engine.setAside(deck: "Zoología")
        try engine.moveInQueue(deck: "Biología", to: .at(2))
        try engine.stopSettingAside(deck: "Zoología")

        #expect(try queuedDecks() == ["Arte", "Historia", "Zoología", "Biología", "Música"])
    }

    /// The decks in the queue now, first to last, by name.
    private func queuedDecks() throws -> [String] {
        try engine.queue(settings).map(\.deck)
    }

    /// Meets each new card review now brings, one after another, until it
    /// brings none, and returns their ids in that order.
    private func meetEachNewCard() throws -> [Int64] {
        var met: [Int64] = []
        while met.count < 10, let new = try engine.reviewNow(settings).first(where: \.isNew) {
            try engine.meet(new.card)
            met.append(new.card.id)
        }
        return met
    }

    /// A finish date from the start of the day `soonest` of October 2026 to
    /// the start of the day `latest`, in Buenos Aires.
    private func finish(_ soonest: Int, _ latest: Int) throws -> FinishDate {
        func start(of day: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: day)))
        }
        return FinishDate(soonest: try start(of: soonest), latest: try start(of: latest))
    }
}

extension PanelCard {
    /// Whether the review panel brings the card's way new.
    fileprivate var isNew: Bool {
        if case .new = self { true } else { false }
    }
}
