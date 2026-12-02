import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on a deck's color and emoji (ADR 0024), which Lucas picks so that
/// subjects stand apart at a glance, as a tag's (#206), each optional, and
/// each the deck's own alone: no deck takes another's (ADR 0052).
struct DeckColorAndEmojiTests {
    let engine: Engine

    init() throws {
        let calendar = try buenosAiresCalendar()
        engine = try Engine(
            location: .inMemory, time: ManualTimeSource(now: try morning(of: 14, in: calendar)), calendar: calendar)
    }

    @Test(
        "a deck's color and emoji are stored and read back, and no deck in a folder of its name takes them",
        .bug(id: 620))
    func aDecksColorAndEmojiAreReadBackItsOwnAlone() throws {
        try newCardInDeck("Gioconda", deck: "Arte::Pintura::Renacimiento", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)

        try engine.setColor(.orange, ofDeck: "Arte")
        try engine.setEmoji(Emoji("🎨"), ofDeck: "Arte")
        try engine.setEmoji(Emoji("🖼️"), ofDeck: "Arte::Pintura")
        try engine.setColor(.blue, ofDeck: "Historia")

        #expect(
            try engine.decks() == [
                Deck(name: "Arte", color: .orange, emoji: "🎨"),
                Deck(name: "Arte::Pintura", emoji: "🖼️"), Deck(name: "Arte::Pintura::Renacimiento"),
                Deck(name: "Historia", color: .blue),
            ])
        #expect(
            try engine.decks().map { [$0.shownEmoji ?? "-", $0.shownColor?.rawValue ?? "-"] } == [
                ["🎨", "orange"], ["🖼️", "-"], ["-", "-"], ["-", "blue"],
            ])
    }

    @Test(
        "taking a deck's color and emoji away leaves it with none, whatever a deck named as its folder has, and leaves the deck where it was",
        .bug(id: 620))
    func takingThemAwayLeavesNone() throws {
        try newCardInDeck("Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.setColor(.orange, ofDeck: "Arte")
        try engine.setColor(.purple, ofDeck: "Arte::Pintura")
        try engine.setEmoji(Emoji("🖼️"), ofDeck: "Arte::Pintura")

        try engine.setColor(nil, ofDeck: "Arte::Pintura")
        try engine.setEmoji(nil, ofDeck: "Arte::Pintura")

        #expect(
            try engine.decks() == [
                Deck(name: "Arte", color: .orange), Deck(name: "Arte::Pintura"),
            ])
    }

    @Test("Default takes a color and an emoji too, which it keeps while its cards come and go")
    func defaultTakesAColorAndAnEmoji() throws {
        let petricor = try newCardInDeck("petricor", in: engine)

        try engine.setColor(.gray, ofDeck: Deck.defaultName)
        try engine.setEmoji(Emoji("📥"), ofDeck: Deck.defaultName)
        try engine.changeDeck(of: [petricor.id], to: "Palabras")
        try engine.changeDeck(of: [petricor.id], to: Deck.defaultName)

        #expect(
            try engine.decks() == [
                Deck(name: Deck.defaultName, color: .gray, emoji: "📥"), Deck(name: "Palabras"),
            ])
    }

    @Test("an emoji that isn't one emoji, and a deck's name the engine refuses, are refused, changing nothing")
    func whatIsRefused() throws {
        try newCardInDeck("Gioconda", deck: "Arte", in: engine)
        try engine.setEmoji(Emoji("🎨"), ofDeck: "Arte")

        #expect(throws: EngineError.notOneEmoji) { try engine.setEmoji(Emoji("arte"), ofDeck: "Arte") }
        #expect(throws: EngineError.blankDeckName) { try engine.setColor(.red, ofDeck: " :: ") }
        #expect(throws: EngineError.defaultDeckName("Default")) { try engine.setColor(.red, ofDeck: "Default") }
        #expect(try engine.decks() == [Deck(name: "Arte", emoji: "🎨")])
    }
}
