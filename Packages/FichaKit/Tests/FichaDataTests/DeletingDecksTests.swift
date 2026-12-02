import FichaCore
import Foundation
import Testing

@testable import FichaData

/// Tests on deleting a deck (ADR 0024), as Anki deletes one: the deck goes
/// with every card in it and in no other deck, buried ones too, with their
/// review logs, in one write, while a card in another deck too stays there
/// (#622), and no other deck goes, one whose name starts with its own too
/// (ADR 0052); and nothing Lucas jotted down about a card is lost. Default
/// is never deleted. They start at 9 in the morning in Buenos Aires, when
/// active hours start.
struct DeletingDecksTests {
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        let calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Arte::Escultura has no card, and Guernica is buried. Arte is a deck
    // beside the folder Arte, and Artes starts as Arte does.
    @Test(
        "Delete… counts first the cards it deletes, the deck's alone, buried ones too, changing nothing",
        .bug(id: 620))
    func deleteCountsFirst() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        let guernica = try newCardInDeck("Guernica", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("La Piedad", deck: "Arte", in: engine)
        try newCardInDeck("fuga", deck: "Artes", in: engine)
        try engine.makeDeck(named: "Arte::Escultura")
        try engine.bury(guernica.id)

        let deletion = try engine.deletion(ofDeck: "Arte::Pintura")

        #expect(deletion.deck == "Arte::Pintura")
        #expect(deletion.cards == 2)
        #expect(try engine.deletion(ofDeck: "Arte").cards == 1)
        #expect(try engine.deletion(ofDeck: "Arte::Escultura").cards == 0)
        #expect(try engine.cards().count == 4)
        #expect(try engine.decks().map(\.name) == ["Arte", "Arte::Escultura", "Arte::Pintura", "Artes"])
    }

    // Guernica is buried; Coliseo lives in Historia and petricor in Default.
    // An older version of Ficha, on another device, expanded La Gioconda and
    // followed up La Piedad, and the database keeps those captures (#540).
    @Test(
        "deleting a deck deletes it with every card in it, with their review logs, and no other deck, and keeps the captures that expand or follow up one",
        .bug(id: 540), .bug(id: 620))
    func deletingADeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        let guernica = try newCardInDeck("Guernica", deck: "Arte::Pintura", in: engine)
        let piedad = try newCardInDeck("La Piedad", deck: "Arte::Pintura", in: engine)
        let meninas = try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let petricor = try newCardInDeck("petricor", in: engine)
        try engine.makeDeck(named: "Arte::Escultura")
        for card in [gioconda, piedad, coliseo] {
            try engine.meet(card)
        }
        try engine.bury(guernica.id)
        let expansion = try engine.olderCapture(
            "La Gioconda", note: "También se llama Mona Lisa", expanding: gioconda.id)
        let followUp = try engine.olderCapture("¿Dónde está?", followingUp: piedad.id)
        let standing = try engine.standing(of: coliseo.id, with: scheduler)

        let deletion = try engine.deleteDeck("Arte::Pintura")

