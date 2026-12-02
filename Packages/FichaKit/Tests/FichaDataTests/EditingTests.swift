import FichaCore
import Foundation
import GRDB
import Testing

// For `Engine.edit(_:with:deck:bothWays:)`, an edit with a card's whole
// content, which only the tests make, and for a card's type column, which a
// test writes and reads as another device's card can leave it.
@testable import FichaData

/// Tests on editing in the Cards window: a card changes its content and keeps
/// its progress, and is fixed when it's flagged, and the window's save leaves
/// its type and its tags as they are, and gives each side the formatting the
/// editor holds for it.
struct EditingTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let settings = ReviewSettings.defaults
    /// The front's formatting, as canonical HTML.
    let frontHTML = "<b>Hola</b> mundo"
    /// The back's formatting, as canonical HTML.
    let backHTML = "<ul><li>uno</li><li><i>dos</i></li></ul>"

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    @Test("an edit changes a card's content and keeps its progress, its due time and its review log")
    func anEditKeepsTheCardsProgress() throws {
        // serendipia graduates with two goods, due a day later, and Lucas
        // edits it before it's due.
        let serendipia = try newCard("serendipia", in: engine)
        try engine.climb(serendipia, goods: 2, movingForward: time)
        let standing = try engine.standing(of: serendipia.id, with: settings.scheduler)
        let log = try engine.reviewLog()
        time.advance(by: hours(1))

        let edited = try engine.edit(
            serendipia.id,
            with: card(
                .concept, front: "serendipia", back: "Un hallazgo valioso por casualidad.", tags: ["lenguaje"],
                source: "Un podcast de etimología")
        )

        #expect(edited.type == .concept)
        #expect(edited.front == "serendipia")
        #expect(edited.back == "Un hallazgo valioso por casualidad.")
        #expect(edited.tags == ["lenguaje"])
        #expect(edited.source == "Un podcast de etimología")
        #expect(edited.createdAt == serendipia.createdAt)
        #expect(try engine.cards() == [edited])
        #expect(try engine.reviewLog() == log)
        #expect(try engine.standing(of: serendipia.id, with: settings.scheduler) == standing)
        time.move(to: try #require(standing.due))
        #expect(try engine.reviewNow(settings) == [.review(edited)])
    }

    // The Cards window (#87) has no button to unflag a card flagged by
    // mistake: Lucas saves it as it is.
    @Test(
        "editing a flagged card fixes it, even with its content unchanged: it's back where it stood in Lucas's reviews")
    func editingAFlaggedCardFixesIt() throws {
        // serendipia climbs to the second step, 4 hours, and Lucas flags it
        // before it's due.
        let serendipia = try newCard("serendipia", in: engine)
        try engine.climb(serendipia, goods: 1, movingForward: time)
        let standing = try engine.standing(of: serendipia.id, with: settings.scheduler)
        try engine.flag(serendipia.id, note: note("Falta decir de dónde viene"))
        time.advance(by: hours(1))

        let edited = try engine.edit(
            serendipia.id,
            with: card(
                serendipia.type, front: serendipia.front, back: serendipia.back, tags: serendipia.tags,
                source: serendipia.source)
        )

        #expect(edited == serendipia)
        #expect(try engine.flaggedCards().isEmpty)
        #expect(try engine.standing(of: serendipia.id, with: settings.scheduler) == standing)
        time.move(to: try #require(standing.due))
        #expect(try engine.reviewNow(settings) == [.review(edited)])
    }

    // Lucas can edit a buried card before deciding whether to unbury it.
    @Test("an edited buried card stays buried, and once unburied it's back in Lucas's reviews, fixed if it was flagged")
    func anEditedBuriedCardStaysBuried() throws {
        // serendipia and ubuntu are due on the first step, and ubuntu was
        // flagged before Lucas buried it.
        let serendipia = try newCard("serendipia", in: engine)
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.meet(serendipia)
        try engine.meet(ubuntu)
        try engine.flag(ubuntu.id, note: note("Falta un ejemplo"))
        let buried = try engine.bury([serendipia.id, ubuntu.id])
        time.advance(by: hours(1))

        let edited = [
            try engine.edit(
                serendipia.id, with: card(.word, front: "serendipia", back: "Un hallazgo valioso por casualidad.")),
            try engine.edit(
                ubuntu.id,
                with: card(.concept, front: "ubuntu", back: "Soy porque somos: una persona lo es por las demás.")),
        ]

        #expect(edited.map(\.buriedAt) == buried.map(\.buriedAt))
        #expect(edited.map(\.flag) == [nil, nil])
        #expect(try engine.reviewNow(settings).isEmpty)
        #expect(try engine.flaggedCards().isEmpty)
        try engine.unbury([serendipia.id, ubuntu.id])
        #expect(try engine.reviewNow(settings).map(\.card.front) == ["serendipia", "ubuntu"])
        #expect(try engine.flaggedCards().isEmpty)
    }

    // iCloud's engine sends in batches, so a card's record can reach the Mac
    // before the record of its user type, "Ley", made on the iPhone: until it
    // comes, the card reads as one with no type. The window shows no types
    // or tags (#538), and its save writes neither, whatever its content says.
    @Test(
        "saving an edit in the Cards window leaves the card's type and tags as the database holds them, a user type this device doesn't hold yet included",
        .bug(id: 538))
    func savingAnEditLeavesATypeThisDeviceDoesntHold() throws {
        let ley = try #require(UUID(uuidString: "6F1A0E2C-3B7D-4C55-9E8A-2D4F1B7C9A10"))
        let mayo = try engine.create(
            card(nil, front: "Revolución de Mayo", back: "1810.", tags: ["historia::Argentina", "política"]))
        try engine.write { db in
            try db.execute(sql: "UPDATE card SET type = ? WHERE id = ?", arguments: [ley.uuidString, mayo.id])
        }
        var window = engine.openCardsWindow(with: settings.scheduler)
        window.read(with: settings.scheduler)
        window.select([mayo.id])

        window.startEditing()
        window.saveCard(
            try card(.concept, front: "Revolución de Mayo", back: "El 25 de mayo de 1810.", tags: ["efemérides"]))

        let saved = try #require(try engine.cards().first { $0.id == mayo.id })
        let typeColumn = try engine.read { db in
            try String.fetchOne(db, sql: "SELECT type FROM card WHERE id = ?", arguments: [mayo.id])
        }
        #expect(window.failure == nil)
        #expect(saved.back == "El 25 de mayo de 1810.")
        #expect(saved.type == nil)
        #expect(saved.tags == ["historia::Argentina", "política"])
        #expect(typeColumn == ley.uuidString)
    }

    // The editor shows each side's formatting, and Save gives each side what
    // the editor holds for it, so a side it never changed keeps the card's.
    @Test(
        "an edit in the Cards window starts with the card's formatting and keeps a side's it didn't touch, and an edit of the deck alone keeps both",
        .bug(id: 621))
    func anEditKeepsTheFormattingItDidntTouch() throws {
        let saludo = try formattedCard()
        try engine.makeDeck(named: "Saludos")
        var window = openWindow()
        window.select([saludo.id])

        window.startEditing()
        let shown = window.editedFormatting
        window.setDeckInEditor("Saludos")
        window.saveCard(try card(nil, front: "Hola mundo", back: "uno\ndos"))
        let movedOnly = try engine.card(saludo.id)
        // Saludos lists its own cards, so the card, now in it, is chosen
        // there. Lucas types a new back over the list, as plain text.
        window.choose(.cards(.deck("Saludos")))
        window.select([saludo.id])
        window.startEditing()
        window.setFormattingInEditor(nil, on: .back)
        window.saveCard(try card(nil, front: "Hola mundo", back: "uno, dos"))
        let backEdited = try engine.card(saludo.id)

        #expect(shown.front == Formatting(html: frontHTML))
        #expect(shown.back == Formatting(html: backHTML))
        #expect(window.failure == nil)
        #expect(movedOnly.deck == "Saludos")
        #expect(movedOnly.frontHTML == frontHTML && movedOnly.backHTML == backHTML)
        #expect(backEdited.back == "uno, dos")
        #expect(backEdited.frontHTML == frontHTML)
        #expect(backEdited.backHTML == nil)
    }

    // A content alone can't say it: a side given no HTML and its text as it
    // was keeps the card's formatting (#619), as `ficha fix` without html
    // still does.
    @Test(
        "an edit in the Cards window that takes a side's formatting off, keeping its text, leaves that side with none",
        .bug(id: 621))
    func anEditThatTakesASidesFormattingOffLeavesItWithNone() throws {
        let saludo = try formattedCard()
        var window = openWindow()
        window.select([saludo.id])

        window.startEditing()
        window.setFormattingInEditor(nil, on: .front)
        window.saveCard(try card(nil, front: "Hola mundo", back: "uno\ndos"))

        let saved = try engine.card(saludo.id)
        #expect(window.failure == nil)
        #expect(saved.front == "Hola mundo")
        #expect(saved.frontHTML == nil)
        #expect(saved.back == "uno\ndos")
        #expect(saved.backHTML == backHTML)
    }

    @Test(
        "an edit in the Cards window that changes a side's formatting saves it as its canonical HTML",
        .bug(id: 621))
    func anEditThatChangesASidesFormattingSavesIt() throws {
        let saludo = try formattedCard()
        var window = openWindow()
        window.select([saludo.id])

        window.startEditing()
        window.setFormattingInEditor(Formatting(html: "<em>Hola</em> mundo"), on: .front)
        window.saveCard(try card(nil, front: "Hola mundo", back: "uno\ndos"))

        let saved = try engine.card(saludo.id)
        #expect(window.failure == nil)
        #expect(saved.front == "Hola mundo")
        #expect(saved.frontHTML == "<i>Hola</i> mundo")
        #expect(saved.backHTML == backHTML)
    }

    // A side's formatting the window holds whose plain text isn't the side's
    // text, as one the editor never changed while the text did would be,
    // leaves the side with none: the window's path for #619's rule that a
    // side whose text changed loses its formatting.
    @Test(
        "an edit in the Cards window saves no formatting whose plain text isn't its side's text, and keeps the other side's",
        .bug(id: 621))
    func anEditSavesNoFormattingThatIsntItsSidesText() throws {
        let saludo = try formattedCard()
        var window = openWindow()
        window.select([saludo.id])

        window.startEditing()
        window.saveCard(try card(nil, front: "Hola mundo", back: "uno, dos"))

        let saved = try engine.card(saludo.id)
        #expect(window.failure == nil)
        #expect(saved.frontHTML == frontHTML)
        #expect(saved.back == "uno, dos")
        #expect(saved.backHTML == nil)
    }

    @Test("giving a side formatting while no card is edited changes nothing", .bug(id: 621))
    func givingFormattingOutsideAnEditChangesNothing() throws {
        let saludo = try formattedCard()
        var window = openWindow()
        window.select([saludo.id])

        window.setFormattingInEditor(Formatting(html: "<i>Hola</i> mundo"), on: .front)
        let outside = window.editedFormatting
        window.startEditing()

        #expect(outside.front == nil && outside.back == nil)
        #expect(window.editedFormatting.front == Formatting(html: frontHTML))
    }

    @Test("a tile of the grid has its card's front formatting, and a plain front's has none", .bug(id: 621))
    func aTileHasItsFrontsFormatting() throws {
        let saludo = try formattedCard()
        let petricor = try engine.create(try card(nil, front: "petricor", back: "El olor de la lluvia."))
        var window = openWindow()
        window.choose(.cards(.deck(Deck.defaultName)))

        let formattedTile = try #require(window.tiles.first { $0.id == saludo.id })
        let plainTile = try #require(window.tiles.first { $0.id == petricor.id })

        #expect(formattedTile.frontFormatting == Formatting(html: frontHTML))
        #expect(plainTile.frontFormatting == nil)
    }

    /// Opens the Cards window and reads the cards, as the window does once
    /// it listens for the reasons to read them again.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: settings.scheduler)
        window.read(with: settings.scheduler)
        return window
    }

    /// Makes a card whose front and back have formatting.
    private func formattedCard() throws -> Card {
        try engine.create(
            try #require(
                CardContent(
                    type: nil, front: "Hola mundo", back: "uno\ndos", tags: [], source: nil, frontHTML: frontHTML,
                    backHTML: backHTML)))
    }
}
