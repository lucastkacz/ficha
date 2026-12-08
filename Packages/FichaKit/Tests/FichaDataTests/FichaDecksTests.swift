import FichaCore
import Foundation
import ImageIO
import Testing

// For a deck's file's cards and images, which only the tests read whole, and
// `Engine.edit(_:with:deck:bothWays:)`, an edit with a card's whole content,
// which only the tests make.
@testable import FichaData

/// The painters Pinturas' paintings may be by, each with the year
/// they died.
private let painters: [String: Int] = [
    "Cándido López": 1902,
    "Prilidiano Pueyrredón": 1870,
    "Eduardo Sívori": 1918,
    "Ángel Della Valle": 1903,
    "Ernesto de la Cárcova": 1927,
    "Martín Malharro": 1911,
    "Fernando Fader": 1935,
    "Pío Collivadino": 1945,
    "Reinaldo Giudici": 1921,
    "Augusto Ballerini": 1902,
    "Carlos Morel": 1894,
    "Graciano Mendilaharzu": 1894,
    "Ramón Silva": 1919,
    "Walter de Navazio": 1921,
    "Valentín Thibon de Libian": 1931,
]

/// Tests on Ficha's decks (ADR 0040, ADR 0054, #458, #644), the eight decks'
/// `.ficha` files in the repo's `App/FichaDecks/` (ADR 0044), which the app
/// bundles: how each comes in, into its folder, what their pictures credit,
/// a picture card's question on its front and its back with formatting,
/// every image 4:3, how an update of the app leaves one the user added, and
/// a deck of the first edition too, how the Cards window offers them, and
/// what How fast? says of one before it comes in (#491). They start at 9 in
/// the morning in Buenos Aires, when active hours start, on a new install,
/// at Steady, with engines in memory, or, for an update, on a database in a
/// folder of the test's own. Each fails while a file it reads isn't in the
/// repo.
final class FichaDecksTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler
    /// A folder of the test's own, for a database and the files it writes.
    let folder = URL.temporaryDirectory.appending(
        path: "FichaDecksTests-\(UUID().uuidString)",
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

    @Test(
        "each of Ficha's decks comes in through the same import as any deck's .ficha, into its deck, with no tag, each card's front with its text, under its picture when it has one, and the emoji its file holds, and adding it again adds nothing",
        .bug(id: 458), .bug(id: 542), .bug(id: 644), arguments: FichaDeck.allCases)
    func eachDeckComesInThroughTheImport(deck: FichaDeck) async throws {
        let cardCount = try #require(fichaDeckSizes[deck])
        let shipped = try fichaDeckFileInTheRepo(of: deck)
        let imported = try await cardsAsTheImportBringsThem(from: shipped)
        let file = try await engine.readFichaDeck(deck, at: shipped)

        let added = try engine.addFichaDeck(file)
        let cards = try engine.cards()
        let fileAgain = try await engine.readFichaDeck(deck, at: shipped)
        let addedAgain = try engine.addFichaDeck(fileAgain)

        let hasPictures = fichaDeckPictures[deck] != 0
        #expect(file.cardCount == cardCount)
        #expect(added.added == cardCount)
        #expect(cards.map(content(of:)) == imported.map(content(of:)))
        #expect(cards.allSatisfy { $0.deck == deck.name && $0.tags.isEmpty })
        #expect(cards.allSatisfy { ($0.frontImage != nil) == hasPictures && !$0.front.isEmpty })
        #expect(try engine.decks().first { $0.name == deck.name }?.emoji == deckJSON(inZip: shipped)?.emoji)
        #expect(addedAgain.added == 0)
        #expect(try engine.cards() == cards)
    }

    // As Wikimedia Commons credits them: "Imagen: Google Art Project ·
    // Dominio público · Wikimedia Commons", or "Imagen: Jane Doe · CC BY-SA
    // 4.0 · Wikimedia Commons", the author followed by "(recortada)" when the
    // photo was cut (ADR 0054). Every card of the decks of flowers, Pinturas
    // and Esculturas has a picture.
    @Test(
        "every picture of Ficha's decks credits its author and its license on its card's back's last line, public domain, CC0, CC BY or CC BY-SA, and has its Wikimedia Commons page as its source",
        .bug(id: 458), .bug(id: 644))
    func everyPictureIsCredited() async throws {
        var pictures: [Card] = []
        for deck in FichaDeck.allCases {
            let cards = try await cardsAsTheImportBringsThem(from: try fichaDeckFileInTheRepo(of: deck))
            pictures += cards.filter { $0.frontImage != nil || $0.backImage != nil }
        }

        let uncredited = pictures.filter { !isCredit($0.back.components(separatedBy: "\n").last ?? "") }
        let withoutPage = pictures.filter { $0.source?.hasPrefix("https://commons.wikimedia.org/wiki/File:") != true }
        #expect(pictures.count == fichaDeckPictures.values.reduce(0, +))
        #expect(uncredited.map(\.back) == [])
        #expect(withoutPage.map(\.source) == [])
    }

    // A painter who died before 1956 has been dead for 70 years, so their
    // works are in the public domain in Argentina; and a work from before
    // 1931 is in the United States too, where Wikimedia Commons is. A
    // painting's back says its title, its painter, then its year and museum,
    // such as "1894 · Museo Nacional de Bellas Artes, Buenos Aires".
    @Test(
        "every painting of Pinturas is by a painter who died before 1956, and from a year before 1931",
        .bug(id: 458))
    func everyPaintingIsInThePublicDomain() async throws {
        let paintings = try await cardsAsTheImportBringsThem(from: try fichaDeckFileInTheRepo(of: .pinturas))

        let lines = paintings.map { $0.back.components(separatedBy: "\n") }
        let byOthers = lines.filter { $0.count < 2 || painters[$0[1]] == nil }
        let fromLater = lines.filter { $0.count < 3 || (Int($0[2].prefix(while: \.isNumber)) ?? 1931) >= 1931 }
        #expect(paintings.count == 50)
        #expect(painters.values.allSatisfy { $0 < 1956 })
        #expect(byOthers == [])
        #expect(fromLater == [])
    }

    // The user added Pinturas and reviewed two of its cards. Then an
    // update of the app brings a newer file of it, and the app opens the
    // same database again.
    @Test(
        "an update of the app leaves a deck the user added, and its progress, as they were: a newer file of it, with a card's back changed and one card more, finds it added, and the Cards window doesn't offer it",
        .bug(id: 458))
    func anUpdateLeavesAnAddedDeckAsItWas() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .pinturas)
        let data = folder.appending(path: "Ficha", directoryHint: .isDirectory)
        let before = try await addPinturas(from: shipped, in: data)
        let newer = try await newerPinturas(than: shipped)

        let updated = try Engine(location: .folder(data), time: time, ids: CountingIDSource(), calendar: calendar)
        let file = try await updated.readFichaDeck(.pinturas, at: newer)
        var window = updated.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([file.deck: .success(file)])

        #expect(try updated.hasAdded(file))
        #expect(window.offeredFichaDecks == [])
        #expect(try updated.cards() == before.cards)
        #expect(try updated.reviewLog() == before.log)
    }

    // The user has a deck of their own, Lenguaje, with a new card that came
    // in a minute before, so Pinturas comes in after it.
    @Test(
        "the Cards window lists Ficha's decks the user hasn't added after Your Decks, shows the card chosen in one front and back, and once Add Deck… and How fast?'s Start add it, lists it no longer and chooses the deck",
        .bug(id: 458))
    func theCardsWindowOffersFichasDecks() async throws {
        var files: [FichaDeck: Result<FichaDeckFile, EngineError>] = [:]
        for deck in FichaDeck.allCases {
            let shipped = try fichaDeckFileInTheRepo(of: deck)
            files[deck] = .success(try await engine.readFichaDeck(deck, at: shipped))
        }
        try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        time.advance(by: minutes(1))
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        window.offerFichaDecks(files)
        let sections = window.sidebarSections.map(\.id)
        let offered = window.offeredFichaDecks
        window.choose(.fichaDeck(.palabrasLindas))
        window.chooseFichaDeckCard(0)
        let words = try #require(window.fichaDeckPreview)
        let word = try #require(words.chosenCard)
        window.choose(.fichaDeck(.pinturas))
        let pinturas = try #require(window.shownFichaDeck)
        window.chooseFichaDeckCard(0)
        let painting = try #require(window.fichaDeckPreview?.chosenCard)
        let image = try #require(painting.frontImage)
        let picture = try? window.images[image]?.get()
        window.askToAddFichaDeck()
        let asked = window.howFast
        window.startHowFast()

        #expect(sections == [.decks, .fichaDecks])
        #expect(offered == FichaDeck.allCases)
        #expect(words.deck == .palabrasLindas)
        #expect(!word.front.isEmpty)
        #expect(word.frontImage == nil)
        #expect(word.back.components(separatedBy: "\n").count == 2)
        #expect(pinturas.cardCount == 50)
        #expect(painting.front == "¿Qué cuadro es?")
        #expect(painting.back.components(separatedBy: "\n").count == 4)
        #expect(picture?.isEmpty == false)
        #expect(asked?.subject == .fichaDeck(.pinturas))
        #expect(asked?.line == .fichaDeck(cardCount: 50))
        #expect(asked?.decksAhead == ["Lenguaje"])
        #expect(window.question == nil)
        #expect(window.offeredFichaDecks == FichaDeck.allCases.filter { $0 != .pinturas })
        #expect(window.sidebarItem == .cards(.deck(FichaDeck.pinturas.name)))
        #expect(try engine.cards().count { $0.deck == FichaDeck.pinturas.name } == 50)
    }

    // Neither Palabras lindas, whose fronts are words, nor Pinturas,
    // whose fronts are paintings, is added. The user chooses Palabras
    // lindas, then Pinturas and its eighth painting.
    @Test(
        "the Cards window shows one of Ficha's decks not added as all its cards, in its file's order, each tile its front's picture or else its text, and choosing one shows it whole with its picture, writing nothing to the database",
        .bug(id: 598))
    func theCardsWindowShowsAFichaDeckWhole() async throws {
        let words = try await engine.readFichaDeck(.palabrasLindas, at: try fichaDeckFileInTheRepo(of: .palabrasLindas))
        let pinturas = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        let wordsInTheFile = words.preview.cards.map(\.content)
        let paintingsInTheFile = pinturas.preview.cards.map(\.content)
        let painting = try #require(paintingsInTheFile.dropFirst(7).first)
        let image = try #require(painting.frontImage)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([.palabrasLindas: .success(words), .pinturas: .success(pinturas)])

        window.choose(.fichaDeck(.palabrasLindas))
        let wordTiles = window.fichaDeckPreview?.tiles ?? []
        window.choose(.fichaDeck(.pinturas))
        let before = try #require(window.fichaDeckPreview)
        window.chooseFichaDeckCard(7)
        let chosen = try #require(window.fichaDeckPreview)
        let picture = try? window.images[image]?.get()
        let wordFaces = wordTiles.map(\.face)
        let paintingFaces = before.tiles.map(\.face)
        let paintingIDs = before.tiles.map(\.id)

        #expect(wordsInTheFile.count == 40)
        #expect(wordFaces == wordsInTheFile.map { face(of: $0) })
        #expect(paintingsInTheFile.count == 50)
        #expect(before.deck == .pinturas)
        #expect(paintingIDs == Array(0..<50))
        #expect(paintingFaces == paintingsInTheFile.map { face(of: $0) })
        #expect(before.chosenIndex == nil)
        #expect(before.chosenCard == nil)
        #expect(chosen.chosenIndex == 7)
        #expect(chosen.chosenCard?.front == painting.front)
        #expect(chosen.chosenCard?.back == painting.back)
        #expect(chosen.chosenCard?.frontImage == image)
        #expect(picture?.isEmpty == false)
        #expect(window.sidebarItem == .fichaDeck(.pinturas))
        #expect(try engine.cards() == [])
        #expect(try !engine.hasAdded(pinturas))
        #expect(try !engine.hasAdded(words))
    }

    // Neither deck is added. The user chooses Palabras lindas' first word,
    // then Pinturas' first painting, as the Cards window and the Welcome
    // page's preview both do.
    @Test(
        "one of Ficha's decks not added shows its cards with the formatting its file holds: each tile's front, a word in Serif, and both sides of the card chosen, a painting's question in Small and its title in bold at Title",
        .bug(id: 644))
    func aFichaDeckNotAddedShowsItsFormatting() async throws {
        let words = try await engine.readFichaDeck(.palabrasLindas, at: try fichaDeckFileInTheRepo(of: .palabrasLindas))
        let pinturas = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        let wordFronts = words.preview.cards.map { $0.content.frontHTML.map { Formatting(html: $0) } }
        let paintingFronts = pinturas.preview.cards.map { $0.content.frontHTML.map { Formatting(html: $0) } }
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([.palabrasLindas: .success(words), .pinturas: .success(pinturas)])

        window.choose(.fichaDeck(.palabrasLindas))
        window.chooseFichaDeckCard(0)
        let onWords = try #require(window.fichaDeckPreview)
        window.choose(.fichaDeck(.pinturas))
        window.chooseFichaDeckCard(0)
        let onPaintings = try #require(window.fichaDeckPreview)
        let word = try #require(onWords.chosenCard)
        let painting = try #require(onPaintings.chosenCard)
        let wordTile = lineMarks(try #require(onWords.tiles.first?.frontFormatting).html)
        let question = lineMarks(try #require(painting.textFormatting(on: .front)).html)
        let paintingBack = try #require(painting.textFormatting(on: .back))
        let backLines = lineMarks(paintingBack.html)

        #expect(onWords.tiles.map(\.frontFormatting) == wordFronts)
        #expect(onPaintings.tiles.map(\.frontFormatting) == paintingFronts)
        #expect(wordTile.map(\.font) == [.serif])
        #expect(word.textFormatting(on: .front) == onWords.tiles.first?.frontFormatting)
        #expect(word.textFormatting(on: .back)?.plainText == word.back)
        #expect(question.map(\.size) == [.small])
        #expect(paintingBack.plainText == painting.back)
        #expect(backLines.first?.isBold == true)
        #expect(backLines.first?.size == .title)
        #expect(try engine.cards() == [])
    }

    // Neither deck is added; the grid lays Palabras lindas' 40 cards 4 a row.
    // Pinturas' eighth and ninth paintings each have a picture.
    @Test(
        "in one of Ficha's decks not added, an arrow key chooses its first card while none is chosen and then moves in its grid, a card the file doesn't hold isn't chosen, the card chosen stays with its deck while the sidebar chooses another, and only the chosen card's pictures are read",
        .bug(id: 598))
    func choosingTheCardsOfAFichaDeck() async throws {
        let words = try await engine.readFichaDeck(.palabrasLindas, at: try fichaDeckFileInTheRepo(of: .palabrasLindas))
        let pinturas = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        let paintings = pinturas.preview.cards.map(\.content)
        let eighth = try #require(paintings.dropFirst(7).first?.frontImage)
        let ninth = try #require(paintings.dropFirst(8).first?.frontImage)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([.palabrasLindas: .success(words), .pinturas: .success(pinturas)])
        window.choose(.fichaDeck(.palabrasLindas))

        var moves: [Int?] = []
        for move in [CardsWindowState.TileMove.down, .down, .forward, .up] {
            window.moveFichaDeckChoice(move, tilesPerRow: 4)
            moves.append(window.fichaDeckPreview?.chosenIndex)
        }
        window.chooseFichaDeckCard(40)
        let afterOutOfRange = window.fichaDeckPreview?.chosenIndex
        window.choose(.fichaDeck(.pinturas))
        let onPinturas = try #require(window.fichaDeckPreview)
        window.choose(.fichaDeck(.palabrasLindas))
        let backOnWords = window.fichaDeckPreview?.chosenIndex
        window.choose(.fichaDeck(.pinturas))
        window.chooseFichaDeckCard(7)
        let painting = try #require(window.fichaDeckPreview)

        #expect(moves == [0, 4, 5, 1])
        #expect(afterOutOfRange == 1)
        #expect(onPinturas.chosenIndex == nil)
        #expect(onPinturas.image(eighth) == nil)
        #expect(backOnWords == 1)
        #expect(painting.image(eighth) != nil)
        #expect(painting.image(ninth) == nil)
        #expect(try engine.cards() == [])
    }

    /// What fills the tile of a card with `content`, as an added deck's grid
    /// shows it: its front's picture, or a sound alone, or else its text.
    private func face(of content: CardContent) -> CardsWindowState.Tile.Face {
        if let image = content.frontImage {
            return .picture(image)
        } else if content.front.isEmpty, content.frontSound != nil {
            return .sound
        }
        return .text(content.front)
    }

    // Flores de florería's file is missing, as from a damaged copy of the
    // app: the app reads it where it isn't. Palabras lindas' wasn't read.
    @Test(
        "the Cards window lists those of Ficha's decks the app could read, in their order, and says why the one it couldn't read isn't there, a missing file naming its deck by its name past its folder",
        .bug(id: 458), .bug(id: 644))
    func aDeckThatCouldNotBeReadIsNotListed() async throws {
        let pinturas = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        let gone = folder.appending(path: "\(FichaDeck.floresDeFloreria.fileName).ficha")
        let missing = try await #require(throws: EngineError.self) {
            try await self.engine.readFichaDeck(.floresDeFloreria, at: gone)
        }
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        window.offerFichaDecks([.floresDeFloreria: .failure(missing), .pinturas: .success(pinturas)])

        #expect(missing == .fichaDeckMissing("Flores de florería"))
        #expect(window.offeredFichaDecks == [.pinturas])
        #expect(window.failure?.action == .readFichaDeck(.floresDeFloreria))
        #expect(window.failure?.error == missing)
    }

    // The review panel asks for Pinturas twice while the window asks
    // for a new deck's name: once Lucas cancels it, and once its Create
    // makes Historia, which asks no How fast? of its own (#662), with the
    // sidebar on Lenguaje, where it was, until then.
    @Test(
        "the review panel's ask for one of Ficha's decks waits while the Cards window asks something else, and How fast? asks for it as soon as that closes, Cancel or a new deck's Create",
        .bug(id: 458), .bug(id: 662))
    func anAskForOneOfFichasDecksWaits() async throws {
        let pinturas = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([.pinturas: .success(pinturas)])

        window.askToMakeDeck()
        window.askToAddFichaDeck(.pinturas)
        let whileNaming = window.question
        window.cancelQuestion()
        let afterCancel = window.howFast?.subject
        window.cancelQuestion()
        window.choose(.cards(.deck("Lenguaje")))
        window.askToMakeDeck()
        window.askToAddFichaDeck(.pinturas)
        let whileNamingAgain = window.sidebarItem
        window.chooseNewDeck("Historia")
        let afterCreate = window.howFast?.subject

        #expect(whileNaming == .makeDeck)
        #expect(afterCancel == .fichaDeck(.pinturas))
        #expect(whileNamingAgain == .cards(.deck("Lenguaje")))
        #expect(afterCreate == .fichaDeck(.pinturas))
        #expect(window.sidebarItem == .fichaDeck(.pinturas))
        #expect(try engine.decks().contains { $0.name == "Historia" })
    }

    // Lenguaje has serendipia, which the card form's front repeats, while
    // the sidebar chose Historia; the review panel asks for Pinturas
    // meanwhile.
    @Test(
        "the review panel's ask for one of Ficha's decks waits while the card form is open, so Show Card shows the card the front repeats, and How fast? asks for it at the window's next read",
        .bug(id: 458))
    func anAskForOneOfFichasDecksWaitsForShowCard() async throws {
        let pinturas = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        let serendipia = try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        try engine.makeDeck(named: "Historia")
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([.pinturas: .success(pinturas)])
        window.choose(.cards(.deck("Historia")))
        window.openNewCardForm()
        var draft = try #require(window.cardForm?.draft)
        draft.front.text = "Serendipia"
        window.changeDraft(draft)
        window.askToAddFichaDeck(.pinturas)

        window.showRepeatedCard()
        let shown = (window.sidebarItem, window.selectedRows.map(\.id), window.cardToReveal, window.question)
        window.cardRevealed()
        window.read(with: scheduler)

        #expect(shown.0 == .cards(.deck("Lenguaje")))
        #expect(shown.1 == [serendipia.id])
        #expect(shown.2 == serendipia.id)
        #expect(shown.3 == nil)
        #expect(window.howFast?.subject == .fichaDeck(.pinturas))
        #expect(window.sidebarItem == .fichaDeck(.pinturas))
    }

    // The user is meeting Lenguaje: ubuntu, which goes both ways, was met
    // now, so its back-first way is still to come, and ojalá goes both ways
    // too, new. Música, with a new card, came in a minute later, so it waits
    // after Lenguaje. `ficha` adds the same
    // deck in another Ficha, on the same clock: its queue, its pace and its
    // move are what the window's must match.
    @Test(
        "How fast? for one of Ficha's decks says when it's all met at each pace, last in the queue and, ticked, first, ahead of every deck, and Start with Faster and Put it first adds it and sets the pace and its place as ficha pace and ficha deck queue --first do",
        .bug(id: 458), .bug(id: 491))
    func howFastForOneOfFichasDecks() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .pinturas)
        let name = FichaDeck.pinturas.name
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        for each in [engine, ficha] {
            let ubuntu = try newCardInDeck("ubuntu", deck: "Lenguaje", in: each)
            let ojala = try newCardInDeck("ojalá", deck: "Lenguaje", in: each)
            try each.setBothWays(true, of: [ubuntu.id, ojala.id])
            try each.meet(ubuntu)
        }
        time.advance(by: minutes(1))
        for each in [engine, ficha] {
            try newCardInDeck("Bach", deck: "Música", in: each)
        }
        time.advance(by: minutes(1))
        let file = try await engine.readFichaDeck(.pinturas, at: shipped)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([file.deck: .success(file)])
        window.choose(.fichaDeck(.pinturas))

        window.askToAddFichaDeck()
        let asked = try #require(window.howFast)
        window.putHowFastFirst(true)
        let ticked = window.howFast
        window.chooseHowFastPace(.faster)
        window.startHowFast()
        // What Add Deck… does in the other Ficha, with each pace's finish
        // date there, last, and then first, as `ficha deck queue --first`
        // puts it, and `ficha pace faster`.
        try ficha.addFichaDeck(try await ficha.readFichaDeck(.pinturas, at: shipped))
        let last = try Pace.allCases.map { try finish(of: name, at: $0, in: ficha) }
        try ficha.moveInQueue(deck: name, to: .first)
        let first = try Pace.allCases.map { try finish(of: name, at: $0, in: ficha) }
        let old = try ficha.progressSettings()
        var faster = old
        faster.newCardsPerDay = Pace.faster.newCardsPerDay
        try ficha.saveProgressSettings(faster, changedFrom: old)

        #expect(asked.subject == .fichaDeck(.pinturas))
        #expect(asked.line == .fichaDeck(cardCount: 50))
        #expect(asked.pace == .steady)
        #expect(asked.decksAhead == ["Lenguaje", "Música"])
        #expect(asked.offersPutItFirst)
        #expect(asked.paces.map(\.finish) == last)
        #expect(ticked?.putsFirst == true)
        #expect(ticked?.paces.map(\.finish) == first)
        #expect(first != last)
        #expect(window.question == nil)
        #expect(try engine.progressSettings() == ficha.progressSettings())
        #expect(try engine.progressSettings().newCardsPerDay == Pace.faster.newCardsPerDay)
        #expect(try engine.queue(.defaults) == ficha.queue(.defaults))
        #expect(try engine.queue(.defaults).map(\.deck) == [name, "Lenguaje", "Música"])
    }

    // The user has a deck of their own named Palabras lindas, with
    // serendipia, new, from the day before, which one of Palabras lindas'
    // cards repeats with another back, and Historia, which came in a minute
    // after it, with a new card. `ficha` adds the same deck in another
    // Ficha.
    @Test(
        "How fast? for one of Ficha's decks counts only the cards that come in, leaving out those that repeat the user's, and, when the user has a deck by its name, says when it's all met where that deck is in the queue",
        .bug(id: 458), .bug(id: 491))
    func howFastCountsTheCardsThatComeIn() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .palabrasLindas)
        let name = FichaDeck.palabrasLindas.name
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        time.move(to: try morning(of: 13, in: calendar))
        for each in [engine, ficha] {
            try newCardInDeck("serendipia", deck: name, in: each)
        }
        time.advance(by: minutes(1))
        for each in [engine, ficha] {
            try newCardInDeck("Coliseo", deck: "Historia", in: each)
        }
        time.move(to: try morning(of: 14, in: calendar))
        let file = try await engine.readFichaDeck(.palabrasLindas, at: shipped)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([file.deck: .success(file)])
        window.choose(.fichaDeck(.palabrasLindas))

        window.askToAddFichaDeck()
        let asked = try #require(window.howFast)
        let added = try ficha.addFichaDeck(try await ficha.readFichaDeck(.palabrasLindas, at: shipped))
        let whereItIs = try Pace.allCases.map { try finish(of: name, at: $0, in: ficha) }

        #expect(file.cardCount == 40)
        #expect(added.added == 39)
        #expect(asked.line == .fichaDeck(cardCount: 39))
        #expect(asked.decksAhead == [])
        #expect(!asked.offersPutItFirst)
        #expect(asked.paces.map(\.finish) == whereItIs)
        #expect(try ficha.queue(.defaults).map(\.deck) == [name, "Historia"])
    }

    // How fast? asks for Pinturas, after its Add Deck…; meanwhile the app
    // reads Ficha's decks again, and Pinturas' file is gone, as from a copy
    // of the app damaged while it ran, so Start has no file to add.
    @Test(
        "Start in How fast? for one of Ficha's decks whose file the app no longer has adds nothing, keeps asking, and says the deck's file is missing, by its name past its folder",
        .bug(id: 458), .bug(id: 644))
    func startWithTheFichaDecksFileGone() async throws {
        let file = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        let gone = folder.appending(path: "\(FichaDeck.pinturas.fileName).ficha")
        let missing = try await #require(throws: EngineError.self) {
            try await self.engine.readFichaDeck(.pinturas, at: gone)
        }
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([.pinturas: .success(file)])
        window.choose(.fichaDeck(.pinturas))
        window.askToAddFichaDeck()
        window.offerFichaDecks([.pinturas: .failure(missing)])
        window.dismissFailure()

        window.startHowFast()

        #expect(window.howFast?.subject == .fichaDeck(.pinturas))
        #expect(window.failure?.action == .addFichaDeck(.pinturas))
        #expect(window.failure?.error == .fichaDeckMissing("Pinturas"))
        #expect(try engine.cards() == [])
    }

    // The Cards window shows Flores de florería, not added, when its
    // cards come into the engine, before the window reads them again, as
    // iCloud would bring them from another Mac where the user added it;
    // then Add Deck… asks How fast?, as the Welcome page's Next does.
    @Test(
        "How fast? for one of Ficha's decks whose cards are all the user's already says they have all of them, with the count of its file's cards, never 0 cards",
        .bug(id: 641))
    func howFastForAFichaDeckWhoseCardsAreAllTheUsers() async throws {
        let file = try await engine.readFichaDeck(
            .floresDeFloreria, at: try fichaDeckFileInTheRepo(of: .floresDeFloreria))
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks([file.deck: .success(file)])
        window.choose(.fichaDeck(.floresDeFloreria))
        try engine.addFichaDeck(file)

        window.askToAddFichaDeck()
        let asked = try #require(window.howFast)

        #expect(file.cardCount == 30)
        #expect(asked.subject == .fichaDeck(.floresDeFloreria))
        #expect(asked.line == .allYours(cardCount: 30))
    }

    // The user added Flores de Argentina, and Pinturas and Esculturas, all of
    // Arte argentino.
    @Test(
        "Ficha's Decks lists the decks not added by folder, in FichaDeck's order, each folder before its decks with the emoji of its first deck not added, and leaves out a folder with none left",
        .bug(id: 645))
    func fichasDecksByFolder() async throws {
        let files = try await fichaDeckFilesInTheRepo()
        for deck in [FichaDeck.floresDeArgentina, .pinturas, .esculturas] {
            try engine.addFichaDeck(try #require(files[deck]))
        }

        let window = openWindow(offering: files)
        let folders = window.fichaFolders
        let items = window.sidebarSections.filter { $0.id == .fichaDecks }.flatMap(\.items)
        let emoji = folders.map(\.emoji)

        #expect(
            folders.map(\.outline) == [
                "Flores: Flores de florería, Flores del mundo", "Palabras: Palabras lindas, Lunfardo, Originarias",
            ])
        #expect(emoji == [files[.floresDeFloreria]?.emoji, files[.palabrasLindas]?.emoji])
        #expect(
            items == [
                .fichaFolder("Flores"), .fichaDeck(.floresDeFloreria), .fichaDeck(.floresDelMundo),
                .fichaFolder("Palabras"), .fichaDeck(.palabrasLindas), .fichaDeck(.lunfardo), .fichaDeck(.originarias),
            ])
    }

    @Test(
        "closing one of Ficha's folders while one of its decks is chosen chooses the folder, and closing a folder of the user's by the same name leaves the choice as it was"
    )
    func closingOneOfFichasFoldersChoosesItInPlaceOfItsDeck() async throws {
        let files = try await fichaDeckFilesInTheRepo()
        try engine.addFichaDeck(try #require(files[.floresDeArgentina]))
        var window = openWindow(offering: files)
        window.choose(.fichaDeck(.floresDelMundo))

        window.setFolderOpen(false, "Flores")
        let yoursClosed = window.sidebarItem
        window.setFichaFolderOpen(false, "Flores")

        #expect(yoursClosed == .fichaDeck(.floresDelMundo))
        #expect(window.sidebarItem == .fichaFolder("Flores"))
    }

    // The user added Flores de Argentina, so Your Decks has a folder Flores,
    // and Ficha's Decks one too, with its two other decks.
    @Test(
        "each of Ficha's folders starts open in Ficha's Decks, and opens and closes apart from a folder of the user's by the same name in Your Decks",
        .bug(id: 645))
    func fichasFoldersOpenApartFromTheUsers() async throws {
        let files = try await fichaDeckFilesInTheRepo()
        try engine.addFichaDeck(try #require(files[.floresDeArgentina]))
        var window = openWindow(offering: files)
        let names = window.fichaFolders.map(\.name)
        let openAtFirst = names.map { window.isFichaFolderOpen($0) }

        window.setFichaFolderOpen(false, "Flores")
        let fichasClosedFicha = window.isFichaFolderOpen("Flores")
        let fichasClosedYours = window.isFolderOpen("Flores")
        window.setFichaFolderOpen(true, "Flores")
        window.setFolderOpen(false, "Flores")
        let yoursClosedFicha = window.isFichaFolderOpen("Flores")
        let yoursClosedYours = window.isFolderOpen("Flores")

        #expect(names == ["Flores", "Arte argentino", "Palabras"])
        #expect(openAtFirst == [true, true, true])
        #expect(!fichasClosedFicha)
        #expect(fichasClosedYours)
        #expect(yoursClosedFicha)
        #expect(!yoursClosedYours)
    }

    // The user added Pinturas, so Arte argentino has Esculturas alone left.
    @Test(
        "choosing one of Ficha's folders shows its decks not added and the cards they hold, with Add All… only while two or more of them are left, which asks How fast? for those",
        .bug(id: 645))
    func aFoldersAddAll() async throws {
        let files = try await fichaDeckFilesInTheRepo()
        try engine.addFichaDeck(try #require(files[.pinturas]))
        var window = openWindow(offering: files)

        window.choose(.fichaFolder("Flores"))
        let flores = window.shownFichaFolder
        window.askToAddFichaFolder()
        let asked = window.howFast?.subject
        window.cancelQuestion()
        let afterCancel = window.sidebarItem
        window.choose(.fichaFolder("Arte argentino"))
        let arte = window.shownFichaFolder
        window.askToAddFichaFolder()
        let askedForOne = window.question
        let floresDecks = flores?.decks.map(\.deck)
        let arteDecks = arte?.decks.map(\.deck)

        #expect(floresDecks == [.floresDeArgentina, .floresDeFloreria, .floresDelMundo])
        #expect(flores?.cardCount == 90)
        #expect(flores?.offersAddAll == true)
        #expect(asked == .fichaFolder(name: "Flores", decks: [.floresDeArgentina, .floresDeFloreria, .floresDelMundo]))
        #expect(afterCancel == .fichaFolder("Flores"))
        #expect(arteDecks == [.esculturas])
        #expect(arte?.offersAddAll == false)
        #expect(askedForOne == nil)
        #expect(try engine.cards().count == 50)
    }

    // The user has serendipia, new, in Lenguaje, a deck of their own, a
    // minute before; one of Palabras lindas' cards repeats it with another
    // back, so that card won't come in. Another Ficha with serendipia adds
    // the folder's three decks, in its order.
    @Test(
        "How fast? for one of Ficha's folders counts the cards that would come in from all its decks not added, leaving out those that repeat the user's, and each pace's finish date is that of the last of them in the queue, with Put it first offered while a deck with new cards is ahead",
        .bug(id: 645))
    func howFastForAFolder() async throws {
        let palabras: [FichaDeck] = [.palabrasLindas, .lunfardo, .originarias]
        let names = palabras.map(\.name)
        let files = try await fichaDeckFilesInTheRepo()
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        for each in [engine, ficha] {
            try newCardInDeck("serendipia", deck: "Lenguaje", in: each)
        }
        time.advance(by: minutes(1))
        var window = openWindow(offering: files)

        window.choose(.fichaFolder("Palabras"))
        window.askToAddFichaFolder()
        let asked = try #require(window.howFast)
        var comingIn = 0
        for deck in palabras {
            let file = try await ficha.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
            comingIn += try ficha.addFichaDeck(file).added
        }
        let last = try Pace.allCases.map { try finishOfTheLast(of: names, at: $0, in: ficha) }

        #expect(asked.subject == .fichaFolder(name: "Palabras", decks: palabras))
        #expect(asked.line == .fichaFolder(name: "Palabras", deckCount: 3, cardCount: comingIn))
        #expect(comingIn < 100)
        #expect(asked.decksAhead == ["Lenguaje"])
        #expect(asked.offersPutItFirst)
        #expect(!asked.putsFirst)
        #expect(asked.paces.map(\.finish) == last)
        #expect(last.allSatisfy { $0 != nil })
        #expect(try engine.cards().count == 1)
    }

    // Two decks' .ficha files, as a folder's decks come in one after another:
    // Viajes repeats Capitales' Roma, with another back, which Ficha's decks
    // don't do today. Another Ficha adds them one after another.
    @Test(
        "How fast? counts once a card two of a folder's decks hold, as adding them one after another brings it once",
        .bug(id: 645))
    func howFastCountsOnceACardTwoDecksHold() async throws {
        let capitales = folder.appending(path: "Capitales.ficha")
        let viajes = folder.appending(path: "Viajes.ficha")
        let capitalesText = """
            #separator:tab
            #html:false
            #columns:Front\tBack\tDeck
            París\tEn Francia.\tCapitales
            Roma\tEn Italia.\tCapitales

            """
        let viajesText = """
            #separator:tab
            #html:false
            #columns:Front\tBack\tDeck
            Roma\tLa ciudad eterna.\tViajes
            Lima\tEn Perú.\tViajes

            """
        try writeDeckFile(at: capitales, text: capitalesText)
        try writeDeckFile(at: viajes, text: viajesText)
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        var added = 0
        for file in [capitales, viajes] {
            added += try ficha.addDeck(try await ficha.readDeckFile(at: file)).added
        }
        let files = [try await engine.readDeckFile(at: capitales), try await engine.readDeckFile(at: viajes)]

        let counted = try engine.cardsForHowFast(adding: files)

        #expect(added == 3)
        #expect(counted.cardCount == added)
        #expect(try engine.cards().isEmpty)
    }

    // As above, serendipia is new in Lenguaje, a minute before. Another
    // Ficha adds the three decks, puts them first in the folder's order, the
    // last first, as `ficha deck queue <deck> --first` does for each, and
    // sets Faster as `ficha pace faster` does.
    @Test(
        "How fast?'s Start for one of Ficha's folders adds every deck not added, each into the folder, in the folder's order in the queue, with Put it first ticked before the user's other decks, and the sidebar then chooses the folder in Your Decks",
        .bug(id: 645))
    func startAddsTheFolderInItsOrder() async throws {
        let palabras: [FichaDeck] = [.palabrasLindas, .lunfardo, .originarias]
        let names = palabras.map(\.name)
        let files = try await fichaDeckFilesInTheRepo()
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        for each in [engine, ficha] {
            try newCardInDeck("serendipia", deck: "Lenguaje", in: each)
        }
        time.advance(by: minutes(1))
        var window = openWindow(offering: files)
        window.choose(.fichaFolder("Palabras"))
        window.askToAddFichaFolder()

        window.putHowFastFirst(true)
        let ticked = window.howFast
        window.chooseHowFastPace(.faster)
        window.startHowFast()
        for deck in palabras {
            try ficha.addFichaDeck(try await ficha.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck)))
        }
        for name in names.reversed() {
            try ficha.moveInQueue(deck: name, to: .first)
        }
        let first = try Pace.allCases.map { try finishOfTheLast(of: names, at: $0, in: ficha) }
        let old = try ficha.progressSettings()
        var faster = old
        faster.newCardsPerDay = Pace.faster.newCardsPerDay
        try ficha.saveProgressSettings(faster, changedFrom: old)
        let folders = try engine.decks().filter { names.contains($0.name) }.map(\.folder)

        #expect(ticked?.putsFirst == true)
        #expect(ticked?.paces.map(\.finish) == first)
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(folders == ["Palabras", "Palabras", "Palabras"])
        #expect(try engine.queue(.defaults).map(\.deck) == names + ["Lenguaje"])
        #expect(try engine.queue(.defaults) == ficha.queue(.defaults))
        #expect(try engine.progressSettings() == ficha.progressSettings())
        #expect(window.sidebarItem == .cards(.folder("Palabras")))
        #expect(window.fichaFolders.allSatisfy { $0.name != "Palabras" })
    }

    // As above, serendipia is new in Lenguaje, a minute before. The folder's
    // three decks come in at one time, which alone would queue them by name:
    // Lunfardo, Originarias, Palabras lindas.
    @Test(
        "How fast?'s Start for one of Ficha's folders with Put it first unticked puts its decks after the user's other decks, in the folder's order, not by name",
        .bug(id: 645))
    func startWithoutPutItFirstKeepsTheFoldersOrder() async throws {
        let palabras: [FichaDeck] = [.palabrasLindas, .lunfardo, .originarias]
        let names = palabras.map(\.name)
        let files = try await fichaDeckFilesInTheRepo()
        try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        time.advance(by: minutes(1))
        var window = openWindow(offering: files)
        window.choose(.fichaFolder("Palabras"))
        window.askToAddFichaFolder()

        window.startHowFast()
        let folders = try engine.decks().filter { names.contains($0.name) }.map(\.folder)

        #expect(names.sorted() != names)
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(folders == ["Palabras", "Palabras", "Palabras"])
        #expect(try engine.queue(.defaults).map(\.deck) == ["Lenguaje"] + names)
        #expect(window.sidebarItem == .cards(.folder("Palabras")))
    }

    // As above. Originarias' file goes missing once Add All… asked, as from a
    // damaged copy of the app, so Start stops there, with Palabras lindas and
    // Lunfardo in, which came in at one time, and so by name. Once the file
    // is back and Lucas closed what failed, Start again brings Originarias.
    // Another Ficha with serendipia adds the three decks once each.
    @Test(
        "How fast?'s Start for one of Ficha's folders that stops at a deck that can't come in keeps those that came in and goes on asking, saying why, and Start again adds the rest, nothing twice, and puts every deck of the folder in its order",
        .bug(id: 645))
    func startAgainAfterAFolderStoppedKeepsItsOrder() async throws {
        let palabras: [FichaDeck] = [.palabrasLindas, .lunfardo, .originarias]
        let names = palabras.map(\.name)
        let files = try await fichaDeckFilesInTheRepo()
        let offered = files.mapValues { Result<FichaDeckFile, EngineError>.success($0) }
        var damaged = offered
        damaged[.originarias] = nil
        let ficha = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        for each in [engine, ficha] {
            try newCardInDeck("serendipia", deck: "Lenguaje", in: each)
        }
        time.advance(by: minutes(1))
        var window = openWindow(offering: files)
        window.choose(.fichaFolder("Palabras"))
        window.askToAddFichaFolder()
        window.offerFichaDecks(damaged)

        window.startHowFast()
        let stopped = window.howFast?.subject
        let failed = window.failure?.action
        let cameIn = try Set(engine.decks().map(\.name)).intersection(names)
        window.dismissFailure()
        window.offerFichaDecks(offered)
        window.startHowFast()
        for deck in palabras {
            try ficha.addFichaDeck(try await ficha.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck)))
        }

        #expect(stopped == .fichaFolder(name: "Palabras", decks: palabras))
        #expect(failed == .addFichaDeck(.originarias))
        #expect(cameIn == [FichaDeck.palabrasLindas.name, FichaDeck.lunfardo.name])
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.cards().count == ficha.cards().count)
        #expect(try engine.queue(.defaults).map(\.deck) == ["Lenguaje"] + names)
        #expect(window.sidebarItem == .cards(.folder("Palabras")))
    }

    // As iCloud would bring them from another Mac: Flores' three decks come
    // into the engine while the window shows the folder, before the window
    // reads the cards again.
    @Test(
        "one of Ficha's folders the sidebar chose leaves Ficha's Decks once its decks came in meanwhile, and the sidebar then chooses the folder in Your Decks",
        .bug(id: 645))
    func aChosenFolderWhoseDecksCameInMeanwhile() async throws {
        let files = try await fichaDeckFilesInTheRepo()
        var window = openWindow(offering: files)
        window.choose(.fichaFolder("Flores"))
        for deck in [FichaDeck.floresDeArgentina, .floresDeFloreria, .floresDelMundo] {
            try engine.addFichaDeck(try #require(files[deck]))
        }

        window.read(with: scheduler)

        #expect(window.sidebarItem == .cards(.folder("Flores")))
        #expect(window.fichaFolders.allSatisfy { $0.name != "Flores" })
    }

    // As for one of Ficha's decks (#641): the window shows Flores, not
    // added, when its three decks' cards come into the engine, before the
    // window reads them again, as iCloud would bring them from another Mac.
    @Test(
        "How fast? for one of Ficha's folders whose cards are all the user's already says they have all of them, with the count of its decks' cards, never 0 cards, and its Start adds the decks, bringing no card, and the sidebar then chooses the folder in Your Decks",
        .bug(id: 645))
    func howFastForAFolderWhoseCardsAreAllTheUsers() async throws {
        let flores: [FichaDeck] = [.floresDeArgentina, .floresDeFloreria, .floresDelMundo]
        let files = try await fichaDeckFilesInTheRepo()
        var window = openWindow(offering: files)
        window.choose(.fichaFolder("Flores"))
        for deck in flores {
            try engine.addFichaDeck(try #require(files[deck]))
        }

        window.askToAddFichaFolder()
        let asked = try #require(window.howFast)
        let cards = try engine.cards().count
        window.startHowFast()

        #expect(asked.subject == .fichaFolder(name: "Flores", decks: flores))
        #expect(asked.line == .allYours(cardCount: 90))
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.cards().count == cards)
        #expect(window.sidebarItem == .cards(.folder("Flores")))
        #expect(window.fichaFolders.allSatisfy { $0.name != "Flores" })
    }

    @Test(
        "App/FichaDecks holds the eight decks' files, each read with no line left out, with its emoji and its description, and FichaDeck lists them by folder: Flores, Arte argentino, Palabras",
        .bug(id: 644))
    func eightDecksByFolder() async throws {
        let decks = RepoText.repo.appending(path: "App/FichaDecks", directoryHint: .isDirectory)
        let names = try FileManager.default.contentsOfDirectory(atPath: decks.path(percentEncoded: false))
            .filter { $0.hasSuffix(".ficha") }.sorted()
        var leftOut: [String] = []
        var undescribed: [FichaDeck] = []
        for deck in FichaDeck.allCases {
            let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
            leftOut += file.file.leftOut.map { "\(deck.fileName): \($0)" }
            if file.emoji == nil || (file.description ?? "").isEmpty {
                undescribed.append(deck)
            }
        }

        #expect(names == FichaDeck.allCases.map { "\($0.fileName).ficha" }.sorted())
        #expect(leftOut == [])
        #expect(undescribed == [])
        #expect(
            FichaDeck.allCases.map { "\($0.folder) › \($0.shownName)" } == [
                "Flores › Flores de Argentina", "Flores › Flores de florería", "Flores › Flores del mundo",
                "Arte argentino › Pinturas", "Arte argentino › Esculturas",
                "Palabras › Palabras lindas", "Palabras › Lunfardo", "Palabras › Originarias",
            ])
    }

    // The user has no folder yet: a deck of their own, Lenguaje, with a card.
    @Test(
        "each of Ficha's decks' cards name its whole name with its folder, so adding it brings it into its folder, made when the user has none by that name, and its tile and its head show its name past the folder",
        .bug(id: 644), arguments: FichaDeck.allCases)
    func eachDeckComesIntoItsFolder(deck: FichaDeck) async throws {
        try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
        let foldersBefore = try engine.decks().compactMap(\.folder)
        let preview = FichaDeckPreview(file)

        try engine.addFichaDeck(file)
        let added = try #require(try engine.decks().first { $0.name == deck.name })

        #expect(deck.name == "\(deck.folder)::\(deck.shownName)")
        #expect(file.preview.cards.allSatisfy { $0.deck == deck.name })
        #expect(foldersBefore == [])
        #expect(added.folder == deck.folder)
        #expect(added.titleInFolder == deck.shownName)
        #expect(preview.title == [file.emoji, deck.shownName].compactMap(\.self).joined(separator: " "))
    }

    @Test("Flores de Argentina holds 30 cards, and its first is the ceibo, Erythrina crista-galli", .bug(id: 644))
    func theCeiboComesFirst() async throws {
        let file = try await engine.readFichaDeck(
            .floresDeArgentina, at: try fichaDeckFileInTheRepo(of: .floresDeArgentina))
        let first = try #require(file.preview.cards.first?.content)

        #expect(file.cardCount == 30)
        #expect(first.back.components(separatedBy: "\n").prefix(2) == ["Ceibo", "Erythrina crista-galli"])
    }

    // A picture card's back: its name, in bold at Title; a flower's scientific
    // name, in italics, in green, at Body; the lines that go with it, plain at
    // Body; and its credit, in Small italics, gray. A word card's front: the
    // word, in Serif at Title; its back what it means, plain at Body, then
    // where it comes from in italics. Each side's formatting reads as its
    // text.
    @Test(
        "every card with a picture has its deck's question as its front's text, in Small and gray, and a back in ADR 0054's order, with its formatting, its middle lines plain but a flower's scientific name, and every word card its word in Serif at Title, what it means plain, and where it comes from in italics",
        .bug(id: 644), arguments: FichaDeck.allCases)
    func everyCardHasItsQuestionAndItsFormattedBack(deck: FichaDeck) async throws {
        let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
        let cards = file.preview.cards.map(\.content)
        let isFlower = [FichaDeck.floresDeArgentina, .floresDeFloreria, .floresDelMundo].contains(deck)
        let question: String? =
            switch deck {
            case .floresDeArgentina, .floresDeFloreria, .floresDelMundo: "¿Qué flor es?"
            case .pinturas: "¿Qué cuadro es?"
            case .esculturas: "¿Qué escultura es?"
            case .palabrasLindas, .lunfardo, .originarias: nil
            }
        // A line with no mark: Body, in the system's font and the text's
        // own color.
        let plain = Formatting.Marks()
        var wrong: [String] = []

        for card in cards {
            let front = lineMarks(card.frontHTML)
            let back = lineMarks(card.backHTML)
            let frontReads = card.frontHTML.map { Formatting(html: $0).plainText } == card.front
            let backReads = card.backHTML.map { Formatting(html: $0).plainText } == card.back
            if let question {
                let frontIsQuestion =
                    card.front == question && card.frontImage != nil && front.count == 1
                    && front.first.map { $0.size == .small && isGray($0.color) && !$0.isBold } == true
                let scientificName = Formatting.Marks(isItalic: true, color: back.dropFirst().first?.color)
                let backIsInOrder =
                    back.count == 4 && back[0].isBold && back[0].size == .title
                    && (isFlower ? back[1] == scientificName && isGreen(back[1].color) : back[1] == plain)
                    && back[2] == plain
                    && back[3].isItalic && back[3].size == .small && isGray(back[3].color)
                if !frontIsQuestion || !backIsInOrder || !frontReads || !backReads {
                    wrong.append(card.back.components(separatedBy: "\n").first ?? card.back)
                }
            } else {
                let frontIsWord =
                    front.count == 1 && front.first.map { $0.font == .serif && $0.size == .title } == true
                let backIsInOrder = back.count == 2 && back[0] == plain && back[1].isItalic
                if !frontIsWord || !backIsInOrder || !frontReads || !backReads {
                    wrong.append(card.front)
                }
            }
        }

        #expect(cards.count == fichaDeckSizes[deck])
        #expect(wrong == [])
    }

    @Test(
        "every image of the decks of flowers, Pinturas and Esculturas is 4:3, within a hundredth, at most 1200 px wide, with no location in its metadata",
        .bug(id: 644))
    func everyImageIsFourByThree() async throws {
        var wrong: [String] = []
        var count = 0
        for deck in FichaDeck.allCases where fichaDeckPictures[deck] != 0 {
            let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
            for (name, image) in file.preview.images {
                count += 1
                let properties =
                    CGImageSourceCreateWithData(image.data as CFData, nil)
                    .flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) } as? [CFString: Any] ?? [:]
                let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
                let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
                let isFourByThree = height > 0 && abs(Double(width) / Double(height) - 4.0 / 3.0) <= 0.01
                if !isFourByThree || width > 1200 || properties[kCGImagePropertyGPSDictionary] != nil {
                    wrong.append("\(deck.fileName) \(name.rawValue): \(width)×\(height)")
                }
            }
        }

        #expect(count == fichaDeckPictures.values.reduce(0, +))
        #expect(wrong == [])
    }

    // The user added Arte argentino, the first edition of Pinturas, with its
    // paintings alone on their fronts and their backs as plain text, and
    // reviewed its first card. The second edition's fronts carry its
    // question, so none of its cards repeats one of theirs.
    @Test(
        "a user who added Arte argentino, the first edition of Pinturas, keeps it as it is, and the second edition's Pinturas, whose fronts changed, is offered as not added, and comes in whole beside it",
        .bug(id: 644))
    func aFirstEditionDeckWhoseFrontsChangedStaysAsItIs() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .pinturas)
        try await engine.addDeck(at: try await firstEdition(of: shipped, as: "Arte argentino"))
        try engine.meet(try #require(try engine.cards().first))
        let before = try engine.cards()
        let file = try await engine.readFichaDeck(.pinturas, at: shipped)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        window.offerFichaDecks([.pinturas: .success(file)])
        let offered = window.offeredFichaDecks
        let isAdded = try engine.hasAdded(file)
        let added = try engine.addFichaDeck(file)

        #expect(before.count == 50)
        #expect(before.allSatisfy { $0.deck == "Arte argentino" && $0.front.isEmpty })
        #expect(offered == [.pinturas])
        #expect(!isAdded)
        #expect(added.added == 50)
        #expect(try engine.cards().filter { $0.deck == "Arte argentino" } == before)
        #expect(try engine.cards().count { $0.deck == FichaDeck.pinturas.name } == 50)
    }

    // The user added Palabras lindas' first edition, out of any folder, with
    // its words and their backs as plain text, and reviewed its first card.
    // The second edition keeps its words and their backs, and adds their
    // formatting beside them, so each of its cards repeats one of theirs, and
    // the deck counts as added: Lucas starts his cards over rather than keep
    // the first edition (#644).
    @Test(
        "a user who added the first edition of Palabras lindas, whose words and backs the second edition keeps, has the second edition counted as added: the Cards window doesn't offer it, and adding it brings none of its cards",
        .bug(id: 644))
    func theFirstEditionOfPalabrasLindasCountsAsAdded() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .palabrasLindas)
        try await engine.addDeck(at: try await firstEdition(of: shipped, as: "Palabras lindas"))
        try engine.meet(try #require(try engine.cards().first))
        let before = try engine.cards()
        let file = try await engine.readFichaDeck(.palabrasLindas, at: shipped)
        let lunfardo = try await engine.readFichaDeck(.lunfardo, at: try fichaDeckFileInTheRepo(of: .lunfardo))
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        window.offerFichaDecks([.palabrasLindas: .success(file), .lunfardo: .success(lunfardo)])
        let offered = window.offeredFichaDecks
        let isAdded = try engine.hasAdded(file)
        let added = try engine.addFichaDeck(file)

        #expect(before.count == 40)
        #expect(before.allSatisfy { $0.deck == "Palabras lindas" && $0.frontHTML == nil && $0.backHTML == nil })
        #expect(offered == [.lunfardo])
        #expect(isAdded)
        #expect(added.added == 0)
        #expect(try engine.cards() == before)
    }

    /// Ficha's eight decks, read from the repo's `App/FichaDecks/` by the
    /// test's engine, as the app reads them from its bundle.
    private func fichaDeckFilesInTheRepo() async throws -> [FichaDeck: FichaDeckFile] {
        var files: [FichaDeck: FichaDeckFile] = [:]
        for deck in FichaDeck.allCases {
            files[deck] = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
        }
        return files
    }

    /// The Cards window as it opens, with the cards read, offering `files`,
    /// Ficha's decks, as the app gives them.
    private func openWindow(offering files: [FichaDeck: FichaDeckFile]) -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.offerFichaDecks(files.mapValues { Result<FichaDeckFile, EngineError>.success($0) })
        return window
    }

    /// When the new cards of the last of `decks` in `engine`'s queue are all
    /// met at `pace`, now, with Ficha's other settings, as `ficha queue`
    /// says it: nil while none of them is in the queue.
    private func finishOfTheLast(of decks: [String], at pace: Pace, in engine: Engine) throws -> FinishDate? {
        var paced = ReviewSettings.defaults
        paced.newCardsPerDay = pace.newCardsPerDay
        return try engine.queue(paced).last { decks.contains($0.deck) }?.finish
    }

    /// When the new cards of `deck` in `engine`'s queue are all met at
    /// `pace`, now, with Ficha's other settings, as `ficha queue` says it:
    /// nil while the deck isn't in the queue.
    private func finish(of deck: String, at pace: Pace, in engine: Engine) throws -> FinishDate? {
        var paced = ReviewSettings.defaults
        paced.newCardsPerDay = pace.newCardsPerDay
        return try engine.queue(paced).first { $0.deck == deck }?.finish
    }

    /// The cards of `file`, as Open Deck… brings any deck's `.ficha` into a
    /// Ficha of their own.
    private func cardsAsTheImportBringsThem(from file: URL) async throws -> [Card] {
        let ficha = try Engine(location: .inMemory, time: time, calendar: calendar)
        try await ficha.addDeck(at: file)
        return try ficha.cards()
    }

    /// Adds Pinturas from `shipped` to a Ficha on the database in the
    /// folder `data`, as Add Deck… does, meets its first two cards, and
    /// reviews the first again once it's due; and returns its cards and the
    /// review log as they are then, once that Ficha is gone.
    private func addPinturas(from shipped: URL, in data: URL) async throws -> (cards: [Card], log: [ReviewLogEntry]) {
        let ficha = try Engine(location: .folder(data), time: time, ids: CountingIDSource(), calendar: calendar)
        let file = try await ficha.readFichaDeck(.pinturas, at: shipped)
        try ficha.addFichaDeck(file)
        let cards = try ficha.cards()
        try #require(cards.count == 50)
        try ficha.meet(cards[0])
        try ficha.meet(cards[1])
        try ficha.reviewWhenDue(cards[0], .good, movingForward: time)
        return (try ficha.cards(), try ficha.reviewLog())
    }

    /// A newer file of Pinturas than `shipped`, as an update of the app
    /// could bring: its cards, with the first one's back changed, and one
    /// card more, exported as Ficha exports a deck, from a Ficha of its own.
    private func newerPinturas(than shipped: URL) async throws -> URL {
        let ficha = try Engine(location: .inMemory, time: time, calendar: calendar)
        try await ficha.addDeck(at: shipped)
        let first = try #require(try ficha.cards().first)
        let changed = try card(
            first.type, front: first.front, back: first.back + " Restaurada en 2027.", source: first.source,
            frontImage: first.frontImage, backImage: first.backImage)
        try ficha.edit(first.id, with: changed)
        let more = try card(nil, front: "Una pintura más", back: "De alguien.")
        try ficha.create(more, deck: FichaDeck.pinturas.name)
        let newer = folder.appending(path: "Newer", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: newer, withIntermediateDirectories: true)
        let file = newer.appending(path: "\(FichaDeck.pinturas.fileName).ficha")
        try ficha.export(.deck(FichaDeck.pinturas.name), to: file)
        return file
    }

    /// A first edition of the one of Ficha's decks `shipped` holds, as the
    /// app brought it before ADR 0054: the deck `name`, out of any folder,
    /// its sides as plain text, with no formatting, and a picture card's
    /// front its picture alone, with no question, made from `shipped`'s
    /// cards in a Ficha of its own and exported as Ficha exports a deck.
    private func firstEdition(of shipped: URL, as name: String) async throws -> URL {
        let ficha = try Engine(location: .inMemory, time: time, calendar: calendar)
        try await ficha.addDeck(at: shipped)
        for old in try ficha.cards() {
            let content = try card(
                old.type, front: old.frontImage == nil ? old.front : "", back: old.back, source: old.source,
                frontImage: old.frontImage)
            try ficha.edit(old.id, with: content, deck: name)
        }
        let file = folder.appending(path: "\(name).ficha")
        try ficha.export(.deck(name), to: file)
        return file
    }
}

