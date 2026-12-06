import FichaCore
import Foundation

// Import Cards… (#674, ADR 0058): in a deck's menu, for any deck the user
// has, Default and one of Ficha's they added too, and beside New Card in the
// place of a deck with no cards, it opens a sheet over the Cards window,
// "Import Cards into Mis palabras", which takes a text file, dropped or
// chosen, or the pasteboard's text. FichaCore's reader of a deck's text file
// reads it, its first two columns the front and the back, or what a
// `#columns` header names, as plain text, with no images or sounds, away
// from the main actor; then the sheet shows its cards as tiles, in the
// text's order, the chosen one whole beside them, as one of Ficha's decks is
// seen before it's added (`FichaDeckPreview`), a card the user already has
// marked, with First row is titles, which a row of title words turns on
// (`CardsTextFile.isTitlesRow`), and Swap, each redrawing it; how many cards
// the text holds and where it's from, how many are new and how many the user
// has, the lines left out with why, and the deck's finish date at the user's
// pace with the new cards. Import N Cards brings the new cards into the deck,
// whatever deck a line names, in the text's order, saving the copy before an
// import, whose restore undoes it, asks no How fast? and leaves the queue as
// it was, then closes the sheet and shows the deck. A text that brings no
// card says why and what to do, in the sheet, and changes nothing.

/// Where a text Import Cards… reads comes from, which the sheet says under
/// its cards: "42 cards in palabras.csv", or "pasted text".
public enum CardsTextSource: Sendable, Equatable {
    /// A file, by its name, as Finder shows it.
    case file(String)
    /// The pasteboard's text, pasted.
    case pasted
}

/// Why a text file Import Cards… was given brings no card, which its error
/// says, with what to do (`EngineError.unreadableCardsFile(_:_:)`).
public enum CardsTextProblem: Error, Sendable, Equatable {
    /// It couldn't be opened or read, as one gone since it was chosen.
    case cannotOpen
    /// It isn't UTF-8 text, as Excel's plain CSV isn't.
    case notUTF8
    /// It holds no line but blank ones and comments.
    case empty
    /// No line of it has two columns, a front and a back.
    case noTwoColumns
    /// Its header lines, those at its top that start with `#`, say what
    /// Ficha can't follow (`CardsFileProblem`).
    case unreadableHeaders
}

/// Why the text pasted into Import Cards… brings no card, which its error
/// says, with what to do (`EngineError.unreadablePastedCards(_:)`): pasted
/// text is always text, and never gone.
public enum PastedCardsProblem: Error, Sendable, Equatable {
    /// It holds no line but blank ones and comments, or the pasteboard holds
    /// no text.
    case empty
    /// No line of it has two columns, a front and a back.
    case noTwoColumns
    /// Its header lines say what Ficha can't follow.
    case unreadableHeaders
}

/// Import Cards…'s sheet, while the Cards window shows it, on a deck: the
/// text it was given, as read, its two switches, and what it shows of it.
public struct CardsImport: Sendable, Equatable {
    /// What the sheet shows of the text it was given, in place of its box:
    /// the cards as they'd come in, and the counts under them.
    public struct Preview: Sendable, Equatable {
        /// Where the text comes from.
        public let source: CardsTextSource
        /// The cards as tiles, in the text's order, each by its place among
        /// them, counted from 0, as a tile of one of Ficha's decks.
        public let tiles: [FichaDeckPreview.Tile]
        /// The places of the cards the user already has, by the engine's
        /// rule for a duplicate, which the sheet dims, with "You already
        /// have it".
        public let yours: Set<Int>
        /// The chosen card's place, which the sheet shows whole beside the
        /// tiles, or nil while it has none.
        public internal(set) var chosenIndex: Int?
        /// The lines of the text that make no card, with why, in its order.
        public let leftOut: [LeftOutLine]
        /// When the deck's cards would all be met at the user's pace, with
        /// the new ones, as the deck's finish date reads; nil when no new
        /// card comes at that pace, as when it's none, or the deck is set
        /// aside.
        public let finish: FinishDate.Wording?
        /// The cards as they'd come in, each into the sheet's deck.
        let cards: [ImportedCard]

