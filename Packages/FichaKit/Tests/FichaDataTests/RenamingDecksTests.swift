import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on renaming decks (ADR 0024), which moves them too, as a deck's
/// whole name carries the folder it's in (ADR 0052): a deck renamed takes its
/// own cards along, and no other deck's, each card keeping its progress, its
/// review log and its tags, and a deck renamed onto one that exists joins it;
/// and on moving a deck to a folder, renaming a folder and deleting one. On
/// the default scheduler; they start at 9 in the morning in Buenos Aires,
/// when active hours start.
struct RenamingDecksTests {
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        let calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Arte is a deck of its own beside the folder Arte, whose decks
    // Arte::Pintura and Arte::Escultura, with no card, stay where they are,
    // as Historia does.
    @Test(
        "renaming a deck moves it alone with its cards, never a deck whose name starts with its own, each card keeping its progress, its review log and its tags",
        .bug(id: 620))
    func renamingADeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", tags: ["italia"], in: engine)
        try newCardInDeck("La Piedad", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.makeDeck(named: "Arte::Escultura")
        try engine.climb(gioconda, goods: 2, movingForward: time)
        let log = try engine.reviewLog()
        let standing = try engine.standing(of: gioconda.id, with: scheduler)

        #expect(try engine.renameDeck("Arte", to: " Cultura :: Artes ") == "Cultura::Artes")

        #expect(
            try engine.decks().map(\.name) == ["Arte::Escultura", "Arte::Pintura", "Cultura::Artes", "Historia"])
        #expect(
            try engine.cards().map { "\($0.front) \($0.deck)" } == [
                "La Gioconda Cultura::Artes", "La Piedad Arte::Pintura", "Coliseo Historia",
            ])
        #expect(try engine.cards().map(\.tags) == [["italia"], [], []])
        #expect(try engine.reviewLog() == log)
        #expect(try engine.standing(of: gioconda.id, with: scheduler) == standing)
    }

    // Arte::Pintura is purple, set aside and chosen to sync; Pinturas is
    // orange, not set aside and not chosen. Pinturas::Óleo, a deck of the
    // folder Pinturas, stays where it is.
    @Test(
        "renaming a deck onto one that exists joins them, the deck there keeping what it has of its own, its switch and its choice to sync too",
        .bug(id: 620))
    func renamingADeckOntoOneThatExists() throws {
        try newCardInDeck("La Gioconda", deck: "Pinturas::Óleo", in: engine)
        try newCardInDeck("Guernica", deck: "Pinturas", in: engine)
        try newCardInDeck("La Piedad", deck: "Arte::Escultura", in: engine)
        try engine.makeDeck(named: "Arte::Pintura")
        try engine.setColor(.purple, ofDeck: "Arte::Pintura")
        try engine.setAside(deck: "Arte::Pintura")
        try engine.setChosenToSync(true, ofDeck: "Arte::Pintura")
        try engine.setColor(.orange, ofDeck: "Pinturas")
        try engine.setEmoji(Emoji("🖌️"), ofDeck: "Pinturas::Óleo")

        try engine.renameDeck("Pinturas", to: "Arte::Pintura")

        #expect(
            try engine.decks() == [
                Deck(name: "Arte::Escultura"),
                Deck(name: "Arte::Pintura", switchedOn: .setAside, color: .purple, chosenToSync: true),
                Deck(name: "Pinturas::Óleo", emoji: "🖌️"),
            ])
        #expect(
            try engine.cards().map { "\($0.front) \($0.deck)" } == [
                "La Gioconda Pinturas::Óleo", "Guernica Arte::Pintura", "La Piedad Arte::Escultura",
            ])
    }

    // Pintura::Óleo is a deck of the folder Pintura, which a deck Pintura
    // never takes along.
    @Test(
        "a deck moves into a folder, the folder of the deck it's dropped on, and out of any, and one already there stays as it is",
        .bug(id: 620))
    func movingADeck() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("El Greco", deck: "Arte::Pintura::Óleo", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)

        #expect(try engine.moveDeck("Arte::Pintura", toFolder: " Historia ") == "Historia::Pintura")
        #expect(try engine.moveDeck("Historia::Pintura", toFolder: nil) == "Pintura")
        #expect(try engine.moveDeck("Pintura", toFolder: nil) == "Pintura")
        #expect(try engine.moveDeck("Arte::Pintura::Óleo", toFolder: "Pintura") == "Pintura::Pintura::Óleo")

        #expect(try engine.decks().map(\.name) == ["Historia", "Pintura", "Pintura::Pintura::Óleo"])
        #expect(try engine.cards().map(\.deck) == ["Pintura", "Pintura::Pintura::Óleo", "Historia"])
    }

    // Arte::Pintura is purple; Arte, a deck beside the folder, stays.
    // Cultura::Escultura::Mármol, the deck "Escultura › Mármol", would make
    // a folder of Escultura out of Cultura, so Delete Folder… refuses until
    // it's renamed, changing no deck meanwhile.
    @Test(
        "renaming a folder renames each of its decks' first level, keeping what each has of its own, and deleting one leaves its decks out of any folder, deleting no deck and no card, once none has more than one level past it",
        .bug(id: 620))
    func renamingAndDeletingAFolder() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("La Piedad", deck: "Arte::Escultura::Mármol", in: engine)
        try newCardInDeck("Guernica", deck: "Arte", in: engine)
        try engine.setColor(.purple, ofDeck: "Arte::Pintura")

        #expect(try engine.renameFolder("Arte", to: " Cultura ") == "Cultura")
        let renamed = try engine.decks()
        #expect(throws: EngineError.deckWithLevelsLeavingFolder("Cultura::Escultura::Mármol")) {
            try engine.deleteFolder("Cultura")
        }
        let refused = try engine.decks()
        try engine.renameDeck("Cultura::Escultura::Mármol", to: "Cultura::Mármol")
        try engine.deleteFolder("Cultura")

        #expect(
            renamed == [
                Deck(name: "Arte"), Deck(name: "Cultura::Escultura::Mármol"),
                Deck(name: "Cultura::Pintura", color: .purple),
            ])
        #expect(refused == renamed)
        #expect(
            try engine.decks() == [Deck(name: "Arte"), Deck(name: "Mármol"), Deck(name: "Pintura", color: .purple)])
        #expect(try engine.cards().map(\.deck) == ["Pintura", "Mármol", "Arte"])
    }

    // Música isn't there; Arte::Pintura is, and Historia::Pintura, so moving
    // Arte::Pintura to Historia, renaming Arte to Historia, or deleting
    // Historia while Pintura is there would join two decks. Out of Arte,
    // Arte::Default and Teatro::Default would take Default's name, and
    // Arte::Barroco::Italia would make a folder of Barroco.
    @Test(
        "a rename is refused for Default, a deck that isn't there, a blank name or Default's name; a move, a folder's rename and a folder's deletion are refused for a name another deck has, a folder's name with levels, a blank one or Default's, and out of a folder for a deck with more than one level past it or Default's name past it",
        .bug(id: 620))
    func renamingRefuses() throws {
        try newCardInDeck("petricor", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Las Meninas", deck: "Historia::Pintura", in: engine)
        try engine.makeDeck(named: "Pintura")
        try engine.makeDeck(named: "Arte::Default")
        try engine.makeDeck(named: "Arte::Barroco::Italia")
        try engine.makeDeck(named: "Teatro::Default")
        let decks = try engine.decks()

        #expect(throws: EngineError.defaultDeckStays) { try engine.renameDeck(Deck.defaultName, to: "Varios") }
        #expect(throws: EngineError.deckNotFound("Música")) { try engine.renameDeck("Música", to: "Sonidos") }
        #expect(throws: EngineError.deckNotFound("Arte")) { try engine.renameDeck("Arte", to: "Cultura") }
        #expect(throws: EngineError.blankDeckName) { try engine.renameDeck("Arte::Pintura", to: " :: ") }
        #expect(throws: EngineError.defaultDeckName("Default")) {
            try engine.renameDeck("Arte::Pintura", to: "Default::Pintura")
        }
        #expect(throws: EngineError.defaultDeckStays) { try engine.moveDeck(Deck.defaultName, toFolder: "Arte") }
        #expect(throws: EngineError.deckNameTaken("Historia::Pintura")) {
            try engine.moveDeck("Arte::Pintura", toFolder: "Historia")
        }
        #expect(throws: EngineError.blankFolderName) { try engine.moveDeck("Arte::Pintura", toFolder: " :: ") }
        #expect(throws: EngineError.folderNameWithLevels("Cultura::Arte")) {
            try engine.moveDeck("Arte::Pintura", toFolder: "Cultura :: Arte")
        }
        #expect(throws: EngineError.defaultDeckName("default")) { try engine.renameFolder("Arte", to: "default") }
        #expect(throws: EngineError.deckNameTaken("Historia::Pintura")) {
            try engine.renameFolder("Arte", to: "Historia")
        }
        #expect(throws: EngineError.deckNameTaken("Pintura")) { try engine.deleteFolder("Historia") }
        #expect(throws: EngineError.deckNamedAsDefaultLeavingFolder("Arte::Default")) {
            try engine.moveDeck("Arte::Default", toFolder: nil)
        }
        #expect(throws: EngineError.deckWithLevelsLeavingFolder("Arte::Barroco::Italia")) {
            try engine.moveDeck("Arte::Barroco::Italia", toFolder: nil)
        }
        #expect(throws: EngineError.deckWithLevelsLeavingFolder("Arte::Barroco::Italia")) {
            try engine.deleteFolder("Arte")
        }
        #expect(throws: EngineError.deckNamedAsDefaultLeavingFolder("Teatro::Default")) {
            try engine.deleteFolder("Teatro")
        }
        #expect(try engine.decks() == decks)
        #expect(try engine.cards().map(\.deck) == [Deck.defaultName, "Arte::Pintura", "Historia::Pintura"])
    }

    // La Gioconda lives in Arte and is in Viajes::Italia too.
    @Test(
        "renaming a deck, renaming its folder, moving it out of the folder and deleting a folder rename it among a card's other decks too, keeping its home",
        .bug(id: 622))
    func renamingADeckAmongACardsOtherDecks() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Viajes::Italia")

        try engine.renameDeck("Viajes::Italia", to: "Viajes::Roma")
        let renamed = try engine.cards().map(\.decks)
        try engine.renameFolder("Viajes", to: "Turismo")
        let folderRenamed = try engine.cards().map(\.decks)
        try engine.moveDeck("Turismo::Roma", toFolder: "Ciudades")
        let moved = try engine.cards().map(\.decks)
        try engine.deleteFolder("Ciudades")

        #expect(renamed == [["Arte", "Viajes::Roma"]])
        #expect(folderRenamed == [["Arte", "Turismo::Roma"]])
        #expect(moved == [["Arte", "Ciudades::Roma"]])
        #expect(try engine.cards().map(\.decks) == [["Arte", "Roma"]])
    }

    // La Gioconda lives in Arte and is in Historia and Museos too; Coliseo
    // lives in Historia and is in Arte too. Delete Folder… and Move to
    // Folder ▸ refuse a name another deck has, so only a rename joins two
    // decks.
    @Test(
        "renaming a deck onto another a card is in too joins them, the card in the deck once, as its home or another, with one row and its progress",
        .bug(id: 622))
    func renamingOntoAnotherOfACardsDecks() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.addToDeck([gioconda.id], deck: "Museos")
        try engine.addToDeck([coliseo.id], deck: "Arte")
        try engine.meet(gioconda)
        let standing = try engine.standing(of: gioconda.id, with: scheduler)

        try engine.renameDeck("Arte", to: "Historia")

        #expect(try engine.cards().map(\.decks) == [["Historia", "Museos"], ["Historia"]])
        #expect(try engine.cards().map(\.id) == [gioconda.id, coliseo.id])
        #expect(try engine.standing(of: gioconda.id, with: scheduler) == standing)
        #expect(try engine.reviewLog().map(\.cardID) == [gioconda.id])
        #expect(try engine.decks().map(\.name) == ["Historia", "Museos"])
    }
}
