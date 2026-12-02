import ArgumentParser
import FichaCore
import FichaData
import Foundation
import Testing

// For the commands, which the CLI parses from its arguments and runs on the
// engine, and the JSON it prints their results as.
@testable import FichaCLI

/// Tests on the `ficha` CLI's control of decks (ADR 0024), and on its
/// conversion of tags into decks: each command parsed from its arguments, as
/// an agent types them, run on an engine in memory, and the JSON it
/// prints.
struct DeckCommandsTests {
    let engine: Engine

    init() throws {
        engine = try Engine(location: .inMemory, time: ManualTimeSource(now: Date(timeIntervalSince1970: 0)))
    }

    // Libros is purple and chosen to sync, Libros::Argentina has an emoji,
    // and Historia is set aside with no card. Default holds Rosas.
    @Test(
        "`ficha decks` prints every deck in the order of their whole names, Default first by its empty name, each with its own counts and what it has of its own",
        .bug(id: 620)
    )
    func decksPrintsEveryDeck() async throws {
        try addCard("Martín Fierro", deck: "Libros::Argentina")
        try addCard("Facundo", deck: "Libros")
        try addCard("Rosas", deck: Deck.defaultName)
        try engine.setColor(.purple, ofDeck: "Libros")
        try engine.setEmoji(Emoji("📚"), ofDeck: "Libros::Argentina")
        try engine.setAside(deck: "Historia")
        try engine.setChosenToSync(true, ofDeck: "Libros")

        let printed = try await ficha("decks")

        #expect(
            printed == """
                [
                  {
                    "cards" : 1,
                    "chosenToSync" : false,
                    "due" : 0,
                    "name" : "",
                    "setAside" : false
                  },
                  {
                    "cards" : 0,
                    "chosenToSync" : false,
                    "due" : 0,
                    "name" : "Historia",
                    "setAside" : true
                  },
                  {
                    "cards" : 1,
                    "chosenToSync" : true,
                    "color" : "purple",
                    "due" : 0,
                    "name" : "Libros",
                    "setAside" : false
                  },
                  {
                    "cards" : 1,
                    "chosenToSync" : false,
                    "due" : 0,
                    "emoji" : "📚",
                    "name" : "Libros::Argentina",
                    "setAside" : false
                  }
                ]
                """)
    }

    @Test("`ficha decks` lists Default while it holds no card, so that it can be chosen to sync")
    func decksListsAnEmptyDefault() async throws {
        try engine.makeDeck(named: "Arte")

        #expect(try await decks(from: ficha("decks")).map(\.name) == [Deck.defaultName, "Arte"])
    }

    // Arte::Pintura holds La Gioconda, and Arte, a deck of its own beside the
    // folder Arte, is blue with no card; Historia exists with no card.
    @Test(
        "`ficha deck make`, `rename` and `delete` make a deck, rename it alone, and delete it with its cards, printing each",
        .bug(id: 620)
    )
    func makingRenamingAndDeletingADeck() async throws {
        let made = try await deck(from: ficha("deck", "make", " Historia "))
        try addCard("La Gioconda", deck: "Arte::Pintura")
        try engine.setColor(.blue, ofDeck: "Arte")

        let renamed = try await deck(from: ficha("deck", "rename", "Arte::Pintura", "Historia::Pintura"))
        let deleted = try await ficha("deck", "delete", "Historia::Pintura")

        #expect(made == DeckAsPrinted(name: "Historia"))
        #expect(renamed.name == "Historia::Pintura")
        #expect(renamed.cards == 1)
        #expect(
            deleted == """
                {
                  "cards" : 1,
                  "deck" : "Historia::Pintura",
                  "staying" : 0
                }
                """)
        #expect(try engine.cards().isEmpty)
        #expect(try await decks(from: ficha("decks")).map(\.name) == [Deck.defaultName, "Arte", "Historia"])
    }

    @Test(
        "`ficha deck set-aside`, `color`, `emoji` and `choose-to-sync` change a deck's own, Default's too, take it away with --off or none, and print it"
    )
    func changingWhatADeckHasOfItsOwn() async throws {
        try addCard("Martín Fierro", deck: "Libros")

        let setAside = try await deck(from: ficha("deck", "set-aside", "Libros"))
        let notSetAside = try await deck(from: ficha("deck", "set-aside", "Libros", "--off"))
        let colored = try await deck(from: ficha("deck", "color", "Libros", "green"))
        let withEmoji = try await deck(from: ficha("deck", "emoji", "Libros", "📚"))
        let chosen = try await deck(from: ficha("deck", "choose-to-sync", "Libros"))
        let defaultChosen = try await deck(from: ficha("deck", "choose-to-sync", ""))
        let none = [
            try await deck(from: ficha("deck", "color", "Libros", "none")),
            try await deck(from: ficha("deck", "emoji", "Libros", "none")),
            try await deck(from: ficha("deck", "choose-to-sync", "Libros", "--off")),
        ]

        #expect(setAside.setAside)
        #expect(!notSetAside.setAside)
        #expect(colored.color == "green")
        #expect(withEmoji.emoji == "📚")
        #expect(chosen.chosenToSync)
        #expect(defaultChosen == DeckAsPrinted(name: Deck.defaultName, chosenToSync: true))
        #expect(none.last == DeckAsPrinted(name: "Libros", cards: 1))
        #expect(none.map(\.color) == [nil, nil, nil])
    }

    @Test(
        "a deck command refuses what the app refuses: a blank name, Default's name, Default renamed or deleted, and a deck that isn't there; and `ficha deck prioritize` is gone, as priority decks are",
        .bug(id: 541)
    )
    func aDeckCommandRefuses() async throws {
        try addCard("La Gioconda", deck: "Arte::Pintura")
        try engine.setAside(deck: "Arte")

        await #expect(throws: EngineError.blankDeckName) { try await ficha("deck", "make", " :: ") }
        await #expect(throws: EngineError.defaultDeckName("Default")) { try await ficha("deck", "make", "Default") }
        await #expect(throws: EngineError.defaultDeckStays) { try await ficha("deck", "rename", "", "Arte") }
        await #expect(throws: EngineError.defaultDeckStays) { try await ficha("deck", "delete", "") }
        await #expect(throws: UnknownDeckError.self) { try await ficha("deck", "color", "Música", "red") }
        #expect(throws: (any Error).self) { try FichaCommand.parseAsRoot(["deck", "color", "Arte", "pink"]) }
        #expect(throws: (any Error).self) { try FichaCommand.parseAsRoot(["deck", "prioritize", "Arte"]) }
        #expect(try await decks(from: ficha("decks")).map(\.name) == [Deck.defaultName, "Arte", "Arte::Pintura"])
        #expect(try engine.cards().map(\.deck) == ["Arte::Pintura"])
    }

    @Test("`ficha change-deck` moves cards to a deck, made if it isn't there, or to Default, and prints them")
    func changingCardsDeck() async throws {
        let fierro = try addCard("Martín Fierro", deck: Deck.defaultName)
        let facundo = try addCard("Facundo", deck: "Libros")

        let moved = try await cards(
            from: ficha("change-deck", "\(fierro.id)", "\(facundo.id)", "--to", "Libros::Argentina"))
        let back = try await cards(from: ficha("change-deck", "\(facundo.id)", "--to", ""))

        #expect(moved.map(\.deck) == ["Libros::Argentina", "Libros::Argentina"])
        #expect(back.map(\.deck) == [Deck.defaultName])
        await #expect(throws: EngineError.cardNotFound(99)) { try await ficha("change-deck", "99", "--to", "Libros") }
    }

    // Martín Fierro lives in Libros.
    @Test(
        "`ficha add-to-deck` puts cards in a deck too, made if it isn't there, and `ficha remove-from-deck` takes them out of one, each printing them, and refuses a card's last deck",
        .bug(id: 622))
    func addingCardsToADeckAndTakingThemOut() async throws {
        let fierro = try addCard("Martín Fierro", deck: "Libros")

        let added = try await cards(from: ficha("add-to-deck", "\(fierro.id)", "--to", "Libros::Argentina"))
        let decksAfterAdding = try engine.decks().map(\.name)
        let removed = try await cards(from: ficha("remove-from-deck", "\(fierro.id)", "--from", "Libros"))

        #expect(added.map(\.deck) == ["Libros"])
        #expect(added.map { $0.alsoIn ?? [] } == [["Libros::Argentina"]])
        #expect(decksAfterAdding == ["Libros", "Libros::Argentina"])
        #expect(removed.map(\.deck) == ["Libros::Argentina"])
        #expect(removed.map { $0.alsoIn ?? [] } == [[]])
        await #expect(throws: EngineError.cardInOneDeck(fierro.id, deck: "Libros::Argentina")) {
            try await ficha("remove-from-deck", "\(fierro.id)", "--from", "Libros::Argentina")
        }
        #expect(try engine.cards().map(\.decks) == [["Libros::Argentina"]])
    }

    // Martín Fierro carries two tags of the list; Rosas carries historia
    // alone. A deck historia is there already, chosen to sync.
    @Test(
        "`ficha tag convert-to-decks --preview` prints what turning tags into decks would do, changing nothing, and without it the tags become decks"
    )
    func convertingTagsToDecks() async throws {
        let fierro = try addCard("Martín Fierro", deck: Deck.defaultName, tags: ["literatura::poesía", "historia"])
        try addCard("Rosas", deck: Deck.defaultName, tags: ["historia"])
        try engine.setChosenToSync(true, ofDeck: "historia")

        let preview = try await ficha("tag", "convert-to-decks", "literatura", "historia", "--preview")
        let decksBefore = try engine.decks()
        let converted = try await ficha("tag", "convert-to-decks", "literatura", "historia")

        #expect(
            preview == """
                {
                  "cardsWithTwoTags" : [
                    {
                      "deck" : "literatura::poesía",
                      "front" : "Martín Fierro",
                      "id" : \(fierro.id),
                      "tags" : [
                        "literatura::poesía",
                        "historia"
                      ]
                    }
                  ],
                  "decks" : [
                    {
                      "cards" : 1,
                      "chosenToSync" : true,
                      "name" : "historia"
                    },
                    {
                      "cards" : 0,
                      "chosenToSync" : false,
                      "name" : "literatura"
                    },
                    {
                      "cards" : 1,
                      "chosenToSync" : false,
                      "name" : "literatura::poesía"
                    }
                  ]
                }
                """)
        #expect(decksBefore.map(\.name) == [Deck.defaultName, "historia"])
        #expect(converted == preview)
        #expect(try engine.cards().map(\.deck) == ["literatura::poesía", "historia"])
        #expect(try engine.cards().map(\.tags) == [["historia"], []])
        await #expect(throws: UnknownTagError.self) { try await ficha("tag", "convert-to-decks", "economía") }
    }

    @Test(
        "`ficha deck description` gives a deck a description, Default too, takes it away with none, refuses one over 160 characters, and `ficha decks` lists it",
        .bug(id: 558)
    )
    func givingADeckADescription() async throws {
        try addCard("La Gioconda", deck: "Arte")

        let described = try await deck(from: ficha("deck", "description", "Arte", "50 pinturas argentinas"))
        await #expect(throws: EngineError.descriptionTooLong) {
            try await ficha("deck", "description", "Arte", String(repeating: "a", count: Deck.longestDescription + 1))
        }
        let listed = try await decks(from: ficha("decks"))
        let defaultDescribed = try await deck(from: ficha("deck", "description", "", "Lo que no tiene mazo"))
        let none = try await deck(from: ficha("deck", "description", "Arte", "none"))

        #expect(described.description == "50 pinturas argentinas")
        #expect(listed.map(\.description) == [nil, "50 pinturas argentinas"])
        #expect(defaultDescribed.description == "Lo que no tiene mazo")
        #expect(none == DeckAsPrinted(name: "Arte", cards: 1))
        await #expect(throws: UnknownDeckError.self) { try await ficha("deck", "description", "Música", "Tangos") }
        #expect(try await decks(from: ficha("decks")).map(\.name) == [Deck.defaultName, "Arte"])
    }

    // Arte holds a card, and Arte::Pintura, a deck in the folder Arte,
    // another; Arte has an emoji and a description of its own.
    @Test(
        "`ficha deck export` writes a deck's .ficha, which reads back as that deck with its own cards alone, emoji and description",
        .bug(id: 558), .bug(id: 620)
    )
    func exportingADeck() async throws {
        try addCard("La Gioconda", deck: "Arte")
        try addCard("Las meninas", deck: "Arte::Pintura")
        try addCard("Martín Fierro", deck: "Libros")
        try engine.setEmoji(Emoji("🎨"), ofDeck: "Arte")
        try engine.setDescription("50 pinturas argentinas", ofDeck: "Arte")
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "Arte.\(DeckFile.fileExtension)")

        try await fichaFile(["deck", "export", "Arte"]).write(to: file)
        let readBack = try await engine.readDeckFile(at: file)

        #expect(readBack.deck == "Arte")
        #expect(readBack.emoji == "🎨")
        #expect(readBack.description == "50 pinturas argentinas")
        #expect(readBack.cardCount == 1)
    }

    @Test(
        "`ficha deck export` refuses a deck that isn't there, naming it, a deck with no card, and a terminal with no redirect, showing the redirect",
        .bug(id: 558)
    )
    func exportingADeckRefuses() async throws {
        try addCard("La Gioconda", deck: "Arte")
        try engine.makeDeck(named: "Historia")

        let unknown = await #expect(throws: UnknownDeckError.self) {
            try await fichaFile(["deck", "export", "Música"])
        }
        let empty = await #expect(throws: EmptyDeckError.self) {
            try await fichaFile(["deck", "export", "Historia"])
        }
        let terminal = await #expect(throws: TerminalOutputError.self) {
            try await fichaFile(["deck", "export", "Arte"], toATerminal: true)
        }

        #expect(unknown?.errorDescription?.contains("“Música”") == true)
        #expect(empty?.errorDescription?.contains("“Historia”") == true)
        #expect(terminal?.errorDescription?.contains("ficha deck export Arte > Arte.ficha") == true)
    }

    /// Runs `ficha` with `arguments` on the engine, as the CLI parses and
    /// runs them, and returns the JSON it prints.
    @discardableResult
    private func ficha(_ arguments: String...) async throws -> String {
        let command = try FichaCommand.parseAsRoot(arguments)
        let engineCommand = try #require(command as? any EngineCommand)
        return try json(await engineCommand.run(on: engine))
    }

    /// Runs `ficha` with `arguments` on the engine, as the CLI parses and
    /// runs a command that writes a file, with its standard output on a
    /// terminal when `toATerminal` says so, and returns the file it writes.
    private func fichaFile(_ arguments: [String], toATerminal: Bool = false) async throws -> Data {
        let command = try FichaCommand.parseAsRoot(arguments)
        let fileCommand = try #require(command as? any FileCommand)
        return try await fileCommand.file(on: engine, toATerminal: toATerminal)
    }

    /// The decks `printed` lists, as a command prints them.
    private func decks(from printed: String) throws -> [DeckAsPrinted] {
        try JSONDecoder().decode([DeckAsPrinted].self, from: Data(printed.utf8))
    }

    /// The deck `printed` holds, as a command prints it.
    private func deck(from printed: String) throws -> DeckAsPrinted {
        try JSONDecoder().decode(DeckAsPrinted.self, from: Data(printed.utf8))
    }

    /// The cards `printed` lists, by their decks, as `ficha cards` prints
    /// them.
    private func cards(from printed: String) throws -> [CardAsPrinted] {
        try JSONDecoder().decode([CardAsPrinted].self, from: Data(printed.utf8))
    }

    /// Makes a word card with `front` and `tags` in `deck`, and returns it.
    @discardableResult
    private func addCard(_ front: String, deck: String, tags: [String] = []) throws -> Card {
        let content = try #require(
            CardContent(type: .word, front: front, back: "Lo que quiere decir «\(front)».", tags: tags, source: nil))
        return try engine.create(content, deck: deck)
    }
}

/// A deck as the CLI prints it, read back by the keys `ficha decks`' help
/// names: one missing, or of another kind, fails the test.
private struct DeckAsPrinted: Decodable, Equatable {
    var name: String
    var cards = 0
    var due = 0
    var setAside = false
    var color: String?
    var emoji: String?
    var description: String?
    var chosenToSync = false
}

/// A card as `ficha cards` prints it, by its home and its other decks alone.
private struct CardAsPrinted: Decodable {
    let deck: String
    /// Its other decks, or nil when the JSON holds none.
    let alsoIn: [String]?
}
