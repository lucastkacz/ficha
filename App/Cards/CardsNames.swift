import FichaCore
import FichaData
import SwiftUI

extension CardGroup {
    /// The group's name in the sidebar. Every card, which the engine counts,
    /// is a group the sidebar never offers (#536), so the app doesn't name
    /// it.
    var title: String {
        switch self {
        case .all:
            ""
        case .deck(let deck):
            Deck.shownName(deck)
        case .folder(let folder):
            folder
        }
    }

    /// The group's icon, in the sidebar and when it has no cards: a folder's
    /// is Finder's (ADR 0052).
    var symbol: String {
        switch self {
        case .all: "rectangle.stack"
        case .deck: "rectangle.portrait.on.rectangle.portrait"
        case .folder: "folder"
        }
    }

    /// What the grid's place says when the group has no cards: nothing for
    /// every card, which the sidebar never offers.
    var emptyTitle: String {
        switch self {
        case .all:
            ""
        case .deck(Deck.defaultName):
            String(
                localized: "No cards in Default",
                comment: "In the Cards window: no card lives in Default, the deck of cards with no other."
            )
        case .deck(let deck):
            String(
                localized: "No cards in \(TagPath.shown(deck))",
                comment: """
                    In the Cards window: no card lives in this deck, set-aside ones too, with the deck's whole name, \
                    like “Idiomas › Inglés”.
                    """)
        case .folder(let folder):
            String(
                localized: "No cards in the folder \(folder)",
                comment: "In the Cards window: no card lives in a deck of this folder, set-aside ones too.")
        }
    }
}

extension Deck {
    /// "Default", the key of the app's String Catalog by which
    /// `Deck.shownName(_:)`, in FichaData, names Default as the app shows
    /// it: Xcode fills the catalog from the app's own sources alone,
    /// never from a package's, so this line puts the key there. Nothing
    /// reads it.
    private static let defaultNameInCatalog = String(
        localized: "Default", comment: "The deck a card lives in when it has no other.")
}

/// A deck, as the app names and draws it where it stands alone, in a menu,
/// the sidebar or the bar above the grid: its emoji before its name, and its
/// group's symbol, filled and tinted with its color, each its own, as a deck
/// takes nothing from another (ADR 0052).
protocol GroupWithLook {
    /// The cards it groups, as the sidebar names them and draws their
    /// symbol.
    var group: CardGroup { get }
    /// The color it shows: its own, or nil for none.
    var shownColor: TagColor? { get }
    /// The emoji it shows: its own, or nil for none.
    var shownEmoji: String? { get }
}

extension GroupWithLook {
    /// How it's named where it stands alone, as in a menu: its emoji, when it
    /// shows one, before its whole name, written with " › ", as in
    /// "Idiomas › Inglés" or "🏛 Historia › Roma", or before Default's name
    /// as the app shows it.
    var title: String {
        title(shown: group.title)
    }

    /// How it's named when `shown` names it, as in a folder, by its name
    /// past the folder: its emoji, when it shows one, before `shown`.
    func title(shown: String) -> String {
        shownEmoji.map { "\($0) \(shown)" } ?? shown
    }

    /// The SF Symbol drawn before its name, in the sidebar, the Change Deck
    /// sheet and the bar above the grid: its group's,
    /// filled while it shows a color, or outlined while it shows none.
    var symbolName: String {
        shownColor == nil ? group.symbol : "\(group.symbol).fill"
    }

    /// Its symbol (`symbolName`), tinted with the color it shows, for
    /// SwiftUI.
    @ViewBuilder var symbol: some View {
        if let color = shownColor {
            Image(systemName: symbolName).foregroundStyle(color.color)
        } else {
            Image(systemName: symbolName)
        }
    }
}

extension Deck: GroupWithLook {
    var group: CardGroup {
        .deck(name)
    }
}

extension DeckInList {
    /// What it says in a list of decks, in the sidebar, the Change Deck sheet
    /// and the Sync tab: its emoji, when it has one, before its title, or
    /// before Default's name as the app shows it.
    var shownTitle: String {
        deck.title(shown: deck.isDefault ? Deck.shownName(deck.name) : title)
    }
}