/// How many cards each of Ficha's decks holds (ADR 0054): thirty to a new
/// deck but Esculturas, whose sculptures the copyright's rule limits, and
/// the first edition's forty words and fifty paintings.
let fichaDeckSizes: [FichaDeck: Int] = [
    .floresDeArgentina: 30, .floresDeFloreria: 30, .floresDelMundo: 30, .pinturas: 50, .esculturas: 14,
    .palabrasLindas: 40, .lunfardo: 30, .originarias: 30,
]

/// How many of each deck's cards have a picture: all of a deck of flowers,
/// Pinturas and Esculturas, none of a deck of words.
let fichaDeckPictures: [FichaDeck: Int] = fichaDeckSizes.reduce(into: [:]) { pictures, size in
    pictures[size.key] = [.palabrasLindas, .lunfardo, .originarias].contains(size.key) ? 0 : size.value
}

/// Whether `line` credits a picture as Ficha's decks do: "Imagen: <author> ·
/// <license> · Wikimedia Commons", three parts joined by " · ", with an
/// author, and a license `isLicense(_:)` takes.
private func isCredit(_ line: String) -> Bool {
    let parts = line.components(separatedBy: " · ")
    guard parts.count == 3, parts[0].hasPrefix("Imagen: "), parts[2] == "Wikimedia Commons" else {
        return false
    }
    let author = parts[0].dropFirst("Imagen: ".count)
    return !author.trimmingCharacters(in: .whitespaces).isEmpty && isLicense(parts[1])
}

