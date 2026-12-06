import FichaCore
import Foundation

// What Import Cards… (#674, ADR 0058) reads, apart from the sheet that shows
// it (`CardsWindowImportCards.swift`): where a text comes from, why one brings
// no card, the work that reads it away from the main actor, with FichaCore's
// reader of a deck's text file, and what the engine makes of its cards before
// they come in.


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

extension ImportedCard {
    /// The card as Import Cards… brings it into `deck`, by its whole name, or
    /// Default as nil, whatever deck its line named, its sides swapped while
    /// Swap is on; nil were a swapped card no card.
    func comingIn(into deck: String?, swapped: Bool) -> ImportedCard? {
        guard let content = swapped ? content.swapped : content else { return nil }
        return ImportedCard(content: content, typeName: typeName, bothWays: bothWays, line: line, deck: deck)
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
    func importCount(of cards: [ImportedCard], into deck: String, settings: ReviewSettings)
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
