import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on Share Deck…, among a deck's actions in the Cards window (ADR
/// 0044, #557): the window's state writes the deck's `.ficha`, named after
/// the deck, which the app hands to macOS's Share menu. They start at 9 in
/// the morning in Buenos Aires, with engines in memory.
struct ShareDeckTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // The user's Pinturas argentinas has an emoji, a description, a painting
    // by its picture alone and one that goes both ways; Historia stays out.
    // Another Ficha, with no cards, reads the file back.
    @Test(
        "Share Deck… hands the Share menu one .ficha named after the deck, which reads back in another Ficha as that deck, with its cards, pictures, emoji and description",
        .bug(id: 557))
    func shareDeckHandsOneFichaFile() async throws {
        let name = "Pinturas argentinas"
        let description = "Pinturas argentinas del siglo XIX, que están en museos de Buenos Aires."
        let siesta = try engine.addImage(picture(width: 800, height: 600, red: 0.8))
        try engine.create(
            card(nil, front: "", back: "La siesta, de Prilidiano Pueyrredón, 1865.", frontImage: siesta), deck: name)
        try engine.create(
            card(nil, front: "Sin pan y sin trabajo", back: "Ernesto de la Cárcova, 1894."), deck: name,
            bothWays: true)
        try engine.create(card(nil, front: "Revolución de Mayo", back: "1810."), deck: "Historia")
        try engine.setEmoji(Emoji("🎨"), ofDeck: name)
        try engine.setDescription(description, ofDeck: name)
        let shared = try engine.cards().filter { $0.deck == name }
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        let handed = window.shareDeck(name)

        let file = try #require(handed, "Share Deck… handed the Share menu no file.")
        defer { try? FileManager.default.removeItem(at: file) }
        let other = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try other.addDeck(try await other.readDeckFile(at: file))
        let read = try other.cards()
        let decks = try other.decks()
        #expect(file.lastPathComponent == "\(name).ficha")
        #expect(window.failure == nil)
        #expect(read.map(content(of:)) == shared.map(content(of:)))
        #expect(read.map(\.deck) == shared.map(\.deck))
        #expect(read.map(\.bothWays) == shared.map(\.bothWays))
        #expect(try other.image(siesta) == engine.image(siesta))
        #expect(decks.map(\.name) == [name])
        #expect(decks.map(\.emoji) == ["🎨"])
        #expect(decks.map(\.description) == [description])
    }

    // The user's Idiomas has an emoji, a description and a card of its own;
    // two more cards are in Inglés, in the folder Idiomas, which has neither.
    // Another Ficha, with no cards, reads the file back.
    @Test(
        "Share Deck… on a deck named as a folder holds its own cards alone, which read back as that deck, with its emoji and description",
        .bug(id: 557), .bug(id: 620))
    func aDeckNamedAsAFolderSharesItsOwnCardsAlone() async throws {
        let name = "Idiomas"
        let inside = "Idiomas::Inglés"
        let description = "Lo que aprendo de otros idiomas."
        try engine.create(card(nil, front: "idioma", back: "La lengua de un pueblo."), deck: name)
        try engine.create(card(nil, front: "serendipity", back: "Un hallazgo feliz, por azar."), deck: inside)
        try engine.create(card(nil, front: "wistful", back: "Con nostalgia."), deck: inside)
        try engine.setEmoji(Emoji("🌍"), ofDeck: name)
        try engine.setDescription(description, ofDeck: name)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        let handed = window.shareDeck(name)

        let file = try #require(handed, "Share Deck… handed the Share menu no file.")
        defer { try? FileManager.default.removeItem(at: file) }
        let other = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        let read = try await other.readDeckFile(at: file)
        try other.addDeck(read)
        let decks = try other.decks()
        let idiomas = decks.first { $0.name == name }
        let ingles = decks.first { $0.name == inside }
        #expect(read.deck == name)
        #expect(try other.cards().map(\.front) == ["idioma"])
        #expect(try other.cards().map(\.deck) == [name])
        #expect(idiomas?.emoji == "🌍")
        #expect(idiomas?.description == description)
        #expect(ingles == nil)
    }

    // petricor lives in Lenguaje and is in Palabras too; Coliseo, in
    // Historia, stays out. Another Ficha, with no cards, reads each file
    // back.
    @Test(
        "Share Deck… of either of a card's decks holds the card, which reads back in that deck alone",
        .bug(id: 622))
    func shareDeckOfEitherDeckHoldsTheCard() async throws {
        let petricor = try engine.create(
            card(.word, front: "petricor", back: "El olor de la lluvia."), deck: "Lenguaje")
        try engine.create(card(.concept, front: "Coliseo", back: "Un anfiteatro."), deck: "Historia")
        try engine.addToDeck([petricor.id], deck: "Palabras")
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        for name in ["Lenguaje", "Palabras"] {
            let handed = window.shareDeck(name)

            let file = try #require(handed, "Share Deck… of \(name) handed the Share menu no file.")
            defer { try? FileManager.default.removeItem(at: file) }
            let other = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
            try other.addDeck(try await other.readDeckFile(at: file))
            let read = try other.cards()
            #expect(window.failure == nil)
            #expect(read.map(\.front) == ["petricor"])
            #expect(read.map(\.decks) == [[name]])
        }
    }
}
