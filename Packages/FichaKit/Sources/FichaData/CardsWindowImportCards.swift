import FichaCore
import Foundation

// Import Cards… (#674, ADR 0058). Stubs, so the tests first build and fail.

/// Where a text Import Cards… reads comes from.
public enum CardsTextSource: Sendable, Equatable {
    /// A file, by its name, as Finder shows it.
    case file(String)
    /// The pasteboard's text, pasted.
    case pasted
}

/// Why a text file Import Cards… was given brings no card.
public enum CardsTextProblem: Error, Sendable, Equatable {
    case cannotOpen
    case notUTF8
    case empty
    case noTwoColumns
    case unreadableHeaders
}

/// Why the text pasted into Import Cards… brings no card.
public enum PastedCardsProblem: Error, Sendable, Equatable {
    case empty
    case noTwoColumns
    case unreadableHeaders
}

/// Import Cards…'s sheet.
public struct CardsImport: Sendable, Equatable {
    public struct Preview: Sendable, Equatable {
        public let source: CardsTextSource
        public let tiles: [FichaDeckPreview.Tile]
        public let yours: Set<Int>
        public let cardCount: Int
        public let newCount: Int
        public let yoursCount: Int
        public let leftOut: [LeftOutLine]
        public let finish: FinishDate.Wording?
        public var canImport: Bool { false }
    }

    public let deck: String
    public internal(set) var problem: EngineError?
    public internal(set) var preview: Preview?
    public internal(set) var firstRowIsTitles = false
    public internal(set) var isSwapped = false
}

/// Work Import Cards… starts, reading a text.
public struct CardsTextWork: Sendable {
    public struct Done: Sendable {}

    public func run() async -> Done {
        Done()
    }
}

extension CardsWindowState {
    public var importSheet: CardsImport? { nil }
    public var offersImportCardsInPlace: Bool { false }
    public mutating func askToImportCards(intoDeck deck: String) {}
    public mutating func readCardsFile(_ file: URL) -> CardsTextWork? { nil }
    public mutating func readPastedCards(_ text: String) -> CardsTextWork? { nil }
    public mutating func finishCardsText(_ done: CardsTextWork.Done) {}
    public mutating func setFirstRowIsTitles(_ isOn: Bool) {}
    public mutating func setImportSwapped(_ isOn: Bool) {}
    public mutating func importChosenCards() -> Bool { false }
}
