import FichaCore
import Foundation

// Ficha's decks (ADR 0040, #458; ADR 0054, #644): eight small decks that
// come inside the app, in three folders, in Spanish for now, each a deck's
// `.ficha` in its resources, as Ficha writes one (ADR 0044, `DeckFile.swift`),
// whose `deck.json` holds its whole name, emoji and description, which comes
// in as any deck's file does, and never from the network (ADR 0017). The app
// gives FichaData each file's URL, from its bundle; the render tool and the
// tests find them in the repo's `App/FichaDecks/`. Opening the app never
// imports, updates or touches one: only Add Deck… does, so an update of the
// app leaves a deck the user added, and its progress, as they were, a deck of
// the first edition too (ADR 0054).

/// One of Ficha's decks, in the order the Cards window, the Welcome page and
/// the review panel offer them: by folder, Flores, Arte argentino and
/// Palabras, each folder's decks in its order (ADR 0054).
public enum FichaDeck: String, Sendable, CaseIterable {
    case floresDeArgentina = "flores-de-argentina"
    case floresDeFloreria = "flores-de-floreria"
    case floresDelMundo = "flores-del-mundo"
    case pinturas = "pinturas"
    case esculturas = "esculturas"
    case palabrasLindas = "palabras-lindas"
    case lunfardo = "lunfardo"
    case originarias = "originarias"

    /// The folder it comes into, its whole name's first level (ADR 0052),
    /// which an import makes when the user has none by that name.
    public var folder: String {
        switch self {
        case .floresDeArgentina, .floresDeFloreria, .floresDelMundo: "Flores"
        case .pinturas, .esculturas: "Arte argentino"
        case .palabrasLindas, .lunfardo, .originarias: "Palabras"
        }
    }

    /// Its name past the folder, as its tile, its head and the Welcome page
    /// show it: "Flores de Argentina".
    public var shownName: String {
        switch self {
        case .floresDeArgentina: "Flores de Argentina"
        case .floresDeFloreria: "Flores de florería"
        case .floresDelMundo: "Flores del mundo"
        case .pinturas: "Pinturas"
        case .esculturas: "Esculturas"
        case .palabrasLindas: "Palabras lindas"
        case .lunfardo: "Lunfardo"
        case .originarias: "Originarias"
        }
    }

    /// The deck's whole name, its folder's and its own, as
    /// "Flores::Flores de Argentina", which each of its cards names in its
    /// file's Deck column, and which it comes into.
    public var name: String {
        [folder, shownName].joined(separator: TagPath.separator)
    }

    /// Its file's name in the app's resources, `App/FichaDecks/` in the repo,
    /// without `.ficha`.
    public var fileName: String {
        rawValue
    }

    /// The files of `read`, what the app read of Ficha's decks from its
    /// bundle (`Engine.readFichaDeck(_:at:)`), each deck's file or why it
    /// couldn't be read, in `FichaDeck`'s order, which the Cards window and
    /// the review panel offer them in, and the decks that couldn't be read,
    /// each with why, in that order too, which the log says.
    static func files(in read: [FichaDeck: Result<FichaDeckFile, EngineError>])
        -> (files: [FichaDeckFile], failures: [(deck: FichaDeck, error: EngineError)])
    {
        var files: [FichaDeckFile] = []
        var failures: [(deck: FichaDeck, error: EngineError)] = []
        for deck in allCases {
            switch read[deck] {
            case .success(let file)?:
                files.append(file)
            case .failure(let error)?:
                logger.error(
                    "Couldn't read \(deck.fileName, privacy: .public): \(String(describing: error), privacy: .public)"
                )
                failures.append((deck, error))
            case nil:
                break
            }
        }
        return (files, failures)
    }
}

/// One of Ficha's decks as its file holds it, read without importing it: what
/// the Cards window shows of it, and what Add Deck… imports.
public struct FichaDeckFile: Sendable, Equatable {
    /// The deck.
    public let deck: FichaDeck
    /// Its file, a deck's `.ficha`, as `Engine.readDeckFile(at:)` read it,
    /// which `Engine.addFichaDeck(_:)` imports.
    let file: DeckFile

