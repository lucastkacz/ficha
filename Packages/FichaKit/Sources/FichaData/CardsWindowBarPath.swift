import Foundation

// The name in the bar above a deck's or a folder's cards, and in All Decks'
// bar, as a path whose parts but the last lead up a level (ADR 0062, #699).
// In the Statistics view: a deck in a folder "All Decks › Ciencias ›
// Naturales", a folder "All Decks › Ciencias", a deck in no folder "All
// Decks › Default", and All Decks' own bar "All Decks". In the Cards view,
// which never lists All Decks: a deck in a folder "Ciencias › Naturales",
// and a folder's bar and a deck's in no folder its name alone. A part
// chooses its row in the sidebar, as a click on the row does, and the view
// stays. Folders hold decks one level deep (ADR 0052), so a deck's name
// past its folder, even with " › " in it, as "Español › Rioplatense" in
// Idiomas, is one part, the last.

extension CardsWindowState {
    /// What a part of the bar's path names.
    public enum BarPathPart: Sendable, Hashable {
        /// All Decks.
        case allDecks
        /// A folder, by its name.
        case folder(String)
        /// A deck, by its whole name, or `Deck.defaultName` for Default,
        /// which the bar names by its name past its folder
        /// (`Deck.titleInFolder`), or Default's name.
        case deck(String)
    }

    /// A part of the bar's path, with the row of the sidebar it chooses: nil
    /// for the last part, which names what's chosen and leads nowhere.
    public struct BarPathStep: Sendable, Hashable {
        public let part: BarPathPart
        public let leadsTo: SidebarItem?

        public init(part: BarPathPart, leadsTo: SidebarItem?) {
            self.part = part
            self.leadsTo = leadsTo
        }
    }

    /// The path the bar of what the sidebar chose shows as its name, from
    /// the top level down: All Decks first in the Statistics view, then the
    /// folder, then the deck, each part but the last leading to its row.
    /// None while what's chosen has no bar, as one of Ficha's decks.
    public var barPath: [BarPathStep] {
        let top: [BarPathPart] = view == .statistics ? [.allDecks] : []
        let parts: [BarPathPart]
        switch sidebarItem {
        case .allDecks?:
            parts = [.allDecks]
        case .cards(.folder(let folder))?:
            parts = top + [.folder(folder)]
        case .cards(.deck(let deck))?:
            parts = top + (Deck.folder(of: deck).map { [.folder($0)] } ?? []) + [.deck(deck)]
        default:
            parts = []
        }
        return parts.enumerated().map { place, part in
            BarPathStep(part: part, leadsTo: place == parts.count - 1 ? nil : part.row)
        }
    }

    /// Chooses `item`, a part of the bar's path, as a click on its row in
    /// the sidebar does, keeping the view, while nothing is edited.
    public mutating func chooseInBar(_ item: SidebarItem) {
        guard editing == nil else { return }
        choose(item)
    }
}

extension CardsWindowState.BarPathPart {
    /// The row of the sidebar the part chooses.
    fileprivate var row: CardsWindowState.SidebarItem {
        switch self {
        case .allDecks: .allDecks
        case .folder(let folder): .cards(.folder(folder))
        case .deck(let deck): .cards(.deck(deck))
        }
    }
}