        /// How many cards the text holds: "42 cards in palabras.csv".
        public var cardCount: Int {
            tiles.count
        }

        /// How many of them are the user's already.
        public var yoursCount: Int {
            yours.count
        }

        /// How many of them come in, as new: "Import 39 Cards".
        public var newCount: Int {
            cardCount - yoursCount
        }

        /// Whether Import N Cards is on: while a card would come in.
        public var canImport: Bool {
            newCount > 0
        }

        /// The chosen card, whole, its sides' formatting too, or nil while
        /// none is chosen.
        public var chosenCard: CardContent? {
            chosenIndex.map { cards[$0].content }
        }

        /// What reads the pictures of the tiles: none, since a text brings
        /// none.
        public var tileImages: CardsWindowState.TileImages {
            CardsWindowState.TileImages(source: .fichaDeck([:]))
        }
    }

    /// The text the sheet was given, as the reader read it.
    struct ReadText: Sendable, Equatable {
        let source: CardsTextSource
        let reading: ImportReading
    }

    /// The deck the cards come into, by its whole name, or Default by
    /// `Deck.defaultName`.
    public let deck: String
    /// Whether the sheet waits for the text it was given to be read.
    public internal(set) var isReading = false
    /// Why the last text it was given brings no card, which the sheet says
    /// under its box, or nil.
    public internal(set) var problem: EngineError?
    /// What it shows of the text, or nil until it has one.
    public internal(set) var preview: Preview?
    /// Whether the text's first row is left out, as a row of titles: on as
    /// the text comes when its first two fields are title words.
    public internal(set) var firstRowIsTitles = false
    /// Whether the second column is the front, and the first the back.
    public internal(set) var isSwapped = false
    /// The text it was given, once read.
    var text: ReadText?

    /// Whether Import N Cards is on: while the text read brings a new card,
    /// no other text is being read, and no problem stands.
    public var canImport: Bool {
        preview?.canImport == true && !isReading && problem == nil
    }

    init(deck: String) {
        self.deck = deck
    }

    /// The cards and the lines left out of the text, with the switches as
    /// they are, each card into the sheet's deck: the first row left out
    /// while it's titles, a card or a line left out, whichever starts on the
    /// text's first line; each side swapped while Swap is on.
    fileprivate func cardsComingIn() -> (cards: [ImportedCard], leftOut: [LeftOutLine])? {
        guard let reading = text?.reading else { return nil }
        var cards = reading.cards
        var leftOut = reading.leftOut
        let firstLine = [cards.first?.line, leftOut.first?.line].compactMap(\.self).min()
        if firstRowIsTitles, let firstLine {
            cards.removeAll { $0.line == firstLine }
            leftOut.removeAll { $0.line == firstLine }
        }
        let deck = deck == Deck.defaultName ? nil : deck
        cards = cards.compactMap { card in
            guard let content = isSwapped ? card.content.swapped : card.content else { return nil }
            return ImportedCard(
                content: content, typeName: card.typeName, bothWays: card.bothWays, line: card.line, deck: deck)
        }
        if isSwapped {
            leftOut = leftOut.map { line in
                switch line.reason {
                case .blankFront: LeftOutLine(line: line.line, reason: .blankBack)
                case .blankBack: LeftOutLine(line: line.line, reason: .blankFront)
                default: line
                }
            }
        }
        return (cards, leftOut)
    }
}

extension CardContent {
    /// The card with its sides swapped, each with its text, formatting,
    /// image and sound: Swap's, in Import Cards…. A card needs both sides
    /// alike, so one that is a card one way is one swapped; nil were it not.
    fileprivate var swapped: CardContent? {
        CardContent(
            type: type, front: back, back: front, tags: tags, source: source, frontImage: backImage,
            backImage: frontImage, frontSound: backSound, backSound: frontSound, frontHTML: backHTML,
            backHTML: frontHTML)
    }
}

/// Work Import Cards… starts, reading a text file or pasted text, which the
/// app runs away from the main actor and hands back to the window's
/// `finishCardsText(_:)`: a big file takes a while.
public struct CardsTextWork: Sendable {
    /// What the work read.
    public struct Done: Sendable {
        fileprivate let id: UUID
        fileprivate let source: CardsTextSource
        fileprivate let result: Result<ImportReading, EngineError>
    }

