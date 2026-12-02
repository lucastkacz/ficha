import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the menu's deck line (#541): the deck in progress, the queue's
/// first deck with new cards left (ADR 0034), with its cards met of all its
/// cards, as the Cards window's row of that deck counts them (#491). They
/// start at 9 in the morning in Buenos Aires, when active hours start, on a
/// new install, at Steady, with an engine in memory.
struct DeckInProgressTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let activeHours = ReviewSettings.defaults.activeHours

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Arte's cards come in first, and a minute later Historia's, so the queue
    // is Arte and then Historia. Arte::Barroco's card, a deck of its own in
    // the folder Arte, counts for no Arte (ADR 0052).
    @Test(
        "the menu's deck line names the queue's first deck with new cards left, with its cards met of all its own cards, and follows the queue when another deck is put first",
        .bug(id: 541), .bug(id: 620))
    func theDeckLineNamesTheQueuesFirstDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
        try newCardInDeck("El Grito", deck: "Arte", in: engine)
        time.advance(by: minutes(1))
        try newCardInDeck("La maja desnuda", deck: "Arte::Barroco", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("Partenón", deck: "Historia", in: engine)
        try engine.meet(gioconda)

        let arte = try engine.deckInProgress(activeHours: activeHours)
        try engine.moveInQueue(deck: "Historia", to: .first)
        let historia = try engine.deckInProgress(activeHours: activeHours)

        #expect(arte == DeckInProgress(deck: "Arte", met: 1, of: 3))
        #expect(historia == DeckInProgress(deck: "Historia", met: 0, of: 2))
    }

    // Default's one card comes in first, and Historia's a minute later.
    @Test(
        "once the queue's first deck is met in full, the menu's deck line names the next, Default too; and there's none while no deck has new cards left, nor with no cards",
        .bug(id: 541))
    func theDeckLineIsNoneWithoutNewCardsLeft() throws {
        let none = try engine.deckInProgress(activeHours: activeHours)
        let petricor = try newCardInDeck("petricor", in: engine)
        time.advance(by: minutes(1))
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let partenon = try newCardInDeck("Partenón", deck: "Historia", in: engine)

        let defaultFirst = try engine.deckInProgress(activeHours: activeHours)
        try engine.meet(petricor)
        let historia = try engine.deckInProgress(activeHours: activeHours)
        try engine.meet(coliseo)
        try engine.meet(partenon)
        let allMet = try engine.deckInProgress(activeHours: activeHours)

        #expect(none == nil)
        #expect(defaultFirst == DeckInProgress(deck: Deck.defaultName, met: 0, of: 1))
        #expect(historia == DeckInProgress(deck: "Historia", met: 0, of: 2))
        #expect(allMet == nil)
    }
}