        #expect(deletion.cards == 3)
        #expect(try engine.decks().map(\.name) == [Deck.defaultName, "Arte", "Arte::Escultura", "Historia"])
        #expect(try engine.cards().map(\.id) == [meninas.id, coliseo.id, petricor.id])
        #expect(try engine.reviewLog().map(\.cardID) == [coliseo.id])
        #expect(try engine.standing(of: coliseo.id, with: scheduler) == standing)
        let captures = try engine.olderCaptures().map(\.capture)
        #expect(captures.map(\.id) == [expansion.id, followUp.id])
        #expect(captures.map(\.expandsCardID) == [nil, nil])
        #expect(captures.map(\.followsUpCardID) == [nil, nil])
    }

    // Arte is a deck beside the folder Arte, which holds Arte::Pintura, red.
    @Test(
        "deleting a deck whose name is a folder's deletes its own cards alone, and the folder's decks keep theirs and what they have of their own",
        .bug(id: 620))
    func deletingADeckBesideItsFolder() throws {
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.setColor(.red, ofDeck: "Arte::Pintura")

        let deletion = try engine.deleteDeck("Arte")
        let decks = try engine.decks()

        #expect(deletion.cards == 1)
        #expect(try engine.cards().map(\.id) == [gioconda.id])
        #expect(decks == [Deck(name: "Arte::Pintura", color: .red)])
    }

    // La Gioconda lives in Arte, met, and is in Historia and Museos too;
    // Coliseo lives in Historia, and Las Meninas in Arte alone.
    @Test(
        "deleting one of a card's decks leaves it in the others, its home moving to the first left, with its review log, and Delete… counts the cards it deletes and those that stay",
        .bug(id: 622))
    func deletingOneOfACardsDecks() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.addToDeck([gioconda.id], deck: "Museos")
        try engine.meet(gioconda)
        let standing = try engine.standing(of: gioconda.id, with: scheduler)

        let asked = try engine.deletion(ofDeck: "Arte")
        let deleted = try engine.deleteDeck("Arte")
        let afterArte = try engine.cards().map(\.decks)
        try engine.deleteDeck("Museos")

        #expect(asked.cards == 1)
        #expect(asked.staying == 1)
        #expect(deleted == asked)
        #expect(afterArte == [["Historia", "Museos"], ["Historia"]])
        #expect(try engine.cards().map(\.id) == [gioconda.id, coliseo.id])
        #expect(try engine.cards().map(\.decks) == [["Historia"], ["Historia"]])
        #expect(try engine.reviewLog().map(\.cardID) == [gioconda.id])
        #expect(try engine.standing(of: gioconda.id, with: scheduler) == standing)
        #expect(try engine.decks().map(\.name) == ["Historia"])
    }

    // La Gioconda is in Arte and in Historia too; Las Meninas in Arte alone,
    // Coliseo in Historia alone, and Bach in Música alone.
    @Test(
        "Delete…'s question says how many cards stay, each in another of its decks, only when some do",
        .bug(id: 622))
    func deletesQuestionSaysWhatStaysOnlyWhenSomeDo() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("Bach", deck: "Música", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")

        let arte = try engine.deletion(ofDeck: "Arte")
        let musica = try engine.deletion(ofDeck: "Música")

        #expect(arte.saysWhatStays)
        #expect(arte.cards == 1)
        #expect(arte.staying == 1)
        #expect(!musica.saysWhatStays)
        #expect(musica.cards == 1)
        #expect(musica.staying == 0)
    }

    // petricor lives in Lenguaje and is in Palabras too.
    @Test("deleting a card in two decks removes it from both", .bug(id: 622))
    func deletingACardInTwoDecks() throws {
        let petricor = try newCardInDeck("petricor", deck: "Lenguaje", in: engine)
        try engine.addToDeck([petricor.id], deck: "Palabras")
        let listed = try engine.cardRows(in: .deck("Palabras"), with: scheduler).map(\.id)

        try engine.delete([petricor.id])

        #expect(listed == [petricor.id])
        #expect(try engine.cards().isEmpty)
        #expect(try engine.cardRows(in: .deck("Lenguaje"), with: scheduler).isEmpty)
        #expect(try engine.cardRows(in: .deck("Palabras"), with: scheduler).isEmpty)
    }

    @Test("deleting is refused for Default and for a deck that isn't there, deleting nothing")
    func deletingRefuses() throws {
        try newCardInDeck("petricor", in: engine)

        #expect(throws: EngineError.defaultDeckStays) { try engine.deletion(ofDeck: Deck.defaultName) }
        #expect(throws: EngineError.defaultDeckStays) { try engine.deleteDeck(Deck.defaultName) }
        #expect(throws: EngineError.deckNotFound("Música")) { try engine.deleteDeck("Música") }
        #expect(try engine.cards().map(\.front) == ["petricor"])
    }
}
