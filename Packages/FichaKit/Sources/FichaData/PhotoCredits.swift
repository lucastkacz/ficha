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
        self = .unknown(name)
    }

    /// The license's deed on Creative Commons' site, or nil for the public
    /// domain and a name the list can't map.
    public var deed: URL? {
        nil
    }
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
        decks = []
        unreadable = []
    }
}

/// One of Ficha's decks whose file couldn't be read, with why.
public struct UnreadableFichaDeck: Sendable, Equatable {
    /// The deck.
    public let deck: FichaDeck
    /// Why it couldn't be read.
    public let error: EngineError
}
