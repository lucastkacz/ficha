import FichaCore
import Foundation
import GRDB
import Testing

// For a row written as a Ficha from before other decks can leave it.
@testable import FichaData

/// Tests on decks (ADR 0024, ADR 0052): each card lives in one, its home,
/// Default until it's moved, and may be in others too, with one progress
/// (#622), a deck sits in a folder by its whole name, `Arte::Pintura` in the
/// folder Arte, and each deck holds its own cards alone, on the default
/// scheduler. They start at 9 in the morning in Buenos
/// Aires, when active hours start.
struct DecksTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    @Test("every card starts in Default, which the decks list while it holds cards, buried ones too")
    func everyCardStartsInDefault() throws {
        #expect(try engine.decks().isEmpty)

        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try engine.bury(petricor.id)

        #expect(try engine.cards().map(\.deck) == [Deck.defaultName])
        #expect(try engine.decks() == [Deck(name: Deck.defaultName)])
        try engine.delete([petricor.id])
        #expect(try engine.decks().isEmpty)
    }

    // A deck in a folder makes no deck of the folder's name, and one made
    // twice is the same deck.
    @Test(
        "a deck made with no cards stays listed, its levels cleaned up, alone, with no deck of its folder's name; a blank name or Default's is refused",
        .bug(id: 620))
    func makingADeck() throws {
        #expect(try engine.makeDeck(named: " Arte :: Pintura ") == "Arte::Pintura")
        #expect(try engine.makeDeck(named: "Arte::::Pintura") == "Arte::Pintura")
        try engine.makeDeck(named: "Historia")

        #expect(try engine.decks().map(\.name) == ["Arte::Pintura", "Historia"])
        #expect(throws: EngineError.blankDeckName) { try engine.makeDeck(named: " :: ") }
        #expect(throws: EngineError.defaultDeckName("default")) { try engine.makeDeck(named: "default") }
        #expect(throws: EngineError.defaultDeckName("Default")) { try engine.makeDeck(named: "Default::Arte") }
        #expect(try engine.makeDeck(named: "Arte::Default") == "Arte::Default")
    }

    @Test(
        "Change Deck moves cards to a deck, each keeping its progress, its review log and its tags, and back to Default"
    )
    func changeDeckKeepsEverythingElse() throws {
        let ubuntu = try engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos.", tags: ["filosofía"]))
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try engine.climb(ubuntu, goods: 2, movingForward: time)
        let log = try engine.reviewLog()
        let standing = try engine.standing(of: ubuntu.id, with: scheduler)

        try engine.changeDeck(of: [ubuntu.id, petricor.id], to: " Filosofía :: África ")

        #expect(try engine.cards().map(\.deck) == ["Filosofía::África", "Filosofía::África"])
        #expect(try engine.cards().map(\.tags) == [["filosofía"], []])
        #expect(try engine.reviewLog() == log)
        #expect(try engine.standing(of: ubuntu.id, with: scheduler) == standing)
        #expect(try engine.decks().map(\.name) == ["Filosofía::África"])

        try engine.changeDeck(of: [petricor.id], to: Deck.defaultName)

        #expect(try engine.cards().map(\.deck) == ["Filosofía::África", Deck.defaultName])
        #expect(try engine.decks().map(\.name) == [Deck.defaultName, "Filosofía::África"])
    }

    @Test("Change Deck refuses a blank deck, Default's name and a card that isn't there, moving no card")
    func changeDeckRefuses() throws {
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))

        #expect(throws: EngineError.blankDeckName) { try engine.changeDeck(of: [petricor.id], to: "  ") }
        #expect(throws: EngineError.defaultDeckName("Default")) {
            try engine.changeDeck(of: [petricor.id], to: "Default")
        }
        #expect(throws: EngineError.cardNotFound(99)) { try engine.changeDeck(of: [petricor.id, 99], to: "Arte") }
        #expect(try engine.cards().map(\.deck) == [Deck.defaultName])
        #expect(try engine.decks().map(\.name) == [Deck.defaultName])
    }

    // Artes starts as Arte does, and is in no folder; Arte is a deck of its
    // own beside the folder Arte.
    @Test(
        "a deck lists its own cards alone, those set aside on their own too, and a folder those of its decks",
        .bug(id: 539), .bug(id: 620))
    func aDeckListsItsOwnCards() throws {
        let gioconda = try engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo."))
        let pieta = try engine.create(card(.concept, front: "La Piedad", back: "De Miguel Ángel."))
        let guernica = try engine.create(card(.concept, front: "Guernica", back: "De Picasso."))
        let fuga = try engine.create(card(.concept, front: "fuga", back: "Una forma musical."))
        try engine.changeDeck(of: [gioconda.id, guernica.id], to: "Arte::Pintura")
        try engine.changeDeck(of: [pieta.id], to: "Arte")
        try engine.changeDeck(of: [fuga.id], to: "Artes")
        try engine.bury(guernica.id)

        #expect(try engine.cardRows(in: .deck("Arte"), with: scheduler).map(\.card.front) == ["La Piedad"])
        #expect(
            try engine.cardRows(in: .folder("Arte"), with: scheduler).map(\.card.front) == [
                "La Gioconda", "Guernica",
            ])
        #expect(
            try engine.cardRows(in: .deck("Arte::Pintura"), with: scheduler).map(\.card.front) == [
                "La Gioconda", "Guernica",
            ])
        #expect(try engine.cardRows(in: .deck("Artes"), with: scheduler).map(\.card.front) == ["fuga"])
    }

    // Arte::Escultura has no card; Default holds the one left there.
    @Test(
        "the decks count each deck's own cards and those due, none of another deck's, Default first",
        .bug(id: 620))
    func theDecksCounts() throws {
        let gioconda = try engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo."))
        let guernica = try engine.create(card(.concept, front: "Guernica", back: "De Picasso."))
        let pieta = try engine.create(card(.concept, front: "La Piedad", back: "De Miguel Ángel."))
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        let fuga = try engine.create(card(.concept, front: "fuga", back: "Una forma musical."))
        try engine.meet(gioconda)
        try engine.meet(pieta)
        try engine.meet(petricor)
        try engine.changeDeck(of: [gioconda.id, guernica.id], to: "Arte::Pintura")
        try engine.changeDeck(of: [pieta.id], to: "Arte")
        try engine.changeDeck(of: [fuga.id], to: "Música")
        try engine.makeDeck(named: "Arte::Escultura")
        time.advance(by: days(1))

        let counted = try engine.countedDecks(with: scheduler)

        #expect(counted.map(\.deck.name) == [Deck.defaultName, "Arte", "Arte::Escultura", "Arte::Pintura", "Música"])
        #expect(
            counted.map(\.counts) == [
                DeckCounts(cards: 1, due: 1), DeckCounts(cards: 1, due: 1), DeckCounts(cards: 0, due: 0),
                DeckCounts(cards: 2, due: 1), DeckCounts(cards: 1, due: 0),
            ])
    }

    // A deck's grid lists the cards set aside on their own too, dimmed, so
    // its count says as many cards as its grid shows, and those due leave
    // them out, as they won't show up (#539).
    @Test(
        "a deck counts the cards set aside on their own, as its grid lists them, though never among those due",
        .bug(id: 539))
    func aDeckCountsItsSetAsideCards() throws {
        let pintura = "Arte::Pintura"
        let gioconda = try engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo."), deck: pintura)
        let guernica = try engine.create(card(.concept, front: "Guernica", back: "De Picasso."), deck: pintura)
        try engine.meet(gioconda)
        try engine.meet(guernica)
        try engine.bury(guernica.id)
        time.advance(by: days(1))

        let counted = try engine.countedDecks(with: scheduler)
        let listed = try engine.cardRows(in: .deck(pintura), with: scheduler)

        #expect(counted.map(\.deck.name) == [pintura])
        #expect(counted.map(\.counts) == [DeckCounts(cards: 2, due: 1)])
        #expect(listed.map(\.card.front) == ["La Gioconda", "Guernica"])
    }

    // petricor lives in Lenguaje and is added to Historia, which holds
    // Coliseo, a minute later: Lenguaje's turn in the queue comes first, and
    // Steady brings 2 new cards a day, petricor and then Historia's.
    @Test(
        "a card added to a second deck shows in both decks' listings and counts, keeping its home, and comes once in review now and once in a review",
        .bug(id: 622))
    func aCardAddedToASecondDeckShowsInBoth() throws {
        let settings = ReviewSettings.defaults
        let petricor = try newCardInDeck("petricor", deck: "Lenguaje", in: engine)
        time.advance(by: minutes(1))
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)

        try engine.addToDeck([petricor.id], deck: "Historia")
        let newCards = try engine.reviewNow(settings).map(\.card.id)
        try engine.meet(petricor)
        time.advance(by: days(1))
        let reviews = try engine.reviewNow(settings).filter { $0.card.id == petricor.id }
        let counted = try engine.countedDecks(with: scheduler)

        #expect(try engine.cards().map(\.decks) == [["Lenguaje", "Historia"], ["Historia"]])
        #expect(try engine.cards().map(\.deck) == ["Lenguaje", "Historia"])
        #expect(
            try Set(engine.cardRows(in: .deck("Historia"), with: scheduler).map(\.id)) == [petricor.id, coliseo.id])
        #expect(try engine.cardRows(in: .deck("Lenguaje"), with: scheduler).map(\.id) == [petricor.id])
        #expect(counted.map(\.deck.name) == ["Historia", "Lenguaje"])
        #expect(counted.map(\.counts.cards) == [2, 1])
        #expect(newCards.filter { $0 == petricor.id }.count == 1)
        #expect(try engine.reviewLog().map(\.cardID) == [petricor.id])
        #expect(reviews.count == 1)
    }

    // La Gioconda lives in Arte, met, and is added to Historia and Museos.
    @Test(
        "Add to Deck puts a deck among a card's decks once, its home first, and Remove from This Deck takes one out, its home moving to the first of the others, keeping its progress, and never takes its last deck",
        .bug(id: 622))
    func addingAndRemovingDecks() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.meet(gioconda)
        let standing = try engine.standing(of: gioconda.id, with: scheduler)

        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.addToDeck([gioconda.id], deck: "Museos")
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.addToDeck([gioconda.id], deck: "Arte")
        let added = try engine.cards().map(\.decks)
        try engine.removeFromDeck([gioconda.id], deck: "Historia")
        let outOfHistoria = try engine.cards().map(\.decks)
        try engine.removeFromDeck([gioconda.id], deck: "Arte")
        let outOfItsHome = try engine.cards().map(\.decks)

        #expect(added == [["Arte", "Historia", "Museos"]])
        #expect(outOfHistoria == [["Arte", "Museos"]])
        #expect(outOfItsHome == [["Museos"]])
        #expect(throws: EngineError.cardInOneDeck(gioconda.id, deck: "Museos")) {
            try engine.removeFromDeck([gioconda.id], deck: "Museos")
        }
        #expect(try engine.cards().map(\.decks) == [["Museos"]])
        #expect(try engine.standing(of: gioconda.id, with: scheduler) == standing)
        #expect(try engine.reviewLog().map(\.cardID) == [gioconda.id])
    }

    // petricor lives in Default and is in Lenguaje too; serendipia lives in
    // Lenguaje and is in Default too.
    @Test(
        "Default is a deck among a card's decks like any other: Remove from This Deck on Default moves a card's home to its next deck, or takes Default out of its other decks",
        .bug(id: 622))
    func defaultAmongACardsDecks() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let serendipia = try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        try engine.addToDeck([petricor.id], deck: "Lenguaje")
        try engine.addToDeck([serendipia.id], deck: Deck.defaultName)
        let added = try engine.cards().map(\.decks)

        try engine.removeFromDeck([petricor.id, serendipia.id], deck: Deck.defaultName)

        #expect(added == [[Deck.defaultName, "Lenguaje"], ["Lenguaje", Deck.defaultName]])
        #expect(try engine.cards().map(\.decks) == [["Lenguaje"], ["Lenguaje"]])
    }

    // petricor's row names its home, Palabras, among its other decks too,
    // and Lenguaje twice, as a Ficha from before other decks can leave it
    // through sync.
    @Test(
        "a card whose row names its home among its other decks, or a deck twice, reads each deck once, its home first",
        .bug(id: 622))
    func aHomeRepeatedAmongItsOtherDecksReadsOnce() throws {
        let petricor = try newCardInDeck("petricor", deck: "Palabras", in: engine)
        try engine.write { db in
            try db.execute(
                sql: "UPDATE card SET alsoIn = ? WHERE id = ?",
                arguments: [#"["Palabras", "Lenguaje", "Lenguaje"]"#, petricor.id])
        }

        let read = try #require(try engine.cards().only)

        #expect(read.deck == "Palabras")
        #expect(read.alsoIn == ["Lenguaje"])
        #expect(read.decks == ["Palabras", "Lenguaje"])
    }

    // La Gioconda lives in Arte and is in Historia too.
    @Test(
        "Change Deck from one of a card's other decks replaces that deck alone, from its home moves its home, and never keeps a deck twice",
        .bug(id: 622))
    func changeDeckFromAnotherDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")

        try engine.changeDeck(of: [gioconda.id], to: "Museos", from: "Historia")
        let fromHistoria = try engine.cards().map(\.decks)
        try engine.changeDeck(of: [gioconda.id], to: "Pinturas", from: "Arte")
        let fromItsHome = try engine.cards().map(\.decks)
        try engine.changeDeck(of: [gioconda.id], to: "Museos", from: nil)

        #expect(fromHistoria == [["Arte", "Museos"]])
        #expect(fromItsHome == [["Pinturas", "Museos"]])
        #expect(try engine.cards().map(\.decks) == [["Museos"]])
    }
}
