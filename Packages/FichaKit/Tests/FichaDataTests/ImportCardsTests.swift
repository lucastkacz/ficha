import FichaCore
import Foundation
import GRDB
import Testing

// For queuePlaces, the order of the queue new cards come from, which a
// test reads before and after an import.
@testable import FichaData

/// Tests on Import Cards… (#674, ADR 0058): a deck's menu, and the place of a
/// deck with no cards, open a sheet that takes a text file or pasted text, sees
/// its cards as cards, with First row is titles and Swap, and brings them into
/// that deck. They start at 9 in the morning in Buenos Aires, with an engine
/// in memory, and files in a folder of the test's own.
final class ImportCardsTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler
    /// A folder of the test's own, for the files the sheet reads.
    let folder = URL.temporaryDirectory.appending(
        path: "ImportCardsTests-\(UUID().uuidString)",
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

    /// A card with `front` and `back`, nothing else.
    private func content(_ front: String, _ back: String) throws -> CardContent {
        try #require(CardContent(type: nil, front: front, back: back, tags: [], source: nil))
    }

    /// The Cards window of `engine` on `deck`, its cards read, with Import
    /// Cards… open on it.
    private func sheet(on deck: String, of engine: Engine? = nil) -> CardsWindowState {
        var window = (engine ?? self.engine).openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.choose(.cards(.deck(deck)))
        window.askToImportCards(intoDeck: deck)
        return window
    }

    /// Gives the sheet of `window` `text`: as a file the test writes, named
    /// `fileName`, holding `data`, or else as pasted text, once read.
    private func give(
        _ window: inout CardsWindowState, _ text: String, asFile fileName: String? = nil, data: Data? = nil
    ) async throws {
        let work: CardsTextWork?
        if let fileName {
            let file = folder.appending(path: fileName)
            try (data ?? Data(text.utf8)).write(to: file)
            work = window.readCardsFile(file)
        } else {
            work = window.readPastedCards(text)
        }
        let started = try #require(work)
        window.finishCardsText(await started.run())
    }

    /// The fronts the sheet's tiles show, in their order.
    private func fronts(in window: CardsWindowState) -> [String] {
        window.importSheet?.preview?.tiles.map(\.front) ?? []
    }

    @Test(
        "the engine reads a text file's data, and pasted text, into a preview for the deck the sheet opened on, and brings its cards into that deck alone, in the file's order, whatever deck a line names",
        .bug(id: 674),
        arguments: [true, false])
    func cardsComeIntoTheSheetsDeckAlone(fromFile: Bool) async throws {
        try engine.create(try content("hello", "hola"), deck: "Idiomas::Inglés")
        var window = sheet(on: "Idiomas::Inglés")
        let text = """
            #separator:tab
            #columns:Front\tBack\tDeck
            apple\tmanzana\tFrutas
            dog\tperro\t
            cat\tgato\tOtros::Animales

            """

        try await give(&window, text, asFile: fromFile ? "palabras.csv" : nil)
        let preview = try #require(window.importSheet?.preview)
        let imported = window.importChosenCards()

        #expect(preview.source == (fromFile ? .file("palabras.csv") : .pasted))
        #expect(preview.tiles.map(\.front) == ["apple", "dog", "cat"])
        #expect(preview.finish != nil)
        #expect(imported)
        #expect(window.importSheet == nil)
        #expect(window.sidebarItem == .cards(.deck("Idiomas::Inglés")))
        let cards = try engine.cards().sorted { $0.id < $1.id }
        #expect(cards.map(\.front) == ["hello", "apple", "dog", "cat"])
        #expect(cards.allSatisfy { $0.deck == "Idiomas::Inglés" && $0.decks == ["Idiomas::Inglés"] })
        #expect(try engine.decks().map(\.name).sorted() == ["Idiomas::Inglés"])
    }

    @Test(
        "a file that isn't UTF-8, an empty one, and one with no line of two columns each say what to do, and change nothing",
        .bug(id: 674),
        arguments: [
            (Data([0x63, 0x61, 0x66, 0xE9, 0x3B, 0x62, 0x65, 0x62, 0x69, 0x64, 0x61, 0x0A]), CardsTextProblem.notUTF8),
            (Data(), .empty), (Data("\n  \n".utf8), .empty), (Data("solo\notra línea\n".utf8), .noTwoColumns),
        ])
    func unreadableFilesSayWhatToDo(data: Data, problem: CardsTextProblem) async throws {
        try engine.create(try content("hello", "hola"), deck: "Inglés")
        let before = try engine.cards()
        var window = sheet(on: "Inglés")

        try await give(&window, "", asFile: "palabras.csv", data: data)

        let sheet = try #require(window.importSheet)
        #expect(sheet.problem == .unreadableCardsFile("palabras.csv", problem))
        #expect(sheet.preview == nil)
        let message = String(localized: try #require(sheet.problem).message)
        let whatToDo = problem == .notUTF8 ? "UTF-8" : "comma"
        #expect(message.contains(whatToDo))
        let imported = window.importChosenCards()
        #expect(!imported)
        #expect(try engine.cards() == before)
    }

    @Test(
        "pasted text that's empty, or has no line of two columns, says what to do, and changes nothing",
        .bug(id: 674),
        arguments: [("", PastedCardsProblem.empty), ("solo una cosa", .noTwoColumns)])
    func unreadablePastedTextSaysWhatToDo(text: String, problem: PastedCardsProblem) async throws {
        try engine.create(try content("hello", "hola"))
        let before = try engine.cards()
        var window = sheet(on: Deck.defaultName)

        try await give(&window, text)

        #expect(window.importSheet?.problem == .unreadablePastedCards(problem))
        let imported = window.importChosenCards()
        #expect(!imported)
        #expect(try engine.cards() == before)
    }

    @Test(
        "the sheet gives the first two columns as front and back, leaves the first row out when it's guessed or set to titles, and swaps the sides, each redrawing the cards and the counts",
        .bug(id: 674))
    func theSwitchesRedrawTheCards() async throws {
        try engine.create(try content("hello", "hola"), deck: "Inglés")
        var window = sheet(on: "Inglés")

        try await give(&window, "Palabra,Significado,Notas\nhola,hello,saludo,extra\nperro,dog,animal\n")
        let guessed = try #require(window.importSheet)
        window.setFirstRowIsTitles(false)
        let withTitles = try #require(window.importSheet)
        window.setFirstRowIsTitles(true)
        window.setImportSwapped(true)
        let swapped = try #require(window.importSheet)
        let imported = window.importChosenCards()

        #expect(guessed.firstRowIsTitles)
        #expect(guessed.preview?.tiles.map(\.front) == ["hola", "perro"])
        #expect(guessed.preview?.cardCount == 2)
        #expect(guessed.preview?.newCount == 2)
        #expect(!withTitles.firstRowIsTitles)
        #expect(withTitles.preview?.tiles.map(\.front) == ["Palabra", "hola", "perro"])
        #expect(withTitles.preview?.cardCount == 3)
        #expect(swapped.isSwapped)
        #expect(swapped.preview?.tiles.map(\.front) == ["hello", "dog"])
        #expect(swapped.preview?.yoursCount == 1)
        #expect(swapped.preview?.newCount == 1)
        #expect(imported)
        let dog = try #require(try engine.cards().first { $0.front == "dog" })
        #expect(dog.back == "perro")
        #expect(dog.tags == [])
        #expect(dog.source == nil)
        #expect(dog.type == nil)
    }

    @Test(
        "the counts say how many cards are new, how many are already the user's, and which lines are left out with why; a second import of the same text brings none, and its button is off",
        .bug(id: 674))
    func theCountsAndASecondImport() async throws {
        try engine.create(try content("hola", "hello"), deck: "Inglés")
        let text = "hola;hello\nperro;dog\ngato\n;vacío\n"
        var window = sheet(on: "Inglés")

        try await give(&window, text)
        let first = try #require(window.importSheet?.preview)
        _ = window.importChosenCards()
        window.askToImportCards(intoDeck: "Inglés")
        try await give(&window, text)
        let second = try #require(window.importSheet?.preview)
        let importedAgain = window.importChosenCards()

        #expect(first.tiles.map(\.front) == ["hola", "perro"])
        #expect(first.yours == [0])
        #expect((first.cardCount, first.newCount, first.yoursCount) == (2, 1, 1))
        #expect(
            first.leftOut == [
                LeftOutLine(line: 3, reason: .oneColumn), LeftOutLine(line: 4, reason: .blankFront),
            ])
        #expect(first.canImport)
        #expect((second.newCount, second.yoursCount) == (0, 2))
        #expect(!second.canImport)
        #expect(!importedAgain)
        #expect(window.importSheet != nil)
        #expect(try engine.cards().count == 2)
    }

    @Test(
        "importing asks no How fast?, leaves the queue as it was, and saves a copy before an import",
        .bug(id: 674))
    func importingAsksNothingAndKeepsTheQueue() async throws {
        let engine = try Engine(
            location: .folder(folder.appending(path: "Ficha", directoryHint: .isDirectory)), time: time,
            ids: CountingIDSource(), calendar: calendar)
        try engine.create(try content("hello", "hola"), deck: "Inglés")
        try engine.create(try content("bonjour", "hola"), deck: "Francés")
        let placesBefore = try engine.read { db in try queuePlaces(in: db) }
        var window = sheet(on: "Francés", of: engine)

        try await give(&window, "chat,gato\nchien,perro\n")
        let imported = window.importChosenCards()
        #expect(imported)

        #expect(window.howFast == nil)
        #expect(window.question == nil)
        #expect(try engine.read { db in try queuePlaces(in: db) } == placesBefore)
        #expect(try engine.copies().contains { $0.kind == .beforeImport })
        #expect(try engine.cards().filter { $0.deck == "Francés" }.count == 3)
    }

    @Test(
        "the Cards window offers Import Cards… for a deck the user has, an empty one too, and not for one of Ficha's decks not added or a folder",
        .bug(id: 674))
    func importCardsIsOfferedForTheUsersDecks() throws {
        try engine.create(try content("hello", "hola"), deck: "Idiomas::Inglés")
        try engine.create(try content("thanks", "gracias"))
        _ = try engine.makeDeck(named: "Vacío")
        _ = try engine.makeDeck(named: "Carpeta::Nuevo")
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        window.choose(.cards(.deck("Idiomas::Inglés")))
        let onDeck = window.chosenDeckMenu?.items.contains(.importCards)
        let inPlaceOnDeck = window.offersImportCardsInPlace
        window.choose(.cards(.deck(Deck.defaultName)))
        let onDefault = window.menu(forDeck: Deck.defaultName)?.items.contains(.importCards)
        window.choose(.cards(.deck("Vacío")))
        let onEmpty = window.chosenDeckMenu?.items.contains(.importCards)
        let inPlaceOnEmpty = window.offersImportCardsInPlace
        window.choose(.cards(.folder("Carpeta")))
        let onFolder = window.chosenDeckMenu
        let inPlaceOnFolder = window.offersImportCardsInPlace
        window.askToImportCards(intoDeck: FichaDeck.pinturas.name)
        let onFichaDeck = window.importSheet

        #expect(onDeck == true)
        #expect(!inPlaceOnDeck)
        #expect(onDefault == true)
        #expect(onEmpty == true)
        #expect(inPlaceOnEmpty)
        #expect(onFolder == nil)
        #expect(window.offersNewCardInPlace)
        #expect(!inPlaceOnFolder)
        #expect(window.menu(forDeck: FichaDeck.pinturas.name) == nil)
        #expect(onFichaDeck == nil)
    }

    @Test(
        "a text whose headers Ficha can't follow, a file gone, and pasted rows from a spreadsheet, with tabs and no headers, each read as they say",
        .bug(id: 674))
    func headersAFileGoneAndSpreadsheetRows() async throws {
        try engine.create(try content("thanks", "gracias"))
        var window = sheet(on: Deck.defaultName)

        try await give(&window, "#separator:nope\nhola,hello\n")
        let pastedHeaders = window.importSheet?.problem
        try await give(&window, "#separator:nope\nhola,hello\n", asFile: "raro.csv")
        let fileHeaders = window.importSheet?.problem
        let gone = window.readCardsFile(folder.appending(path: "ninguno.csv"))
        let goneWork = try #require(gone)
        window.finishCardsText(await goneWork.run())
        let goneProblem = window.importSheet?.problem
        try await give(&window, "perro\tdog\ngato\tcat\n")
        let rows = try #require(window.importSheet)

        #expect(pastedHeaders == .unreadablePastedCards(.unreadableHeaders))
        #expect(fileHeaders == .unreadableCardsFile("raro.csv", .unreadableHeaders))
        #expect(goneProblem == .unreadableCardsFile("ninguno.csv", .cannotOpen))
        #expect(rows.problem == nil)
        #expect(!rows.firstRowIsTitles)
        #expect(rows.preview?.tiles.map(\.front) == ["perro", "gato"])
        #expect(rows.canImport)
    }

    @Test(
        "a text that can't be read after a preview takes the preview away and turns Import off, and a text read while another is read waits, the last one standing",
        .bug(id: 674))
    func anErrorAfterAPreviewAndAReadReplaced() async throws {
        try engine.create(try content("thanks", "gracias"), deck: "Inglés")
        var window = sheet(on: "Inglés")

        try await give(&window, "perro,dog\n")
        let first = window.readPastedCards("gato,cat\n")
        let whileReading = try #require(window.importSheet)
        let second = window.readPastedCards("pájaro,bird\n")
        let firstWork = try #require(first)
        let secondWork = try #require(second)
        window.finishCardsText(await secondWork.run())
        window.finishCardsText(await firstWork.run())
        let afterBoth = try #require(window.importSheet)
        try await give(&window, "solo una cosa")
        let afterError = try #require(window.importSheet)
        let imported = window.importChosenCards()

        #expect(whileReading.isReading)
        #expect(!whileReading.canImport)
        #expect(afterBoth.preview?.tiles.map(\.front) == ["pájaro"])
        #expect(!afterBoth.isReading)
        #expect(afterError.preview == nil)
        #expect(afterError.problem == .unreadablePastedCards(.noTwoColumns))
        #expect(!afterError.canImport)
        #expect(!imported)
        #expect(try engine.cards().count == 1)
    }

    @Test(
        "Swap keeps the card chosen and trades a blank front for a blank back among the lines left out; a first line left out isn't guessed as titles, and First row is titles leaves it out; the arrows choose among the cards",
        .bug(id: 674))
    func swapTitlesAndTheChosenCard() async throws {
        try engine.create(try content("thanks", "gracias"), deck: "Inglés")
        var window = sheet(on: "Inglés")

        try await give(&window, ",Back\nuno,one\ndos,two\ntres,three\n,vacío\n")
        let read = try #require(window.importSheet)
        window.moveImportChoice(.forward, tilesPerRow: 2)
        let moved = window.importSheet?.preview?.chosenIndex
        window.chooseImportCard(2)
        window.setImportSwapped(true)
        let swapped = try #require(window.importSheet?.preview)
        window.setFirstRowIsTitles(true)
        let titled = try #require(window.importSheet?.preview)

        #expect(!read.firstRowIsTitles)
        #expect(read.preview?.chosenIndex == 0)
        #expect(
            read.preview?.leftOut == [
                LeftOutLine(line: 1, reason: .blankFront), LeftOutLine(line: 5, reason: .blankFront),
            ])
        #expect(moved == 1)
        #expect(swapped.chosenIndex == 2)
        #expect(swapped.chosenCard?.front == "three")
        #expect(swapped.leftOut.last == LeftOutLine(line: 5, reason: .blankBack))
        #expect(titled.tiles.map(\.front) == ["one", "two", "three"])
        #expect(titled.leftOut == [LeftOutLine(line: 5, reason: .blankBack)])
    }

    @Test(
        "cards imported into Default come into Default, and a deck of Ficha's the user added offers Import Cards…",
        .bug(id: 674))
    func intoDefaultAndADeckOfFichas() async throws {
        try engine.create(try content("thanks", "gracias"))
        try engine.create(try content("Las Meninas", "Velázquez"), deck: FichaDeck.pinturas.name)
        var window = sheet(on: Deck.defaultName)

        try await give(&window, "perro,dog\n")
        let imported = window.importChosenCards()
        window.askToImportCards(intoDeck: FichaDeck.pinturas.name)

        #expect(imported)
        #expect(try engine.cards().first { $0.front == "perro" }?.deck == Deck.defaultName)
        #expect(window.importSheet?.deck == FichaDeck.pinturas.name)
        #expect(window.menu(forDeck: FichaDeck.pinturas.name)?.items.contains(.importCards) == true)
    }
}