/// Whether `license` is one a picture of Ficha's decks may have: "Dominio
/// público", "CC0", or "CC BY" or "CC BY-SA" with its version, such as "CC
/// BY-SA 4.0" or "CC BY 2.0".
private func isLicense(_ license: String) -> Bool {
    if license == "Dominio público" || license == "CC0" {
        return true
    }
    for kind in ["CC BY ", "CC BY-SA "] where license.hasPrefix(kind) {
        let version = license.dropFirst(kind.count).split(separator: ".", omittingEmptySubsequences: false)
        return version.count == 2
            && version.allSatisfy { !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }
    }
    return false
}

/// The marks of each line of the side `html` holds, a line's runs all with
/// the same marks, as Ficha's decks write them, which the line's first run
/// with text gives: none for a side with no HTML.
private func lineMarks(_ html: String?) -> [Formatting.Marks] {
    guard let html else { return [] }
    var lines: [Formatting.Marks?] = [nil]
    for block in Formatting(html: html).blocks {
        guard case .paragraph(let runs) = block else { continue }
        for run in runs {
            for (index, piece) in run.text.components(separatedBy: "\n").enumerated() {
                if index > 0 {
                    lines.append(nil)
                }
                if !piece.isEmpty, lines[lines.count - 1] == nil {
                    lines[lines.count - 1] = run.marks
                }
            }
        }
    }
    return lines.map { $0 ?? Formatting.Marks() }
}

