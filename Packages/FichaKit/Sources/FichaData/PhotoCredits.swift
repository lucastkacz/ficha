import FichaCore
import Foundation

// Photo credits… in Settings' General (ADR 0050, #610): every photo of
// Ficha's decks, whether or not the user added the deck, with its author,
// its license and links to its page on Wikimedia Commons and to its
// license's deed, read from the decks' files, never from the user's cards,
// so a card's source still shows nowhere. Its links open in the browser:
// the list makes no connection of its own (ADR 0001, ADR 0017).

/// A photo's license, as the credit on its card's back names it.
public enum PhotoLicense: Sendable, Equatable {
    /// A Creative Commons license, as its credit names it, such as "CC
    /// BY-SA 4.0".
    case creativeCommons(String)
    /// Creative Commons' CC0, which gives the photo to the public domain.
    case cc0
    /// In the public domain: "Dominio público" in a credit.
    case publicDomain
    /// A name the list can't map to a license, which a test fails on.
    case unknown(String)

    /// The license `name` names, as a credit writes it.
    public init(_ name: String) {
        switch name {
        case "CC0": self = .cc0
        case "Dominio público": self = .publicDomain
        default: self = Self.deedPaths[name] != nil ? .creativeCommons(name) : .unknown(name)
        }
    }

    /// The license's deed on Creative Commons' site, or nil for the public
    /// domain and a name the list can't map.
    public var deed: URL? {
        switch self {
        case .creativeCommons(let name):
            Self.deedPaths[name].flatMap { URL(string: "https://creativecommons.org/licenses/\($0)/") }
        case .cc0: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")
        case .publicDomain, .unknown: nil
        }
    }

    /// Each Creative Commons license a photo of Ficha's decks may have, by
    /// its name in a credit, with its deed's path under `/licenses/`: CC BY
    /// and CC BY-SA, from 2.0 to 4.0, which ask for a link to the license.
    private static let deedPaths: [String: String] = {
        var paths: [String: String] = [:]
        for (kind, path) in [("CC BY", "by"), ("CC BY-SA", "by-sa")] {
            for version in ["2.0", "2.5", "3.0", "4.0"] {
                paths["\(kind) \(version)"] = "\(path)/\(version)"
            }
        }
        return paths
    }()
}

/// The credit of one photo of Ficha's decks.
public struct PhotoCredit: Sendable, Equatable {
    /// The card it's on, by its back's first line, such as a flower's or a
    /// painting's name.
    public let card: String
    /// Who took or made it, as Wikimedia Commons credits them.
    public let author: String
    /// Its license.
    public let license: PhotoLicense
    /// Its page on Wikimedia Commons, the card's source in its deck's file.
    public let page: URL?
}

/// The photos of one of Ficha's decks, in its file's order.
public struct DeckPhotoCredits: Sendable, Equatable {
    /// The deck.
    public let deck: FichaDeck
    /// Its emoji, as its file holds it.
    public let emoji: String?
    /// Each of its photos' credits.
    public let credits: [PhotoCredit]
}

/// What Photo credits… lists: the decks with photos, in `FichaDeck`'s order,
/// and those whose file couldn't be read, with why.
public struct PhotoCredits: Sendable, Equatable {
    /// Each deck with photos, with their credits.
    public let decks: [DeckPhotoCredits]
    /// Each deck whose file couldn't be read, with why, which the list says.
    public let unreadable: [UnreadableFichaDeck]

    /// The credits of the photos in `read`, Ficha's decks as the app read
    /// them from its bundle.
    public init(_ read: [FichaDeck: Result<FichaDeckFile, EngineError>]) {
        let (files, failures) = FichaDeck.files(in: read)
        decks = files.compactMap { file in
            let credits = file.preview.cards.compactMap { PhotoCredit(of: $0.content) }
            return credits.isEmpty ? nil : DeckPhotoCredits(deck: file.deck, emoji: file.emoji, credits: credits)
        }
        unreadable = failures.map { UnreadableFichaDeck(deck: $0.deck, error: $0.error) }
    }
}

extension PhotoCredit {
    /// The credit of the photo on `card`, a card of one of Ficha's decks, as
    /// its back's last line writes it: "Imagen: <author> · <license> ·
    /// Wikimedia Commons" (ADR 0040), with its source as its page; or nil
    /// for a card with no picture, or with none credited so.
    init?(of card: CardContent) {
        guard card.frontImage != nil || card.backImage != nil else { return nil }
        let lines = card.back.components(separatedBy: "\n")
        let parts = (lines.last ?? "").components(separatedBy: " · ")
        guard lines.count > 1, parts.count == 3, parts[0].hasPrefix(Self.creditStart) else { return nil }
        self.init(
            card: lines[0].trimmingCharacters(in: .whitespaces),
            author: String(parts[0].dropFirst(Self.creditStart.count)).trimmingCharacters(in: .whitespaces),
            license: PhotoLicense(parts[1]), page: card.source.flatMap { URL(string: $0) })
    }

    /// How a credit starts on a card's back.
    private static let creditStart = "Imagen: "
}

/// One of Ficha's decks whose file couldn't be read, with why.
public struct UnreadableFichaDeck: Sendable, Equatable {
    /// The deck.
    public let deck: FichaDeck
    /// Why it couldn't be read.
    public let error: EngineError
}
