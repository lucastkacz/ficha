import FichaCore
import FichaData
import Foundation
import Testing
import ZIPFoundation

/// Tests on a deck's file, a `.ficha` (ADR 0044, #554): a zip that holds the
/// deck's cards, their pictures, and `deck.json`, with the deck's emoji and
/// description, but never the user's progress, which the engine writes from
/// a deck, reads back, and brings in as Add Deck… brings in one of Ficha's
/// decks. They start at 9 in the morning in Buenos Aires, with engines in
/// memory, and files in a folder of the test's own.
final class DeckFileTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    /// A folder of the test's own, for the files it writes and reads.
    let folder = URL.temporaryDirectory.appending(
        path: "DeckFileTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
    )

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    // The user's Pinturas has an emoji, a description, a painting by its
    // picture alone, one that goes both ways and one with its source, and
    // they met the first; Palabras has no emoji, description or picture; and
    // Historia is in neither file. Another Ficha, with no cards, reads both
    // files back.
    @Test(
        "a deck written as a .ficha, a zip whose deck.json holds its emoji and description, with pictures or none, reads back in another Ficha with the same cards, pictures, emoji and description, and none of its progress",
        .bug(id: 554))
    func aDeckReadsBackAsItWasWritten() async throws {
        let description = "Pinturas argentinas del siglo XIX, que están en museos de Buenos Aires."
        let siesta = try engine.addImage(picture(width: 800, height: 600, red: 0.8))
        let met = try engine.create(
            card(nil, front: "", back: "La siesta, de Pueyrredón, 1865.", frontImage: siesta), deck: "Pinturas")
        try engine.create(
            card(nil, front: "Sin pan y sin trabajo", back: "Ernesto de la Cárcova, 1894."), deck: "Pinturas",
            bothWays: true)
        try engine.create(
            card(nil, front: "La vuelta del malón", back: "Ángel Della Valle, 1892.", source: "bellasartes.gob.ar"),
            deck: "Pinturas")
        try engine.create(card(nil, front: "cachivache", back: "Una cosa vieja que sirve de poco."), deck: "Palabras")
        try engine.create(card(nil, front: "Revolución de Mayo", back: "1810."), deck: "Historia")
        try engine.setEmoji(Emoji("🎨"), ofDeck: "Pinturas")
        try engine.setDescription(description, ofDeck: "Pinturas")
        try engine.meet(met)
        let written = try engine.cards().filter { $0.deck != "Historia" }
        let pinturas = folder.appending(path: "Pinturas.ficha")
        let palabras = folder.appending(path: "Palabras.ficha")

        try engine.export(.deck("Pinturas"), to: pinturas)
        try engine.export(.deck("Palabras"), to: palabras)
        let other = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        for file in [pinturas, palabras] {
            try other.addDeck(try await other.readDeckFile(at: file))
        }
        let read = try other.cards()
        let decks = try other.decks()

        #expect(deckJSON(inZip: pinturas) == DeckJSON(emoji: "🎨", description: description, deck: "Pinturas"))
        #expect(deckJSON(inZip: palabras) == DeckJSON(emoji: nil, description: nil, deck: "Palabras"))
        #expect(read.map(content(of:)) == written.map(content(of:)))
        #expect(read.map(\.deck) == written.map(\.deck))
        #expect(read.map(\.bothWays) == written.map(\.bothWays))
        #expect(try other.image(siesta) == engine.image(siesta))
        #expect(decks.map(\.name) == ["Palabras", "Pinturas"])
        #expect(decks.map(\.emoji) == [nil, "🎨"])
        #expect(decks.map(\.description) == [nil, description])
        #expect(try other.reviewLog() == [])
    }

    // The user has Pinturas, with an emoji, a description or none, and two
    // paintings, and met the first. A friend's Pinturas, written by another
    // Ficha, has an emoji and a description of its own, the same two
    // paintings, the first with a longer back, and one more.
    @Test(
        "a .ficha of a deck the user has adds only the cards it lacks, without a tag, and leaves the cards it repeats, their progress, and the deck's emoji and description, or its lack of one, as they were",
        .bug(id: 554), arguments: ["Las que vi en el museo.", nil])
    func aDeckTheUserHasTakesOnlyTheCardsItLacks(description: String?) async throws {
        let siesta = try engine.create(
            card(nil, front: "La siesta", back: "Prilidiano Pueyrredón, 1865."), deck: "Pinturas")
        try engine.create(
            card(nil, front: "Sin pan y sin trabajo", back: "Ernesto de la Cárcova, 1894."), deck: "Pinturas")
        try engine.setEmoji(Emoji("🎨"), ofDeck: "Pinturas")
        try engine.setDescription(description, ofDeck: "Pinturas")
        try engine.meet(siesta)
        let cardsBefore = try engine.cards()
        let logBefore = try engine.reviewLog()
        let friend = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try friend.create(
            card(nil, front: "La siesta", back: "Prilidiano Pueyrredón, 1865. Museo Nacional de Bellas Artes."),
            deck: "Pinturas")
        try friend.create(
            card(nil, front: "Sin pan y sin trabajo", back: "Ernesto de la Cárcova, 1894."), deck: "Pinturas")
        try friend.create(card(nil, front: "La vuelta del malón", back: "Ángel Della Valle, 1892."), deck: "Pinturas")
        try friend.setEmoji(Emoji("🌄"), ofDeck: "Pinturas")
        try friend.setDescription("Pinturas argentinas del siglo XIX.", ofDeck: "Pinturas")
        let file = folder.appending(path: "Pinturas.ficha")
        try friend.export(.deck("Pinturas"), to: file)

        let added = try engine.addDeck(try await engine.readDeckFile(at: file))
        let cards = try engine.cards()
        let pinturas = try engine.decks().first { $0.name == "Pinturas" }

        #expect(added.added == 1)
        #expect(Array(cards.prefix(2)) == cardsBefore)
        #expect(cards.dropFirst(2).map(\.front) == ["La vuelta del malón"])
        #expect(cards.dropFirst(2).map(\.deck) == ["Pinturas"])
        #expect(cards.dropFirst(2).map(\.tags) == [[]])
        #expect(try engine.reviewLog() == logBefore)
        #expect(pinturas?.emoji == "🎨")
        #expect(pinturas?.description == description)
    }

    // The user has "Hola mundo" with no formatting. A friend's Saludos.ficha
    // gives its first card's front as HTML alone, its Front column blank:
    // the front's text is the HTML's, which repeats the user's card.
    @Test(
        "a .ficha's card whose front comes as HTML repeats the user's card with the same plain text, and is skipped",
        .bug(id: 619))
    func aFormattedFrontRepeatsAPlainOne() async throws {
        let hola = try engine.create(card(nil, front: "Hola mundo", back: "Un saludo."))
        let file = folder.appending(path: "Saludos.ficha")
        try writeDeckFile(
            at: file,
            text: """
                #separator:tab
                #html:false
                #columns:Front\tBack\tFront HTML
                \tUn saludo con formato.\t<b>Hola</b> <i>mundo</i>
                chau\tUna despedida.\t

                """)

        let outcome = try await engine.addDeck(at: file)

        #expect(outcome.added == 1)
        #expect(outcome.skipped == 1)
        #expect(try engine.cards().map(\.front) == [hola.front, "chau"])
        #expect(try engine.cards().first == hola)
    }

    // A file that says its fields hold HTML reads its Front and Back as
    // plain text from HTML, but a side's HTML column is HTML whatever the
    // header says, and keeps its formatting.
    @Test(
        "a .ficha that says its fields hold HTML keeps each side's formatting from its Front HTML and Back HTML columns",
        .bug(id: 619))
    func aFileWithHTMLFieldsKeepsTheHTMLColumns() async throws {
        let file = folder.appending(path: "Saludos.ficha")
        try writeDeckFile(
            at: file,
            text: """
                #separator:tab
                #html:true
                #columns:Front\tBack\tFront HTML\tBack HTML
                Hola mundo\tUn saludo.\t<b>Hola</b> mundo\t
                chau\tUna despedida.\t\t<i>Una despedida.</i>

                """)

        try await engine.addDeck(at: file)

        let cards = try engine.cards()
        #expect(cards.map(\.front) == ["Hola mundo", "chau"])
        #expect(cards.map(\.frontHTML) == ["<b>Hola</b> mundo", nil])
        #expect(cards.map(\.back) == ["Un saludo.", "Una despedida."])
        #expect(cards.map(\.backHTML) == [nil, "<i>Una despedida.</i>"])
    }

    // A .ficha from before formatting, or Anki's text file with HTML, has no
    // HTML columns: its sides come in as plain text, with no formatting, as
    // before #619.
    @Test(
        "a .ficha without HTML columns comes in as before, its HTML read as text when it says it holds HTML and kept as typed when it doesn't, with no formatting",
        .bug(id: 619), arguments: [false, true])
    func aFileWithoutHTMLColumnsComesInAsBefore(isHTML: Bool) async throws {
        let file = folder.appending(path: "Saludos.ficha")
        try writeDeckFile(
            at: file,
            text: """
                #separator:tab
                #html:\(isHTML)
                #columns:Front\tBack
                <b>Hola</b>\tUn saludo.

                """)

        try await engine.addDeck(at: file)

        let added = try #require(try engine.cards().only)
        #expect(added.front == (isHTML ? "Hola" : "<b>Hola</b>"))
        #expect(added.frontHTML == nil)
        #expect(added.backHTML == nil)
    }

    // A friend's Capitales.ficha names Capitales in its deck.json, but one of
    // its two cards is in Ríos, outside it.
    @Test(
        "a .ficha whose deck.json names a deck some of its cards sit outside is refused as a damaged deck's file, and brings nothing in",
        .bug(id: 557))
    func aFileWithCardsOutsideItsDeckIsRefused() async throws {
        let file = folder.appending(path: "Capitales.ficha")
        let columns = "#separator:tab\n#html:false\n#columns:Front\tBack\tDeck\n"
        let text = Data((columns + "Perú\tLima\tCapitales\nEl Paraná\tUn río.\tRíos\n").utf8)
        let held = Data(#"{"deck": "Capitales", "description": null, "emoji": "🌎"}"#.utf8)
        try makeZip(at: file, holding: [("Capitales.txt", text), ("deck.json", held)])

        await #expect(throws: EngineError.unreadableFile(file.lastPathComponent, .damagedDeckFile)) {
            try await self.engine.readDeckFile(at: file)
        }
        #expect(try engine.cards() == [])
    }

    // Pintura.ficha's deck.json names no deck, as the first edition of
    // Ficha's own decks' files, and both its cards are in Arte::Pintura. An
    // older Ficha, whose decks sat inside decks, shared Arte with
    // Arte::Pintura's cards: one file names Arte, the other none, and each
    // holds a card in Arte and one in Arte::Pintura, two decks since folders
    // (ADR 0052).
    @Test(
        "a .ficha holds the one deck every card of it is in, named in its deck.json or not, and one whose cards are in several decks, such as a deck and a deck of the folder named as it, is refused as a damaged deck's file",
        .bug(id: 620))
    func aFileHoldsTheOneDeckItsCardsAreIn() async throws {
        let columns = "#separator:tab\n#html:false\n#columns:Front\tBack\tDeck\n"
        let unnamed = Data(#"{"description": null, "emoji": null}"#.utf8)
        let namingArte = Data(#"{"deck": "Arte", "description": null, "emoji": null}"#.utf8)
        let pintura = folder.appending(path: "Pintura.ficha")
        try makeZip(
            at: pintura,
            holding: [
                ("Pintura.txt", Data((columns + "La Gioconda\tDe Leonardo.\tArte::Pintura\n").utf8)),
                ("deck.json", unnamed),
            ])
        let twoDecks = Data(
            (columns + "Las Meninas\tDe Velázquez.\tArte\nGuernica\tDe Picasso.\tArte::Pintura\n").utf8)
        let named = folder.appending(path: "Arte.ficha")
        try makeZip(at: named, holding: [("Arte.txt", twoDecks), ("deck.json", namingArte)])
        let unnamedTwoDecks = folder.appending(path: "Arte sin nombre.ficha")
        try makeZip(at: unnamedTwoDecks, holding: [("Arte.txt", twoDecks), ("deck.json", unnamed)])

        let read = try await engine.readDeckFile(at: pintura)

        #expect(read.deck == "Arte::Pintura")
        for file in [named, unnamedTwoDecks] {
            await #expect(throws: EngineError.unreadableFile(file.lastPathComponent, .damagedDeckFile)) {
                try await self.engine.readDeckFile(at: file)
            }
        }
        #expect(try engine.cards() == [])
    }
}

/// What a deck's file's `deck.json` holds, as the tests read it: the deck's
/// emoji and description, each nil when the deck has none, and its whole
/// name, nil when the file names none, as the first edition of Ficha's own
/// decks' files.
struct DeckJSON: Decodable, Equatable {
    let emoji: String?
    let description: String?
    var deck: String? = nil
}

/// What the `deck.json` at the top of the zip `file` holds, or nil when
/// `file` isn't a zip, holds no `deck.json`, or holds one that isn't JSON
/// with an emoji, a description and maybe a deck's name, each a text or
/// nothing.
func deckJSON(inZip file: URL) -> DeckJSON? {
    guard let archive = try? Archive(url: file, accessMode: .read, pathEncoding: nil),
        let entry = archive["deck.json"]
    else {
        return nil
    }
    var data = Data()
    guard (try? archive.extract(entry) { chunk in data.append(chunk) }) != nil else {
        return nil
    }
    return try? JSONDecoder().decode(DeckJSON.self, from: data)
}
