import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the Cards window's form, which creates cards from New Card, on
/// the default scheduler.
struct CardFormTests {
    let time = ManualTimeSource(now: Date(timeIntervalSince1970: 1_760_000_000))
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler
    /// A front partly in bold, as the form's bar makes it, which its
    /// canonical HTML writes as `<b>`.
    let formattedFront = Formatting(html: "<strong>Hola</strong> mundo")
    /// A back that's a bulleted list, its second item in italics, which its
    /// canonical HTML writes as `<i>`.
    let formattedBack = Formatting(html: "<ul><li>uno</li><li><em>dos</em></li></ul>")

    init() throws {
        engine = try Engine(location: .inMemory, time: time)
    }

    /// Opens the Cards window and reads the cards, as the window does once
    /// it listens for the reasons to read them again.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
    }

    @Test("Add is off while a side is blank")
    func addIsOffWhileASideIsBlank() throws {
        var window = openWindow()
        window.openNewCardForm()
        let opened = try #require(window.cardForm)

        window.type(front: "petricor")
        let withFrontOnly = window.cardForm?.canAdd
        window.type(front: "  ", back: "El olor de la lluvia.")
        let withBlankFront = window.cardForm?.canAdd
        window.type(front: "petricor", back: "El olor de la lluvia.")
        let withBothSides = window.cardForm?.canAdd

        #expect(!opened.canAdd)
        #expect(withFrontOnly == false)
        #expect(withBlankFront == false)
        #expect(withBothSides == true)
        window.addCard()
        #expect(try engine.cards().map(\.front) == ["petricor"])
    }

    // Add empties the front and back for the next card and lists the card it
    // added; the form shows no tags and no type, so that card has neither
    // (#538).
    @Test("after Add, the front and back are empty, and the card has no tags and no type", .bug(id: 538))
    func afterAddTheSidesAreEmptyAndTheCardHasNoTagsOrType() throws {
        var window = openWindow()
        window.openNewCardForm()
        window.type(front: "petricor", back: "El olor de la lluvia.")

        window.addCard()

        let added = try #require(try engine.cards().first)
        #expect(added.type == nil)
        #expect(added.front == "petricor")
        #expect(added.tags == [])
        #expect(try engine.reviewNow(.defaults) == [.new(added)])
        let draft = try #require(window.cardForm?.draft)
        #expect(draft.front.text == "")
        #expect(draft.back.text == "")
        #expect(window.cardForm?.addedCards == [added])
        #expect(window.cardForm?.canAdd == false)
        #expect(window.listedCardIDs == [added.id])
    }

    // The form asks for no source, so the card it adds has none.
    @Test("a card made with the form has no source", .bug(id: 607))
    func aCardMadeWithTheFormHasNoSource() throws {
        var window = openWindow()
        window.openNewCardForm()
        window.type(front: "Clavel", back: "Dianthus caryophyllus.")

        window.addCard()

        let added = try #require(try engine.cards().first)
        #expect(added.source == nil)
    }

    // The form's bar gives each side its formatting beside its text, and Add
    // saves both through CardContent, as every way in does.
    @Test("Add saves each side's formatting as its canonical HTML, beside its plain text", .bug(id: 621))
    func addSavesEachSidesFormatting() throws {
        var window = openWindow()
        window.openNewCardForm()
        window.type(front: "Hola mundo", back: "uno\ndos")
        window.format(front: formattedFront, back: formattedBack)

        window.addCard()

        let added = try #require(try engine.cards().first)
        #expect(added.front == "Hola mundo")
        #expect(added.frontHTML == "<b>Hola</b> mundo")
        #expect(added.back == "uno\ndos")
        #expect(added.backHTML == "<ul><li>uno</li><li><i>dos</i></li></ul>")
    }

    // So that the next card starts plain.
    @Test("after Add, the front and back are empty, their formatting too, and the next card has none", .bug(id: 621))
    func afterAddTheSidesFormattingIsCleared() throws {
        var window = openWindow()
        window.openNewCardForm()
        window.type(front: "Hola mundo", back: "uno\ndos")
        window.format(front: formattedFront, back: formattedBack)

        window.addCard()
        let draft = try #require(window.cardForm?.draft)
        window.type(front: "petricor", back: "El olor de la lluvia.")
        window.addCard()

        #expect(draft.front.text == "" && draft.front.formatting == nil)
        #expect(draft.back.text == "" && draft.back.formatting == nil)
        let next = try #require(try engine.cards().last)
        #expect(next.front == "petricor")
        #expect(next.frontHTML == nil && next.backHTML == nil)
    }

    // As every way in, Add keeps a formatting only as the formatting of its
    // side's text, which a card keeps without the spaces around it.
    @Test(
        "Add saves no formatting whose plain text isn't its side's text, none for marks on the spaces around a side's text alone, and none for a side with no text",
        .bug(id: 621))
    func addSavesNoFormattingThatIsntItsSidesText() throws {
        let bold = Formatting.Marks(isBold: true)
        var window = openWindow()
        window.openNewCardForm()
        window.type(front: "Hola mundo", back: "uno\ndos")
        window.format(front: Formatting(html: "<b>Hola</b>"), back: formattedBack)
        window.addCard()
        window.type(front: "   ", back: "petricor ")
        window.putImageInForm(.data(try picture(width: 800, height: 600)), on: .front)
        window.format(
            front: Formatting(blocks: [.paragraph([Formatting.Run("   ", marks: bold)])]),
            back: Formatting(blocks: [.paragraph([Formatting.Run("petricor"), Formatting.Run(" ", marks: bold)])]))
        window.addCard()

        let added = try engine.cards()
        try #require(added.count == 2)
        #expect(added[0].front == "Hola mundo")
        #expect(added[0].frontHTML == nil)
        #expect(added[0].backHTML == "<ul><li>uno</li><li><i>dos</i></li></ul>")
        #expect(added[1].frontImage != nil)
        #expect(added[1].frontHTML == nil)
        #expect(added[1].back == "petricor")
        #expect(added[1].backHTML == nil)
    }

    // Add stays on, to keep a duplicate on purpose, like the same word with
    // another meaning.
    @Test("the warning names the card a front repeats and goes when the front changes")
    func theWarningNamesTheCardAFrontRepeats() throws {
        try newCard("serendipia", in: engine)
        let anio = try engine.create(card(nil, front: "Año", back: "Doce meses."))
        var window = openWindow()
        window.openNewCardForm()

        window.type(front: " año ", back: "Otro significado.")
        let warned = window.cardForm?.frontWarning
        let canAddWarned = window.cardForm?.canAdd
        window.type(front: "ano")
        let changed = window.cardForm?.frontWarning
        window.type(front: "año")
        window.addCard()
        let afterAdd = window.cardForm?.frontWarning

        #expect(warned == .repeats(anio))
        #expect(canAddWarned == true)
        #expect(changed == nil)
        #expect(afterAdd == nil)
        #expect(try engine.cards().map(\.front) == ["serendipia", "Año", "año"])
    }

    // So that typing doesn't read every card's front at each key.
    @Test("the warning checks the front against the cards as the window last read them")
    func theWarningChecksTheCardsAsLastRead() throws {
        var window = openWindow()
        window.openNewCardForm()
        window.type(front: "petricor", back: "El olor de la lluvia.")
        // From the command line, while the form is open.
        let petricor = try engine.create(card(nil, front: "Petricor", back: "Olor a tierra mojada."))

        window.type(front: "petricor ")
        let typedBeforeReading = window.cardForm?.frontWarning
        window.read(with: scheduler)

        #expect(typedBeforeReading == nil)
        #expect(window.cardForm?.frontWarning == .repeats(petricor))
    }

    // As the deck does, so that several words in a row go both ways.
    @Test("Both ways is off for a new card, Add saves the card going the way it says, and it stays for the next card")
    func bothWaysIsOffForANewCardAndStaysAfterAdd() throws {
        var window = openWindow()
        window.openNewCardForm()
        let opened = try #require(window.cardForm)
        window.type(front: "petricor", back: "El olor de la lluvia.")
        window.addCard()

        window.switchBothWays(true)
        window.type(front: "coloratura", back: "Los adornos rápidos del canto.")
        window.addCard()

        #expect(!opened.draft.bothWays)
        #expect(try engine.cards().map(\.bothWays) == [false, true])
        #expect(window.cardForm?.draft.bothWays == true)
    }

    // A deck's grid lists a card just added at its end, which may be far
    // down it.
    @Test(
        "after Add, the grid selects the card added and scrolls to it while it lists it, and a card added to a deck it doesn't list leaves the selection as it was",
        .bug(id: 536))
    func addSelectsTheCardAddedAndScrollsToIt() throws {
        let ojala = try engine.create(card(nil, front: "ojalá", back: "Ojalá que llueva café."), deck: "Palabras")
        var window = openWindow()
        window.choose(.cards(.deck("Palabras")))
        window.clickTile(ojala.id, .alone)
        window.openNewCardForm()

        window.type(front: "petricor", back: "El olor de la lluvia.")
        window.addCard()
        let petricor = try #require(window.cardForm?.addedCards.last)
        let selectedOnAdding = window.selectedRows.map(\.id)
        let revealedOnAdding = window.cardToReveal
        // The grid scrolled to it.
        window.cardRevealed()
        var draft = try #require(window.cardForm?.draft)
        draft.deck = "Historia"
        window.changeDraft(draft)
        window.type(front: "Coliseo", back: "En Roma.")
        window.addCard()

        #expect(petricor.deck == "Palabras")
        #expect(selectedOnAdding == [petricor.id])
        #expect(revealedOnAdding == petricor.id)
        #expect(try engine.cards().map(\.front) == ["ojalá", "petricor", "Coliseo"])
        #expect(window.listedCardIDs == [ojala.id, petricor.id])
        #expect(window.selectedRows.map(\.id) == [petricor.id])
        #expect(window.cardToReveal == nil)
    }

    // So that what was typed isn't lost.
    @Test(
        "showing the card a front repeats sets the form aside and selects the card in its deck, scrolled to, and New Card brings the form back as it was",
        .bug(id: 536))
    func showingTheRepeatedCardSelectsIt() throws {
        let serendipia = try newCardInDeck("serendipia", deck: "Palabras", in: engine)
        let ataraxia = try newCard("ataraxia", in: engine)
        var window = openWindow()
        window.search(for: "algo")

        window.openNewCardForm()
        window.type(front: "Serendipia", back: "Un hallazgo por casualidad.")
        window.putImageInForm(.data(try picture(width: 800, height: 600)), on: .back)
        window.showRepeatedCard()
        let shownFirst = (window.sidebarItem, window.search, window.selectedRows.map(\.id), window.cardForm)
        let revealedFirst = window.cardToReveal
        // The grid scrolled to it.
        window.cardRevealed()
        window.openNewCardForm()
        let broughtBack = try #require(window.cardForm)
        window.type(front: "ataraxia")
        window.showRepeatedCard()

        #expect(shownFirst.0 == .cards(.deck("Palabras")))
        #expect(shownFirst.1 == "")
        #expect(shownFirst.2 == [serendipia.id])
        #expect(shownFirst.3 == nil)
        #expect(revealedFirst == serendipia.id)
        #expect(broughtBack.draft.front.text == "Serendipia")
        #expect(broughtBack.draft.back.text == "Un hallazgo por casualidad.")
        #expect(broughtBack.frontWarning == .repeats(serendipia))
        let image = try #require(broughtBack.draft.back.image)
        #expect(try window.images[image]?.get() != nil)
        #expect(window.sidebarItem == .cards(.deck(Deck.defaultName)))
        #expect(window.selectedRows.map(\.id) == [ataraxia.id])
        #expect(window.cardToReveal == ataraxia.id)
    }

    // A deck lists the cards set aside on their own too (#539), so Show Card
    // finds a repeat set aside in its deck's grid, dimmed, with Put Back.
    @Test(
        "showing the card a front repeats selects it in its deck while it's set aside on its own, with Put Back",
        .bug(id: 539))
    func showingARepeatedCardSetAsideSelectsIt() throws {
        let serendipia = try newCardInDeck("serendipia", deck: "Palabras", in: engine)
        let setAside = try engine.bury(serendipia.id)
        try newCard("ataraxia", in: engine)
        var window = openWindow()

        window.openNewCardForm()
        window.type(front: "Serendipia", back: "Un hallazgo por casualidad.")
        let warning = window.cardForm?.frontWarning
        window.showRepeatedCard()

        #expect(warning == .repeats(setAside))
        #expect(window.sidebarItem == .cards(.deck("Palabras")))
        #expect(window.listedCardIDs == [serendipia.id])
        #expect(window.selectedRows.map(\.id) == [serendipia.id])
        #expect(window.cardToReveal == serendipia.id)
        #expect(window.tiles.map(\.mark) == [.setAside])
        #expect(window.actions == [.edit, .putBack, .changeDeck, .addToDeck, .delete])
    }
}

