import FichaCore
import FichaData
import Foundation
import Testing

struct SampleCardsTests {
    let time = ManualTimeSource(now: Date(timeIntervalSince1970: 1_760_000_000))

    @Test("Ficha Dev's sample cards load as fifty new cards, none from a capture", .bug(id: 540))
    func sampleCardsLoadAsNewCards() throws {
        let engine = try Engine(location: .inMemory, time: time)

        try SampleCards.load(into: engine)

        let cards = try engine.cards()
        #expect(cards.count == 50)
        #expect(
            try cards.allSatisfy { try engine.standing(of: $0.id, with: ReviewSettings.defaults.scheduler) == .new })
        #expect(try engine.capturesCardsCameFrom() == Array(repeating: nil, count: 50))
    }

    // Chamuyo sits in Español › Rioplatense, in the folder Idiomas, and the
    // deck Sociedad holds cards of its own beside the folder Sociedad.
    @Test(
        "the sample cards sit in decks, most in folders, one in Default, each keeping its tags",
        .bug(id: 620))
    func sampleCardsSitInDecks() throws {
        let engine = try Engine(location: .inMemory, time: time)

        try SampleCards.load(into: engine)

        #expect(
            try engine.decks().map(\.name) == [
                Deck.defaultName, "Ciencias::Naturales", "Ciencias::Psicología", "Humanidades::Filosofía",
                "Humanidades::Historia", "Humanidades::Literatura", "Idiomas::Español",
                "Idiomas::Español::Rioplatense", "Idiomas::Palabras prestadas", "Sociedad", "Sociedad::Economía",
            ])
        let chamuyo = try #require(try engine.cards().first { $0.front == "chamuyo" })
        #expect(chamuyo.deck == "Idiomas::Español::Rioplatense")
        #expect(chamuyo.tags == ["lenguaje", "argentina"])
        #expect(try engine.cards().filter { $0.deck == Deck.defaultName }.map(\.front) == ["petricor"])
        #expect(try engine.cards().filter { $0.deck == "Sociedad" }.count == 2)
    }

    @Test("the sample cards load into a database with no cards, the first time the iPhone app opens, and never again")
    func sampleCardsLoadOnlyWithoutCards() throws {
        let engine = try Engine(location: .inMemory, time: time)

        try SampleCards.loadIfThereAreNoCards(into: engine)
        try SampleCards.loadIfThereAreNoCards(into: engine)

        #expect(try engine.cards().count == 50)
    }
}