/// Whether `color` is a gray: its three channels within 8 of one another.
private func isGray(_ color: Formatting.Color?) -> Bool {
    guard let color else { return false }
    let channels = [Int(color.red), Int(color.green), Int(color.blue)]
    return (channels.max() ?? 0) - (channels.min() ?? 0) <= 8
}

/// Whether `color` is a green: its green channel above its red and its blue.
private func isGreen(_ color: Formatting.Color?) -> Bool {
    guard let color else { return false }
    return color.green > color.red && color.green > color.blue
}

/// The file of `deck`, one of Ficha's decks, in the repo's `App/FichaDecks/`,
/// five folders up from this file, which the app bundles: the test fails
/// while it isn't there.
func fichaDeckFileInTheRepo(of deck: FichaDeck) throws -> URL {
    let file = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "App/FichaDecks/\(deck.fileName).ficha")
    try #require(
        FileManager.default.fileExists(atPath: file.path(percentEncoded: false)),
        "App/FichaDecks/\(deck.fileName).ficha isn't in the repo: add the file of \(deck.shownName).")
    return file
}

extension CardsWindowState {
    /// The decks of Ficha's the sidebar's Ficha's Decks section lists, in its
    /// order: none while it lists none.
    fileprivate var offeredFichaDecks: [FichaDeck] {
        sidebarSections.filter { $0.id == .fichaDecks }.flatMap(\.items).compactMap { item -> FichaDeck? in
            guard case .fichaDeck(let deck) = item else { return nil }
            return deck
        }
    }
}

extension CardsWindowState.FichaFolder {
    /// The folder in a line: its name, then its decks' names past it, in
    /// its order.
    fileprivate var outline: String {
        "\(name): " + decks.map(\.deck.shownName).joined(separator: ", ")
    }
}