    /// The emoji its file's `deck.json` holds, which the Cards window and
    /// the review panel show before its name, and the deck takes when it
    /// comes in new: nil for none.
    public var emoji: String? {
        file.emoji
    }

    /// The description its file's `deck.json` holds, which the Cards window
    /// shows under its name in the grid's place, and the deck takes when it
    /// comes in new: nil for none.
    public var description: String? {
        file.description
    }

    /// How many cards the file holds, the deck's own size, which the Cards
    /// window says of it: "40 cards". How fast? counts those that come in,
    /// fewer when some repeat the user's, which Add Deck… skips, and says
    /// this count once they all do: "You already have all 40 cards" (#641).
    public var cardCount: Int {
        file.cardCount
    }

    /// What importing the file would do, as the import read it.
    var preview: ImportPreview {
        file.preview
    }
}

/// One of Ficha's decks seen whole before it's added (#598), as the Cards
/// window and the Welcome page's preview show it (#640): its cards as tiles,
/// in its file's order, as an added deck's grid shows them, but with no dot
/// or mark, since they aren't the user's yet, and the card chosen among them,
/// whole, front and back, which nothing edits. Its cards and their images
/// come from the file in memory: seeing them writes nothing to the database.
public struct FichaDeckPreview: Sendable {
    /// A card of the file as a tile shows it, by its place in the file,
    /// counted from 0, since a card in a file has no row yet.
    public struct Tile: Sendable, Equatable, Identifiable {
        /// The card's place in the file, counted from 0.
        public let id: Int
        /// What fills the tile, as an added deck's tile.
        public let face: CardsWindowState.Tile.Face
        /// The front's text, empty when it has none, which names the tile
        /// for VoiceOver, a picture's too.
        public let front: String
        /// The formatting of the front's text, which a tile of its text
        /// shows it with, as an added deck's tile does, or nil when it has
        /// none (`CardContent.textFormatting(on:)`, #644).
        public let frontFormatting: Formatting?
    }

    /// The deck.
    public let deck: FichaDeck
    /// Its cards as tiles, in its file's order.
    public let tiles: [Tile]
    /// The chosen card's place in the file, or nil until one is chosen.
    public internal(set) var chosenIndex: Int?
    /// The deck's file, which holds its cards and their images.
    private let file: FichaDeckFile

    /// What names it above its cards, at the top of the Welcome page's
    /// preview: its emoji, when its file has one, and its name past its
    /// folder, in Spanish for now (ADR 0040), so verbatim.
    public var title: String {
        [file.emoji, deck.shownName].compactMap(\.self).joined(separator: " ")
    }

    /// How many cards its file holds, which the Welcome page's preview says
    /// under its title, as the deck's tile does: "30 cards".
    public var cardCount: Int {
        file.cardCount
    }

    /// The chosen card, whole, its sides' formatting too, which shows as an
    /// added card's does (`CardContent.textFormatting(on:)`, #644), or nil
    /// until one is chosen.
    public var chosenCard: CardContent? {
        chosenIndex.map { file.preview.cards[$0].content }
    }

    /// What reads the pictures of the tiles, from the file, as the grid of
    /// an added deck reads its tiles' (`CardsWindowState.TileImages`).
    public var tileImages: CardsWindowState.TileImages {
        CardsWindowState.TileImages(source: .fichaDeck(file.preview.images))
    }

    /// The images on the chosen card's sides, as the file holds them: none
    /// until one is chosen.
    var chosenCardImages: [CardImage] {
        (chosenCard?.images ?? []).sorted { $0.rawValue < $1.rawValue }.compactMap { file.preview.images[$0] }
    }

    /// The image named `name` on the chosen card, as the file holds it, or
    /// nil when the card has none by that name.
    public func image(_ name: ImageName) -> Result<Data, EngineError>? {
        guard chosenCard?.images.contains(name) == true, let image = file.preview.images[name] else { return nil }
        return .success(image.data)
    }

    /// The preview of `file`, with no card chosen.
    init(_ file: FichaDeckFile) {
        self.file = file
        deck = file.deck
        tiles = file.preview.cards.enumerated().map { index, card in
            let content = card.content
            let face = CardsWindowState.Tile.Face(
                front: content.front, image: content.frontImage, sound: content.frontSound)
            return Tile(
                id: index, face: face, front: content.front, frontFormatting: content.textFormatting(on: .front))
        }
    }

