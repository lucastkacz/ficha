import FichaCore
import Foundation
import Testing

// For `Engine.editFromTheCardsWindow(_:with:formatting:deck:bothWays:)`, the
// Cards window's edit, which its state calls.
@testable import FichaData

/// Tests on a side's formatting as a card changes (#619): the ways in that
/// give a side's text alone, the Cards window's edit given no formatting,
/// `ficha fix` without `"html": true` and a fix with a content, keep a
/// side's formatting while its text stays the same, and drop it when the
/// text changed; `ficha fix` with `"html": true` replaces it, a change to
/// the formatting alone included; and putting a file on a side, or taking
/// one off, keeps it.
struct FormattingKeptTests {
    let time = ManualTimeSource(now: Date(timeIntervalSince1970: 1_760_000_000))
    let engine: Engine
    /// The front's formatting, as canonical HTML.
    let frontHTML = "<b>Hola</b> mundo"
    /// The back's formatting, as canonical HTML.
    let backHTML = "<ul><li>uno</li><li><i>dos</i></li></ul>"

    init() throws {
        engine = try Engine(location: .inMemory, time: time)
    }

    @Test(
        "`ficha fix` without html keeps a side's formatting while its text stays the same, and drops it when the text changed",
        .bug(id: 619))
    func fixingWithTextKeepsTheFormattingOfASideThatStays() async throws {
        let saludo = try formattedCard()
        try engine.flag(saludo.id, note: note("Agregar tres"))

        let fixed = try await engine.fix(saludo.id, with: draft(nil, front: "Hola mundo", back: "uno\ndos\ntres"))

        #expect(fixed.front == "Hola mundo")
        #expect(fixed.frontHTML == frontHTML)
        #expect(fixed.back == "uno\ndos\ntres")
        #expect(fixed.backHTML == nil)
    }

    // The agent gives the front in italics instead of bold, the same text,
    // and the back as HTML with no formatting.
    @Test(
        "`ficha fix` with html true replaces a side's formatting, a change to the formatting alone moving when the card was edited, and HTML without formatting clears it",
        .bug(id: 619))
    func fixingWithHTMLReplacesTheFormatting() async throws {
        let saludo = try formattedCard()
        try engine.flag(saludo.id, note: note("En cursiva"))
        time.advance(by: minutes(1))

        let fixed = try await engine.fix(saludo.id, with: htmlDraft(front: "<i>Hola</i> mundo", back: "uno<br>dos"))

        #expect(saludo.editedAt == nil)
        #expect(fixed.front == "Hola mundo")
        #expect(fixed.frontHTML == "<i>Hola</i> mundo")
        #expect(fixed.back == "uno\ndos")
        #expect(fixed.backHTML == nil)
        #expect(fixed.editedAt == time.now)
    }

    @Test(
        "an edit in the Cards window keeps a side's formatting while its text stays the same, and drops it when the text changed",
        .bug(id: 619))
    func anEditInTheCardsWindowKeepsTheFormattingOfASideThatStays() throws {
        let saludo = try formattedCard()

        let edited = try engine.editFromTheCardsWindow(
            saludo.id, with: card(nil, front: "Hola mundo", back: "uno, dos"), deck: Deck.defaultName,
            bothWays: false)

        #expect(edited.frontHTML == frontHTML)
        #expect(edited.back == "uno, dos")
        #expect(edited.backHTML == nil)
    }

    @Test(
        "a fix with a content keeps a side's formatting while its text stays the same, and drops it when the text changed",
        .bug(id: 619))
    func aFixWithAContentKeepsTheFormattingOfASideThatStays() throws {
        let saludo = try formattedCard()
        try engine.flag(saludo.id, note: note("Cambiar el saludo"))

        let fixed = try engine.fix(saludo.id, with: card(nil, front: "Hola, mundo", back: "uno\ndos"))

        #expect(fixed.front == "Hola, mundo")
        #expect(fixed.frontHTML == nil)
        #expect(fixed.backHTML == backHTML)
    }

    @Test(
        "putting an image or a sound on a formatted side, or taking it off, keeps the formatting of both sides",
        .bug(id: 619))
    func aFileOnAFormattedSideKeepsItsFormatting() async throws {
        let saludo = try formattedCard()
        let bird = try engine.addImage(picture(width: 800, height: 600, red: 0.8))

        let withImage = try await engine.attach(.image(bird), to: .front, of: saludo.id)
        let withoutImage = try engine.detach(.image, from: .front, of: saludo.id)

        #expect(withImage.frontImage == bird)
        #expect(withImage.frontHTML == frontHTML && withImage.backHTML == backHTML)
        #expect(withoutImage.frontImage == nil)
        #expect(withoutImage.frontHTML == frontHTML && withoutImage.backHTML == backHTML)
    }

    /// Makes a card whose front and back have formatting.
    private func formattedCard() throws -> Card {
        try engine.create(
            try #require(
                CardContent(
                    type: nil, front: "Hola mundo", back: "uno\ndos", tags: [], source: nil, frontHTML: frontHTML,
                    backHTML: backHTML)))
    }

    /// A card for `ficha fix` with `"html": true`, its sides as HTML.
    private func htmlDraft(front: String, back: String) -> CardDraft {
        CardDraft(
            type: nil, front: front, back: back, tags: [], source: nil, frontImage: .keep, backImage: .keep,
            frontSound: .keep, backSound: .keep, bothWays: nil, isHTML: true)
    }
}