    /// What it reads.
    fileprivate enum Input: Sendable {
        /// A file, which the user chose or dropped.
        case file(URL)
        /// Text the user pasted.
        case pasted(String)
    }

    fileprivate let id: UUID
    fileprivate let engine: Engine
    fileprivate let input: Input

    /// Reads the text, away from the caller's actor, and says what it read.
    public func run() async -> Done {
        switch input {
        case .file(let file):
            let source = CardsTextSource.file(file.lastPathComponent)
            // A file the user chose in an open panel, or dropped, in an app
            // with a sandbox, held until it's read; outside one, there's
            // nothing to start.
            let isAccessing = file.startAccessingSecurityScopedResource()
            defer {
                if isAccessing {
                    file.stopAccessingSecurityScopedResource()
                }
            }
            guard let data = try? Data(contentsOf: file) else {
                let error = EngineError.unreadableCardsFile(file.lastPathComponent, .cannotOpen)
                return Done(id: id, source: source, result: .failure(error))
            }
            return await read(data, from: source)
        case .pasted(let text):
            return await read(Data(text.utf8), from: .pasted)
        }
    }

    /// What reading `data`, from `source`, made.
    private func read(_ data: Data, from source: CardsTextSource) async -> Done {
        do {
            return Done(id: id, source: source, result: .success(try await engine.readCardsText(data, from: source)))
        } catch {
            return Done(id: id, source: source, result: .failure(error))
        }
    }
}

extension CardsWindowState {
    /// Import Cards…'s sheet, while the window shows it.
    public var importSheet: CardsImport? {
        guard case .importCards(let sheet) = question else { return nil }
        return sheet
    }

    /// Whether the grid's place offers Import Cards… beside New Card, under
    /// "No cards in <deck>": while the sidebar chose a deck, Default too,
    /// with no card, and no search is on; never for a folder, whose cards
    /// would have no one deck to come into.
    public var offersImportCardsInPlace: Bool {
        guard offersNewCardInPlace, case .cards(.deck) = sidebarItem else { return false }
        return true
    }

    /// Opens Import Cards…'s sheet on `deck`, by its whole name, or Default
    /// by `Deck.defaultName`, after Import Cards… in its menu or in its
    /// place with no cards: while the sidebar lists the deck, which one of
    /// Ficha's decks not added isn't.
    public mutating func askToImportCards(intoDeck deck: String) {
        guard listedDeck(deck) != nil else { return }
        cardsTextAwaited = nil
        question = .importCards(CardsImport(deck: deck))
    }

    /// Starts reading `file`, a text file the user chose with Choose File…
    /// or dropped on the sheet, while the sheet is open: returns the work,
    /// which the app runs away from the main actor and hands to
    /// `finishCardsText(_:)`. A text read meanwhile is replaced.
    public mutating func readCardsFile(_ file: URL) -> CardsTextWork? {
        startReading(.file(file))
    }

    /// Starts reading `text`, the pasteboard's, which Paste or ⌘V pasted
    /// into the sheet while it's open, as `readCardsFile(_:)` reads a file.
    public mutating func readPastedCards(_ text: String) -> CardsTextWork? {
        startReading(.pasted(text))
    }

    /// Starts reading `input`, while the sheet is open, which waits for it.
    private mutating func startReading(_ input: CardsTextWork.Input) -> CardsTextWork? {
        guard var sheet = importSheet else { return nil }
        let work = CardsTextWork(id: UUID(), engine: engine, input: input)
        cardsTextAwaited = work.id
        sheet.isReading = true
        question = .importCards(sheet)
        return work
    }