    /// Chooses the card at `index` in the file, when it holds one there.
    mutating func choose(_ index: Int) {
        guard tiles.indices.contains(index) else { return }
        chosenIndex = index
    }

    /// Chooses the card an arrow key goes to from the one chosen, its tiles
    /// laid out `tilesPerRow` a row, as the grid of an added deck moves its
    /// selection, or the first card while none is chosen.
    mutating func move(_ move: CardsWindowState.TileMove, tilesPerRow: Int) {
        guard !tiles.isEmpty else { return }
        guard let from = chosenIndex else {
            chosenIndex = 0
            return
        }
        chosenIndex = CardsWindowState.index(after: move, from: from, among: tiles.count, perRow: max(tilesPerRow, 1))
    }
}

extension FichaDeckPreview: Equatable {
    /// Two previews are the same when they show the same deck's tiles with
    /// the same card chosen, without comparing their files' images.
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.deck == rhs.deck && lhs.tiles == rhs.tiles && lhs.chosenIndex == rhs.chosenIndex
    }
}

extension Engine {
    /// Reads the file of `deck` at `file`, the app's own, without importing
    /// it, as `readDeckFile(at:)` reads any deck's `.ficha`, so adding the
    /// deck is the same import as any deck's file's. It takes a while, so
    /// the app calls it away from the main actor. A missing file is an error
    /// whose message says to reinstall the app, never a crash.
    public func readFichaDeck(_ deck: FichaDeck, at file: URL) async throws(EngineError) -> FichaDeckFile {
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else {
            logger.error("The file of one of Ficha's decks isn't there: \(deck.fileName, privacy: .public).ficha")
            throw .fichaDeckMissing(deck.shownName)
        }
        return FichaDeckFile(deck: deck, file: try await readDeckFile(at: file))
    }

    /// Whether the user has added the deck `file` holds: once any of its
    /// cards is among theirs, whatever deck it's in now, so that renaming the
    /// deck, or getting its cards from another device, still counts, and
    /// deleting all its cards offers it again. A card of the deck is among
    /// theirs when one of theirs repeats it, as the import finds a card that
    /// repeats one (`repeatedCards(of:in:)`), with its back as the file has
    /// it: so a card of the user's own with a word of Palabras lindas on its
    /// front, such as "serendipia", doesn't count, and an update of the app
    /// that changes a card's back still finds the deck by the others. A deck
    /// of the first edition whose cards the second keeps, as Palabras lindas'
    /// words and backs, counts the second as added; one whose fronts changed,
    /// as a picture card's, which now asks its question, doesn't (#644).
    public func hasAdded(_ file: FichaDeckFile) throws(EngineError) -> Bool {
        try !fichaDecks(among: [file], added: true).isEmpty
    }

    /// Those of `files` whose deck the user hasn't added, as `hasAdded(_:)`
    /// says, in their order, or those whose deck they have when `added`, in
    /// one read.
    func fichaDecks(among files: [FichaDeckFile], added: Bool = false) throws(EngineError) -> [FichaDeckFile] {
        try read { db in
            try files.filter { file in
                let repeated = try repeatedCards(of: file.preview.cards, in: db)
                let isAdded = zip(file.preview.cards, repeated).contains { card, theirs in
                    theirs?.back == card.content.back
                }
                return isAdded == added
            }
        }
    }

    /// Adds the deck `file` holds, after Add Deck… and How fast?'s Start, as
    /// any deck's file comes in (`addDeck(_:)`): its cards, skipping those
    /// that repeat the user's, which stay as they are, with their progress,
    /// so that adding it twice adds nothing, and without the tag an import
    /// gives a file's cards after the file's name; and the emoji and the
    /// description its `deck.json` holds, when the user had no deck by its
    /// name, and cards came into it. Returns what the import did.
    @discardableResult
    public func addFichaDeck(_ file: FichaDeckFile) throws(EngineError) -> ImportOutcome {
        try addDeck(file.file)
    }
}