extension CardsWindowState {
    /// Types into the form's fields, in place of what they held, as the user
    /// would, leaving alone each field whose text is nil.
    fileprivate mutating func type(front: String? = nil, back: String? = nil) {
        guard var draft = cardForm?.draft else { return }
        draft.front.text = front ?? draft.front.text
        draft.back.text = back ?? draft.back.text
        changeDraft(draft)
    }

    /// Gives the form's sides the formatting the bar makes, as the user
    /// would, its text already typed, leaving alone each side whose
    /// formatting is nil.
    fileprivate mutating func format(front: Formatting? = nil, back: Formatting? = nil) {
        guard var draft = cardForm?.draft else { return }
        draft.front.formatting = front ?? draft.front.formatting
        draft.back.formatting = back ?? draft.back.formatting
        changeDraft(draft)
    }

    /// Turns the form's Both ways switch on, or off when `bothWays` is false.
    fileprivate mutating func switchBothWays(_ bothWays: Bool) {
        guard var draft = cardForm?.draft else { return }
        draft.bothWays = bothWays
        changeDraft(draft)
    }

    /// The ids of the cards the grid lists, or nil when it couldn't read
    /// them.
    fileprivate var listedCardIDs: [Int64]? {
        guard case .success(.cards(let rows)) = listing else {
            return nil
        }
        return rows.map(\.id)
    }
}