    /// Takes what the work `readCardsFile(_:)` or `readPastedCards(_:)`
    /// started read, once the app ran it: shows its cards, First row is
    /// titles on when its first row is a row of title words, Swap off, and
    /// the first card chosen; or says why it brings no card, leaving the
    /// text the sheet had before it, if any. What a work the sheet no longer
    /// waits for read, it leaves alone.
    public mutating func finishCardsText(_ done: CardsTextWork.Done) {
        guard var sheet = importSheet, cardsTextAwaited == done.id else { return }
        cardsTextAwaited = nil
        sheet.isReading = false
        switch done.result {
        case .success(let reading):
            sheet.text = CardsImport.ReadText(source: done.source, reading: reading)
            sheet.problem = nil
            sheet.isSwapped = false
            let first = reading.cards.first
            let firstLine = [first?.line, reading.leftOut.first?.line].compactMap(\.self).min()
            sheet.firstRowIsTitles =
                first.map { card in
                    card.line == firstLine
                        && CardsTextFile.isTitlesRow(front: card.content.front, back: card.content.back)
                } ?? false
            redraw(&sheet, choosing: 0)
        case .failure(let error):
            sheet.text = nil
            sheet.preview = nil
            sheet.problem = error
        }
        question = .importCards(sheet)
    }

    /// Turns First row is titles on or off, redrawing the cards and the
    /// counts.
    public mutating func setFirstRowIsTitles(_ isOn: Bool) {
        guard var sheet = importSheet, sheet.text != nil else { return }
        sheet.firstRowIsTitles = isOn
        redraw(&sheet, choosing: 0)
        question = .importCards(sheet)
    }

    /// Turns Swap on or off, redrawing the cards and the counts, the same
    /// card chosen.
    public mutating func setImportSwapped(_ isOn: Bool) {
        guard var sheet = importSheet, sheet.text != nil else { return }
        sheet.isSwapped = isOn
        redraw(&sheet, choosing: sheet.preview?.chosenIndex ?? 0)
        question = .importCards(sheet)
    }

    /// Chooses the card at `index` among the sheet's, which it shows whole.
    public mutating func chooseImportCard(_ index: Int) {
        guard var sheet = importSheet, var preview = sheet.preview, preview.tiles.indices.contains(index) else {
            return
        }
        preview.chosenIndex = index
        sheet.preview = preview
        question = .importCards(sheet)
    }

    /// Chooses the card an arrow key goes to among the sheet's, its tiles
    /// laid out `tilesPerRow` a row, or the first while none is chosen.
    public mutating func moveImportChoice(_ move: TileMove, tilesPerRow: Int) {
        guard let preview = importSheet?.preview, !preview.tiles.isEmpty else { return }
        guard let from = preview.chosenIndex else {
            chooseImportCard(0)
            return
        }
        chooseImportCard(
            Self.index(after: move, from: from, among: preview.tiles.count, perRow: max(tilesPerRow, 1)))
    }

    /// Import N Cards, while a card would come in: brings the new cards into
    /// the sheet's deck, in the text's order, saving the copy before an
    /// import, asking no How fast? and leaving the queue as it was; then
    /// closes the sheet, and the sidebar shows the deck. Or records why it
    /// couldn't, the sheet staying open. Whether it imported.
    public mutating func importChosenCards() -> Bool {
        guard let sheet = importSheet, sheet.canImport, let preview = sheet.preview else {
            return false
        }
        let fileName =
            switch preview.source {
            case .file(let name): name
            case .pasted: ""
            }
        let importing = ImportPreview(
            fileName: fileName, cards: preview.cards, images: [:], sounds: [:], leftOut: preview.leftOut)
        let imported = perform(.importCards(deck: sheet.deck)) { engine throws(EngineError) in
            _ = try engine.importCards(importing)
        }
        guard imported else { return false }
        question = nil
        sidebarItem = .cards(.deck(sheet.deck))
        readAgain()
        askForTheFichaDeckAskedToAdd()
        return true
    }

    /// Works out what `sheet` shows of its text, with its switches as they
    /// are, choosing the card at `index`, or the first when there's none
    /// there; or says why it couldn't, with no preview.
    private func redraw(_ sheet: inout CardsImport, choosing index: Int) {
        guard let text = sheet.text, let coming = sheet.cardsComingIn() else { return }
        do throws(EngineError) {
            let settings = try engine.cardsWindowQueueSettings(activeHours: activeHours)
            let read = try engine.importCount(of: coming.cards, into: sheet.deck, settings: settings)
            let tiles = coming.cards.enumerated().map { place, card in
                let content = card.content
                let face = Tile.Face(front: content.front, image: content.frontImage, sound: content.frontSound)
                return FichaDeckPreview.Tile(
                    id: place, face: face, front: content.front, frontFormatting: content.textFormatting(on: .front))
            }
            let chosen = tiles.indices.contains(index) ? index : (tiles.isEmpty ? nil : 0)
            sheet.preview = CardsImport.Preview(
                source: text.source, tiles: tiles, yours: read.yours, chosenIndex: chosen, leftOut: coming.leftOut,
                finish: read.yours.count < tiles.count ? read.finish : nil, cards: coming.cards)
        } catch {
            sheet.preview = nil
            sheet.problem = error
        }
    }
}

extension Engine {
    /// Reads `data`, a text Import Cards… was given, from `source`, with
    /// FichaCore's reader of a deck's text file, its first two columns the
    /// front and the back, or what a `#columns` header names, without
    /// importing it: its cards, in its order, and the lines it leaves out.
    /// A text that isn't UTF-8, holds no line, or no line of two columns,
    /// and one whose headers Ficha can't follow, is an error that says what
    /// to do. A big file takes a while, so the app calls it away from the
    /// main actor.
    func readCardsText(_ data: Data, from source: CardsTextSource) async throws(EngineError) -> ImportReading {
        /// The error for `problem`, which a file and pasted text share, with
        /// a text from `source`.
        func refusal(_ problem: PastedCardsProblem) -> EngineError {
            switch source {
            case .file(let name):
                let fileProblem: CardsTextProblem =
                    switch problem {
                    case .empty: .empty
                    case .noTwoColumns: .noTwoColumns
                    case .unreadableHeaders: .unreadableHeaders
                    }
                return .unreadableCardsFile(name, fileProblem)
            case .pasted:
                return .unreadablePastedCards(problem)
            }
        }
        let reading: ImportReading
        do throws(CardsFileProblem) {
            reading = try await CardsTextFile.read(data, frontAndBackAlone: true)
        } catch .notUTF8 {
            // Pasted text comes as a string's UTF-8, so only a file's
            // text gets here; were pasted text to, its lines are what Ficha
            // can't follow.
            guard case .file(let name) = source else { throw refusal(.unreadableHeaders) }
            throw .unreadableCardsFile(name, .notUTF8)
        } catch {
            let problem = String(describing: error)
            logger.error("Import Cards… got a text whose headers Ficha can't follow: \(problem, privacy: .public)")
            throw refusal(.unreadableHeaders)
        }
        guard reading.cards.isEmpty else { return reading }
        if reading.leftOut.isEmpty {
            throw refusal(.empty)
        }
        if reading.leftOut.allSatisfy({ $0.reason == .oneColumn }) {
            throw refusal(.noTwoColumns)
        }
        return reading
    }

    /// Which of `cards`, those a text brings into `deck`, the user already
    /// has, by their places, by the duplicate rule the import follows
    /// (`repeatedCards(of:in:)`), and when the deck's cards would all be met
    /// with the others in, at the pace `settings` hold, worded as the deck's
    /// finish date, or nil when none would come at it: in one read.
    fileprivate func importCount(of cards: [ImportedCard], into deck: String, settings: ReviewSettings)
        throws(EngineError) -> (yours: Set<Int>, finish: FinishDate.Wording?)
    {
        let now = time.now
        let preview = ImportPreview(fileName: "", cards: cards, images: [:], sounds: [:], leftOut: [])
        return try read { db in
            let repeated = try repeatedCards(of: cards, in: db)
            let yours = Set(repeated.indices.filter { repeated[$0] != nil })
            let coming = try cardsComingIn([preview], at: now, in: db)
            let inReviews = try cardsThatShowUp(in: db, adding: coming).inReviews
            let finish = settings.finishDate(
                ofTheLastOf: [deck], first: false, in: inReviews, now: now, calendar: calendar)
            return (yours, finish?.wording(now: now, dayStartsAtHour: settings.dayStartsAtHour, calendar: calendar))
        }
    }
}
