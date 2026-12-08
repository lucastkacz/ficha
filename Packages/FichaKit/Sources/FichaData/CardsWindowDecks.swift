import FichaCore
import Foundation

// The Cards window's decks (ADR 0024, ADR 0052): the sidebar's Your Decks
// section lists Default first while it holds cards or is set aside, where it
// always was, then the folders and the decks in no folder, the decks in the
// order of the queue new cards come from, a deck met in full at its place
// among them, as the mock's Your Decks lists them, then the others in
// alphabetical order, and those set aside last. A folder, the first level of
// the whole names of the decks in it, sits where the first of its decks
// would, with its decks inside it in that same order, one level: a folder
// holds no cards of its own and no other folder, and counts its decks' cards.
// A deck whose whole name is a folder's shows beside it while it holds cards,
// or once the window made it, as a parent emptied by folders would otherwise
// stand for the folder (`listed(_:madeInWindow:)`).
// Each deck has how many of its cards are due, and a line under its title
// that says how far it is and when it's all met, from the queue new cards
// come from, where each deck takes its own turn, a deck in a folder too
// (ADR 0034, #491). Each folder starts open, and the window remembers the
// ones Lucas closes while it's open. Choosing a deck lists its cards alone,
// and choosing a folder lists those of its decks. A deck's menu, Default's
// too, the same in its row's context menu and in the Actions menu above the
// grid while the sidebar chose it, which is its keyboard path, sets it aside
// (`DeckSwitches.swift`), as the Set Aside button beside the Actions menu
// does, which the bar, saying where the deck stands, makes Put Back while
// it's set aside (#665), and gives it a color or an emoji
// (`DeckColorAndEmoji.swift`), which its row shows, edits its description
// (`CardsWindowDeckDescription.swift`) and shares its `.ficha`
// (`CardsWindowShareDeck.swift`); a set-aside deck is grayed, last in its
// place, and each covers the deck alone, as no deck takes anything from
// another. Every deck's but Default's also renames it, moves it to a folder
// or out of any, and deletes it, and in the sidebar cards dropped on a deck
// move there and a deck dropped on a folder moves in; a folder's menu renames
// it and deletes it, leaving its decks out of any (`CardsWindowDeckEdits.swift`).
// The sidebar's New Deck… and New Folder… buttons and the Your Decks title's
// menu make a deck with no card, where its name says, or a folder with its
// first deck, and then ask How fast? for the new deck (`HowFast.swift`).
// Change Deck… moves the selected cards to the deck Lucas picks in its sheet,
// from a list of every deck by its whole name, Default always first, or to
// one he names there with New Deck…, which the move makes: out of the deck
// the sidebar shows, when it's one of a card's other decks, and out of its
// home otherwise. Add to Deck… asks in the same sheet, in its add mode, and
// puts them in the deck he picks too, where they are; Remove from This Deck
// takes the deck the sidebar shows out of their decks, while each is in
// another deck too (#622). The Deck field, in
// the card form and the editor (`CardsWindowDeckField.swift`), offers that
// list too, and its New Deck… names a deck in the New Deck sheet with the
// same name field and the same checks, for the field to hold.

extension CardsWindowState {
    /// A deck in the sidebar's Your Decks, in a folder or in none, or in the
    /// Change Deck sheet's list.
    public struct DeckRow: Sendable, Equatable, Identifiable {
        /// The deck, with what it has of its own.
        public let deck: Deck
        /// What its row says: in the sidebar, its name past its folder, as
        /// "B › C" for "A::B::C" in the folder A (`Deck.titleInFolder`); in
        /// the Change Deck sheet, its whole name, written with " › "; nothing
        /// for Default, which the window names from the app's String Catalog.
        public let title: String
        /// How many cards it lists and how many of those are due: none for a
        /// deck New Deck… named, which the move makes.
        public let counts: DeckCounts
        /// Whether its row is grayed: while its cards are out of Lucas's
        /// reviews, as it's set aside.
        public let isGrayed: Bool
        /// What its row says under its title, in the sidebar's Your Decks
        /// section, for every deck, Default and a deck in a folder included
        /// (#491, ADR 0052): nil in the Change Deck sheet's list.
        public let line: Line?

        /// What a deck's row says under its title (#491), from where it
        /// stands and the queue new cards come from (ADR 0034): "9 of 14"
        /// counts the cards met (`CardsInReviews.metCards(in:)`), those whose
        /// front-first way has an entry in the review log, of every card of
        /// the deck, whatever its standing. A deck
        /// with no card says so, and a deck set aside so, before anything
        /// else; a deck met in full says so exactly when the review panel
        /// would say "You've met them all" of it, by the same rule, also with
        /// a card set aside on its own still to meet; a deck in the queue
        /// says where it is, also when its cards are all met but some of
        /// their back-first ways are still to come; and any other, how far it
        /// is.
        public enum Line: Sendable, Equatable {
            /// "No cards yet": the deck has no card.
            case noCards
            /// "Set aside · 9 of 14 met": the deck is set aside.
            case setAside(met: Int, of: Int)
            /// "Met them all · 14 cards in 9 days": the deck is met in full,
            /// out of the queue, as `CardsInReviews.decksMetInFull` says,
            /// with its cards, all of them, whatever their standing, and
            /// Ficha's days from the one its first card came in to the one
            /// its last way was met, both counted; or "Met them all" alone
            /// without them, as when an import's reviews from Anki come
            /// before its cards came in.
            case metThemAll(cards: Int, days: Int?)
            /// "9 of 14 · on track for early December": the deck is first in
            /// the queue, the one new cards come from now, with its finish
            /// date.
            case first(met: Int, of: Int, finish: FinishDate.Wording)
            /// "Next · on track for mid-December": the deck waits in the
            /// queue after the first, with its finish date.
            case next(finish: FinishDate.Wording)
            /// "9 of 14": how far the deck is, with no finish date, as when
            /// the pace brings no new card, or none of its cards is in the
            /// user's reviews, as when they're all set aside on their own.
            case progress(met: Int, of: Int)
        }

        public var id: String {
            deck.name
        }

        /// What choosing it in the sidebar lists: its cards alone.
        public var item: SidebarItem {
            .cards(.deck(deck.name))
        }
    }

    /// What Change Deck… asks, in its sheet, while it asks: which deck the
    /// selected cards move to; or what Add to Deck… asks there: which deck
    /// they're put in too (#622).
    public struct DeckChange: Sendable, Equatable {
        /// The cards it moves or adds, as the grid listed them when Lucas
        /// chose Change Deck… or Add to Deck….
        public let cards: [CardRow]
        /// The deck the sheet has chosen, which Move moves the cards to, or
        /// Add puts them in: for Move, the deck the sidebar shows, when every
        /// card is in it, or else the one they all live in, as the sheet
        /// opens, or nil when they live in several, until Lucas picks one;
        /// for Add, none until he picks one.
        public internal(set) var chosenDeck: String?
        /// Whether Move, or Add, is offered: once the sheet has chosen a
        /// deck.
        public var canMove: Bool { chosenDeck != nil }
        /// The decks Lucas named with New Deck… in the sheet, which it lists,
        /// and Move or Add makes when it puts the cards in one.
        public internal(set) var newDecks: [String]
        /// Whether the sheet asks for a new deck's name, after New Deck…, in
        /// place of its list.
        public internal(set) var isNamingNewDeck: Bool
        /// Whether the sheet moves the cards to the deck chosen, Change
        /// Deck…, or adds it to their decks, Add to Deck… (#622).
        public internal(set) var mode: Mode = .move

        /// What the sheet's button does with the deck chosen.
        public enum Mode: Sendable, Equatable {
            /// Move: the cards leave the deck the sidebar shows, or their
            /// home, for it.
            case move
            /// Add: the cards are in it too, where they were.
            case add
        }
    }

    /// What a deck's menu offers, Default's too: in the sidebar, as its row's
    /// context menu, and above the grid while the sidebar chose it, as the
    /// Actions menu, which is how the keyboard reaches it. The same menu
    /// in both places, which acts on the one deck: Set Aside, Color, Emoji…
    /// and Description… (`CardsWindowDeckDescription.swift`), Share Deck…
    /// (`CardsWindowShareDeck.swift`), Statistics…, which does what the
    /// bar's button does (`CardsWindowStatistics.swift`), and
    /// Rename…, Move to Folder ▸ and Delete… while it offers them (`offersRenameAndDelete`), in the order
    /// `items` lists.
    /// New Deck… and Open Deck… act on no deck, so neither is in it (#606):
    /// they're the Your Decks title's menu (`yourDecksTitleMenu`), the
    /// sidebar's New Deck… button and ⇧⌘N, and ⌘O.
    public struct DeckMenu: Sendable, Equatable {
        /// The deck it acts on, with what it has of its own.
        public let deck: Deck
        /// The Color submenu's items: None, then Finder's seven colors in
        /// Finder's order, with the deck's own color ticked, or None while it
        /// has none of its own.
        public let colorItems: [ColorItem]
        /// Whether Share Deck… is on: while the deck holds a card, set-aside
        /// ones too, since a deck's file with no card is no deck another
        /// Ficha opens.
        public let canShare: Bool
        /// The Move to Folder ▸ submenu's items: None, which leaves the deck
        /// out of any, then the folders Your Decks lists, in alphabetical
        /// order, with the deck's folder ticked, or None while it's in none
        /// (ADR 0052).
        public let folderItems: [FolderItem]

        /// The folder the deck is in, or nil while it's in none.
        public var folder: String? {
            deck.folder
        }

        /// Whether Set Aside is ticked: the deck is set aside on its own, and
        /// choosing it again undoes it.
        public var isSetAsideTicked: Bool {
            deck.isSetAside
        }

        /// Where a deck stands, which the bar above its cards says under its
        /// name (#665).
        public enum Standing: Sendable, Equatable {
            /// "In your reviews", with a green dot, and the Set Aside button.
            case inReviews
            /// "Set aside", in gray, the Put Back button, and a line above the
            /// cards that says Ficha doesn't show them and keeps their
            /// progress.
            case setAside
        }

        /// Where the deck stands, Default too: in the user's reviews, or set
        /// aside, as the deck is, which ticks Set Aside too, so the bar and
        /// the menu say it in step.
        public var standing: Standing {
            deck.isSetAside ? .setAside : .inReviews
        }
    }

    /// An item of a deck's Move to Folder ▸ submenu (ADR 0052).
    public struct FolderItem: Sendable, Equatable {
        /// The folder it moves the deck into, or nil for None, which takes
        /// it out of any.
        public let folder: String?
        /// Whether it's ticked: the deck is in this folder, or in none for
        /// None.
        public let isTicked: Bool
    }

    /// What OK makes of what a deck's name field holds: the Change Deck
    /// sheet's, or the New Deck sheet's, whichever New Deck… opened it; or
    /// of what the New Folder sheet's two fields hold.
    public enum NewDeckEntry: Sendable, Equatable {
        /// The deck's whole name, its levels cleaned up: in the New Folder
        /// sheet, the folder's name, `::`, and its first deck's.
        case name(String)
        /// A name with no level, blank or only `::`, as the field starts,
        /// which keeps OK off, and which the sheet doesn't call a mistake.
        case blankName
        /// A name OK refuses, and why, for the sheet to say: one whose top
        /// level is one of Default's names, or a folder's name with more
        /// than one level.
        case refused(EngineError)

        /// What OK makes of `text`: the deck's whole name, its levels
        /// cleaned up; a blank name; or a refusal of a name whose top level
        /// is one of Default's, as the engine refuses it.
        init(checking text: String) {
            do throws(EngineError) {
                self = .name(try checkedDeckName(text))
            } catch .blankDeckName {
                self = .blankName
            } catch {
                self = .refused(error)
            }
        }
    }

    /// Every deck of the sidebar's Your Decks section, as last read, in its
    /// order, those in a folder too, in their folder's order: Default first
    /// while it holds cards or is set aside, wherever the queue has it, then
    /// the other decks with cards in the user's reviews, in the order of the
    /// queue new cards come from, as FichaCore keeps it
    /// (`CardsInReviews.decksInQueueOrder`), in the order of their places,
    /// those met in full at theirs too; then the rest in alphabetical order,
    /// and those set aside last, each with its counts, its line and its
    /// title in the sidebar, its name past its folder. `sidebarRows` puts
    /// them in their folders.
    public var deckRows: [DeckRow] {
        let places = Dictionary(placedDecks.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let rows = decks.map { counted in
            DeckRow(
                deck: counted.deck, title: counted.deck.isDefault ? "" : counted.deck.titleInFolder,
                counts: counted.counts, isGrayed: counted.deck.isSetAside, line: deckLines[counted.deck.name])
        }
        // Default, the decks in the queue's order, the rest, and those set
        // aside, each group in its order: the queue's, or the names'.
        func rank(of index: Int) -> (Int, Int, Int) {
            let deck = rows[index].deck
            if deck.isDefault {
                return (0, 0, index)
            }
            if let place = places[deck.name] {
                return (1, place, index)
            }
            return (deck.isSetAside ? 3 : 2, 0, index)
        }
        return rows.indices.sorted { rank(of: $0) < rank(of: $1) }.map { rows[$0] }
    }

    /// A row of the sidebar's Your Decks section (ADR 0052): a deck in no
    /// folder, or a folder with its decks.
    public enum SidebarRow: Sendable, Equatable, Identifiable {
        /// A deck in no folder, Default too.
        case deck(DeckRow)
        /// A folder, with its decks.
        case folder(FolderRow)

        /// What choosing the row lists, which names it among the others.
        public var id: SidebarItem {
            switch self {
            case .deck(let row): row.item
            case .folder(let folder): folder.item
            }
        }

        /// What it offers, in its order: the deck, or the folder and then
        /// its decks.
        public var items: [SidebarItem] {
            switch self {
            case .deck(let row): [row.item]
            case .folder(let folder): [folder.item] + folder.decks.map(\.item)
            }
        }
    }

    /// A folder in the sidebar (ADR 0052): the first level of its decks'
    /// whole names, which holds no cards of its own and no other folder, and
    /// has nothing of its own, no switch, color, emoji or description.
    public struct FolderRow: Sendable, Equatable, Identifiable {
        /// Its name, its decks' first level.
        public let name: String
        /// How many cards its decks list, each once, a card in two of them
        /// too (#622), and how many of those are due.
        public let counts: DeckCounts
        /// Its decks, each titled by its name past the folder, in Your
        /// Decks' order.
        public let decks: [DeckRow]

        /// The folder `name`, with `decks` and `counts`, its cards' counts.
        init(name: String, decks: [DeckRow], counts: DeckCounts) {
            self.name = name
            self.decks = decks
            self.counts = counts
        }

        public var id: String {
            name
        }

        /// What choosing it in the sidebar lists: the cards of its decks.
        public var item: SidebarItem {
            .cards(.folder(name))
        }

        /// Whether its row is grayed: while every deck in it is.
        public var isGrayed: Bool {
            decks.allSatisfy(\.isGrayed)
        }
    }

    /// The sidebar's Your Decks section as folders and decks in none, as last
    /// read, in `deckRows`' order (ADR 0052): a folder sits where the first
    /// of its decks would, one level, with its decks in that order. Its own
    /// name never sorts it: a folder whose decks Lucas is meeting comes
    /// first, as its first deck would.
    public var sidebarRows: [SidebarRow] {
        let rows = deckRows
        var byFolder: [String: [DeckRow]] = [:]
        for row in rows {
            if let folder = row.deck.folder {
                byFolder[folder, default: []].append(row)
            }
        }
        var listed: Set<String> = []
        var sidebar: [SidebarRow] = []
        for row in rows {
            guard let folder = row.deck.folder else {
                sidebar.append(.deck(row))
                continue
            }
            if listed.insert(folder).inserted, let decks = byFolder[folder] {
                let counts = folderCounts[folder] ?? DeckCounts(cards: 0, due: 0)
                sidebar.append(.folder(FolderRow(name: folder, decks: decks, counts: counts)))
            }
        }
        return sidebar
    }

    /// The decks of `counted`, every deck `Engine.decks()` lists, that the
    /// sidebar lists, and so the Change Deck sheet and the Deck field: all
    /// but a deck whose whole name is a folder's, such as Idiomas beside
    /// Idiomas::Inglés, while it holds no card of its own and isn't among
    /// `madeInWindow`, the decks the window made, or renamed or moved while
    /// they held no card (`decksMadeInWindow`). Before folders, such a deck
    /// was a parent, which listed its decks' cards (ADR 0052); empty, it would
    /// only stand for the folder. Its row stays, with what it has of its own,
    /// and syncs as it did; it shows again once a card moves in.
    static func listed(_ counted: [CountedDeck], madeInWindow: Set<String>) -> [CountedDeck] {
        let folders = Set(counted.compactMap(\.deck.folder))
        return counted.filter { deck in
            deck.counts.cards > 0 || !folders.contains(deck.deck.name) || madeInWindow.contains(deck.deck.name)
        }
    }

    /// The folders Your Decks lists, as last read, in alphabetical order, as
    /// the Mac sorts text.
    public var folders: [String] {
        Set(decks.compactMap(\.deck.folder)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// The folder `folder` as the sidebar lists it, with its decks; nil
    /// while it doesn't list it.
    public func folderRow(_ folder: String) -> FolderRow? {
        for case .folder(let row) in sidebarRows where row.name == folder {
            return row
        }
        return nil
    }

    /// The deck the window opens on, and goes back to once what the sidebar
    /// chose is gone, as the desktop mock opens on the first of its Your
    /// Decks: the first deck of the queue new cards come from that Your
    /// Decks lists, the one the user is meeting, in the order
    /// `CardsInReviews.decksInQueueOrder` gives, Default too when it's
    /// first there; or else, while no deck holds cards in the user's
    /// reviews, the first deck Your Decks lists; or nil while it lists none.
    var deckToOpenOn: DeckRow? {
        let rows = deckRows
        let inQueue = placedDecks.lazy.compactMap { deck in rows.first { $0.deck.name == deck } }
        return inQueue.first ?? rows.first
    }

    /// Whether the sidebar's folder `folder` is open, showing its decks. Each
    /// starts open.
    public func isFolderOpen(_ folder: String) -> Bool {
        !closedFolders.contains(folder)
    }

    /// Opens the sidebar's folder `folder`, or closes it when `isOpen` is
    /// false. Closing it while one of its decks is chosen chooses the folder
    /// instead, as Finder does, so the sidebar never keeps a row it hides
    /// selected, which drew it over the rows below the folder.
    public mutating func setFolderOpen(_ isOpen: Bool, _ folder: String) {
        if isOpen {
            closedFolders.remove(folder)
        } else {
            closedFolders.insert(folder)
            if case .cards(.deck(let deck))? = sidebarItem, Deck.folder(of: deck) == folder {
                choose(.cards(.folder(folder)))
            }
        }
    }

    /// What the menu of the deck `deck` offers, by its whole name, or
    /// Default's by `Deck.defaultName`, while the sidebar lists it; nil
    /// otherwise.
    public func menu(forDeck deck: String) -> DeckMenu? {
        guard let counted = decks.first(where: { $0.deck.name == deck }) else { return nil }
        let listed = counted.deck
        return DeckMenu(
            deck: listed, colorItems: ColorItem.items(forOwn: [listed.color]), canShare: counted.counts.cards > 0,
            folderItems: ([nil] + folders).map { FolderItem(folder: $0, isTicked: $0 == listed.folder) })
    }

    /// The deck `deck`, by its whole name, or Default by
    /// `Deck.defaultName`, as the sidebar lists it, with what it has of its
    /// own; nil while it doesn't list it.
    func listedDeck(_ deck: String) -> Deck? {
        decks.first { $0.deck.name == deck }?.deck
    }

    /// The menu of the deck the sidebar chose, which the Actions menu above
    /// the grid offers, the keyboard's way to a deck's menu: nil while the
    /// sidebar chose something else. While Lucas edits a card, it stays,
    /// waiting with the grid, so the grid doesn't move.
    public var chosenDeckMenu: DeckMenu? {
        guard case .cards(.deck(let deck)) = sidebarItem else { return nil }
        return menu(forDeck: deck)
    }

    /// Chooses Set Aside in the menu of the deck `deck`, or the Set Aside
    /// button, or Put Back, beside the Actions menu above its cards: sets it
    /// aside, or undoes it while it's ticked, and reads the cards again, or
    /// records why it couldn't.
    public mutating func chooseSetAside(onDeck deck: String) {
        guard let menu = menu(forDeck: deck) else { return }
        if menu.isSetAsideTicked {
            changeOwnDeck(as: .stopSettingAside(deck: deck)) { engine throws(EngineError) in
                try engine.stopSettingAside(deck: deck)
            }
        } else {
            changeOwnDeck(as: .setAside(deck: deck)) { engine throws(EngineError) in try engine.setAside(deck: deck) }
        }
    }

    /// Chooses `color` in the Color submenu of the deck `deck`'s menu, or
    /// None when it's nil: gives the deck that color, or takes its own away,
    /// and reads the cards again, or records why it couldn't.
    public mutating func chooseColor(_ color: TagColor?, onDeck deck: String) {
        guard listedDeck(deck) != nil else { return }
        changeOwnDeck(as: .setDeckColor(deck: deck)) { engine throws(EngineError) in
            try engine.setColor(color, ofDeck: deck)
        }
    }

    /// Asks which emoji the deck `deck` gets, in the emoji sheet, after
    /// Emoji… in its menu, while the sidebar lists it.
    public mutating func askForEmoji(onDeck deck: String) {
        guard let listed = listedDeck(deck) else { return }
        question = .deckEmoji(listed)
    }

    /// Gives `deck`, the deck the window asks about, `emoji`, or takes its
    /// own away when it's nil, and reads the cards again; or records why it
    /// couldn't. Whether it did.
    mutating func setEmoji(_ emoji: Emoji?, of deck: Deck) -> Bool {
        changeOwnDeck(as: .setDeckEmoji(deck: deck.name)) { engine throws(EngineError) in
            try engine.setEmoji(emoji, ofDeck: deck.name)
        }
    }

    /// Does `work`, the engine's part of an action on what a deck has of its
    /// own, its switch, color or emoji, and reads the cards again, or records
    /// why it couldn't, as `action`. Whether it did.
    @discardableResult
    private mutating func changeOwnDeck(as action: FailedAction, _ work: (Engine) throws(EngineError) -> Void)
        -> Bool
    {
        guard perform(action, work) else { return false }
        readAgain()
        return true
    }

    /// What Change Deck… asks, while it asks.
    public var deckChange: DeckChange? {
        guard case .changeDeck(let change) = question else { return nil }
        return change
    }

    /// The list the Change Deck sheet offers, in either mode, while it asks: Default first,
    /// always, then every deck the sidebar lists, and those Lucas named with
    /// New Deck… there, by name. Empty while the window asks no such thing.
    public var deckChoices: [DeckRow] {
        guard case .changeDeck(let change) = question else { return [] }
        return decksToChoose(adding: change.newDecks)
    }

    /// The decks the Change Deck sheet and the Deck field offer, by name, as
    /// `Engine.decks()` sorts them, each titled by its whole name: Default
    /// first, always, then every deck the sidebar lists, and `named`, decks
    /// New Deck… may have named, each with nothing of its own and no cards.
    func decksToChoose(adding named: [String]) -> [DeckRow] {
        let counted = Dictionary(decks.map { ($0.deck.name, $0) }, uniquingKeysWith: { first, _ in first })
        let names = sortedDeckNames(decks.map(\.deck.name) + named, withDefault: true)
        return deckList(of: names.map { counted[$0] ?? .empty($0) }, named: \.deck.name) { counted, title in
            DeckRow(
                deck: counted.deck, title: title, counts: counted.counts, isGrayed: counted.deck.isSetAside, line: nil)
        }
    }

    /// The decks a pop-up of decks offers while it holds `held`, before New
    /// Deck…, in their order, as `decksToChoose(adding:)` lists them with
    /// `held`, which New Deck… may have named: a card's Deck field's.
    func decksToPick(holding held: String) -> [Deck] {
        decksToChoose(adding: [held]).map(\.deck)
    }

    /// Asks which deck the selected cards the grid lists move to, in the
    /// Change Deck sheet, which starts on the deck they leave, the one the
    /// sidebar shows when every card is in it, or else the one they all live
    /// in (#622), while Change Deck… is offered.
    public mutating func askToChangeDeck() {
        guard actions.contains(.changeDeck) else { return }
        let rows = selectedRows
        let shown = selectedDeck.flatMap { shown in rows.allSatisfy { $0.card.decks.contains(shown) } ? shown : nil }
        let decks = Set(rows.map(\.card.deck))
        question = .changeDeck(
            DeckChange(
                cards: rows, chosenDeck: shown ?? (decks.count == 1 ? decks.first : nil), newDecks: [],
                isNamingNewDeck: false))
    }

    /// Asks which deck the selected cards the grid lists are put in too, in
    /// the Change Deck sheet's add mode, on no deck at the start, while Add
    /// to Deck… is offered (#622).
    public mutating func askToAddToDeck() {
        guard actions.contains(.addToDeck) else { return }
        question = .changeDeck(
            DeckChange(cards: selectedRows, chosenDeck: nil, newDecks: [], isNamingNewDeck: false, mode: .add))
    }

    /// Takes the deck the sidebar shows out of each selected card's decks,
    /// while Remove from This Deck is offered, each card staying in its
    /// other decks, its home moving to the first of them when it was its
    /// home, and reads the cards again, or records why it couldn't (#622).
    public mutating func removeFromThisDeck() {
        guard actions.contains(.removeFromThisDeck), let deck = selectedDeck else { return }
        let cardIDs = Set(selectedRows.map(\.id))
        let done = perform(.removeFromThisDeck(cardCount: cardIDs.count)) { engine throws(EngineError) in
            try engine.removeFromDeck(cardIDs, deck: deck)
        }
        if done {
            readAgain()
        }
    }

    /// Chooses the deck `deck` in the Change Deck sheet's list, while it
    /// offers it, which Move then moves the cards to, or Add puts them in.
    public mutating func chooseInDeckChange(_ deck: String) {
        guard case .changeDeck(var change) = question, deckChoices.contains(where: { $0.id == deck }) else {
            return
        }
        change.chosenDeck = deck
        question = .changeDeck(change)
    }

    /// Asks for a new deck's name, in the Change Deck sheet, after New
    /// Deck… there.
    public mutating func askForNewDeck() {
        guard case .changeDeck(var change) = question else { return }
        change.isNamingNewDeck = true
        question = .changeDeck(change)
    }

    /// What OK makes of `text`, what the name field holds after New Deck…,
    /// in the Change Deck sheet, or in the New Deck sheet a Deck field opens
    /// (`CardsWindowDeckField.swift`) or the sidebar does: the deck's whole
    /// name, its levels cleaned up; a blank name, as the field starts, which
    /// keeps OK off; or a refusal of a name whose top level is one of
    /// Default's, as the engine refuses it. Nil while the window asks for no
    /// new deck's name.
    public func newDeckEntry(_ text: String) -> NewDeckEntry? {
        switch question {
        case .changeDeck(let change): guard change.isNamingNewDeck else { return nil }
        case .newDeck, .makeDeck: break
        default: return nil
        }
        return NewDeckEntry(checking: text)
    }

    /// What OK makes of what the New Folder sheet's fields hold, `folder`,
    /// the folder's name, and `deck`, its first deck's, as a folder exists
    /// through its decks alone (ADR 0052): the deck's whole name in the
    /// folder; a blank name, while either field is blank, as they start,
    /// which keeps OK off; or a refusal of a folder's name with more than one
    /// level, or of one of Default's names. Nil while the window asks for no
    /// new folder.
    public func newFolderEntry(folder: String, deck: String) -> NewDeckEntry? {
        guard question == .makeFolder else { return nil }
        do throws(EngineError) {
            let folder = try checkedFolderName(folder)
            guard TagPath.normalized(deck) != nil else { return .blankName }
            return NewDeckEntry(checking: folder + TagPath.separator + deck)
        } catch .blankFolderName {
            return .blankName
        } catch {
            return .refused(error)
        }
    }

    /// Asks for a new folder's name and its first deck's, in the New Folder
    /// sheet, after New Folder… in the sidebar: its button beside New Deck…
    /// at the sidebar's foot, or the menu of the Your Decks title.
    public mutating func askToMakeFolder() {
        question = .makeFolder
    }

    /// Chooses OK in the New Folder sheet, whose fields hold `folder` and
    /// `deck`: makes the deck in the folder, with no card, as New Deck…
    /// makes one (`makeDeck(named:)`), last in the queue, with no How fast?
    /// (#662). A deck already listed is chosen. While OK doesn't take them, as
    /// `newFolderEntry(folder:deck:)` says, it does nothing, and the sheet
    /// says why.
    public mutating func chooseNewFolder(folder: String, deck: String) {
        guard case .name(let name)? = newFolderEntry(folder: folder, deck: deck) else { return }
        makeDeck(named: name, as: .makeFolder)
        askForTheFichaDeckAskedToAdd()
    }

    /// Asks for a new deck's name, in the New Deck sheet, after New Deck… in
    /// the sidebar: its button at the sidebar's foot, ⇧⌘N, or the menu of the
    /// Your Decks title. The deck goes where its name says, in no folder for a
    /// name of one level, whatever the sidebar chose. The sheet says where it
    /// goes in the queue, with Put it first unticked (`newDeckSheet`).
    public mutating func askToMakeDeck() {
        question = .makeDeck
        newDeckAsked = NewDeckSheet(decksAhead: decksAheadOfANewDeck(), putsFirst: false)
    }

    /// The New Deck sheet after New Deck… in the sidebar (#662): where the
    /// new deck goes in the queue new cards come from, and Put it first. Its
    /// button says Create, since it makes the deck, while the New Deck
    /// sheet a card's Deck field opens, which has none of this, says OK.
    public struct NewDeckSheet: Sendable, Equatable {
        /// The decks with new cards ahead of the new deck in the queue, in
        /// its order, the first the one the user is meeting now: "Goes after
        /// Arte." A new deck, with no card, goes last.
        public let decksAhead: [String]
        /// Whether Put it first is ticked: unticked as the sheet opens.
        public internal(set) var putsFirst: Bool

        /// Whether the sheet says where the deck goes, and offers Put it
        /// first: while some deck with new cards is ahead of it.
        public var offersPutItFirst: Bool {
            !decksAhead.isEmpty
        }
    }

    /// The New Deck sheet, while the window asks for a new deck's name after
    /// New Deck… in the sidebar.
    public var newDeckSheet: NewDeckSheet? {
        guard question == .makeDeck else { return nil }
        return newDeckAsked
    }

    /// Ticks the New Deck sheet's Put it first, or unticks it when `isFirst`
    /// is false, while it's offered: Create then puts the deck first in the
    /// queue, as `ficha deck queue --first` does.
    public mutating func putNewDeckFirst(_ isFirst: Bool) {
        guard var sheet = newDeckSheet, sheet.offersPutItFirst else { return }
        sheet.putsFirst = isFirst
        newDeckAsked = sheet
    }

    /// The decks with new cards, in the queue's order, as the window reads
    /// it with its active hours: those a new deck, with no card, goes after.
    /// When the queue can't be read, none, so the New Deck sheet says
    /// nothing of where the deck goes, and says why in the log.
    private func decksAheadOfANewDeck() -> [String] {
        do throws(EngineError) {
            let settings = try engine.cardsWindowQueueSettings(activeHours: activeHours)
            return try engine.queue(settings).map(\.deck)
        } catch {
            logger.error(
                "Couldn't read the queue for the New Deck sheet: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// Chooses OK after New Deck…, whose name field holds `text`: the
    /// sheet's list holds the deck, and chooses it, for Move to make it as it moves the cards there; in the
    /// New Deck sheet, the Deck field it was asked from holds the deck
    /// (`CardsWindowDeckField.swift`), or, when the sidebar asked, Create
    /// makes the deck at once (`makeDeck(named:)`). A deck already listed is
    /// chosen. While OK doesn't take `text`, as `newDeckEntry(_:)` says, it
    /// does nothing, and the sheet says why.
    public mutating func chooseNewDeck(_ text: String) {
        guard case .name(let name)? = newDeckEntry(text) else { return }
        switch question {
        case .newDeck(let fields):
            question = nil
            putInDeckField(name, fields)
        case .makeDeck:
            makeDeck(named: name, as: .makeDeck)
        case .changeDeck(var change):
            if !change.newDecks.contains(name) {
                change.newDecks.append(name)
            }
            change.chosenDeck = name
            change.isNamingNewDeck = false
            question = .changeDeck(change)
        default:
            return
        }
        askForTheFichaDeckAskedToAdd()
    }

    /// Makes the deck `name`, a name OK or Create takes, with no card, which
    /// the sidebar asked for, for `action`, New Deck… or New Folder…, with no
    /// How fast?, since a deck with no card has nothing to meet (#662, ADR
    /// 0055): last in the queue, where a deck takes its own turn, a deck in a
    /// folder too, or first, as `ficha deck queue --first` puts it, when the
    /// New Deck sheet's Put it first is ticked and the sidebar didn't list
    /// it before. It opens its folder, if any, so it shows, leaves the
    /// sidebar where it was, and reads the cards again; or records why it
    /// couldn't and goes on asking. One of Ficha's decks the review panel
    /// asked for meanwhile waits until the deck is made, as
    /// `chooseNewDeck(_:)` asks for it then.
    private mutating func makeDeck(named name: String, as action: FailedAction) {
        let putsFirst = action == .makeDeck && listedDeck(name) == nil && newDeckSheet?.putsFirst == true
        let done = perform(action) { engine throws(EngineError) in
            try engine.makeDeck(named: name)
            if putsFirst {
                try engine.moveInQueue(deck: name, to: .first)
            }
        }
        guard done else { return }
        question = nil
        newDeckAsked = nil
        decksMadeInWindow.insert(name)
        if let folder = Deck.folder(of: name) {
            closedFolders.remove(folder)
        }
        readAgain()
    }

    /// Goes back from the name New Deck… asked for, which Lucas cancelled,
    /// to the Change Deck sheet's list.
    public mutating func cancelNewDeck() {
        guard case .changeDeck(var change) = question else { return }
        change.isNamingNewDeck = false
        question = .changeDeck(change)
    }

    /// Chooses Move in the Change Deck sheet: moves the cards it asks about
    /// to the deck it has chosen, out of the deck the sidebar shows, or
    /// their homes, as `Engine.changeDeck(of:to:from:)` says; or, in its add
    /// mode, chooses Add: puts them in that deck too (#622). Either makes a
    /// deck New Deck… named, and reads the cards again; or records why it
    /// couldn't and goes on asking. While no deck is chosen, it does
    /// nothing.
    public mutating func changeDeck() {
        guard case .changeDeck(let change) = question, let deck = change.chosenDeck else { return }
        let cardIDs = Set(change.cards.map(\.id))
        let shown = selectedDeck
        let done: Bool
        switch change.mode {
        case .move:
            done = perform(.changeDeck(cardCount: cardIDs.count)) { engine throws(EngineError) in
                try engine.changeDeck(of: cardIDs, to: deck, from: shown)
            }
        case .add:
            done = perform(.addToDeck(cardCount: cardIDs.count)) { engine throws(EngineError) in
                try engine.addToDeck(cardIDs, deck: deck)
            }
        }
        if done {
            question = nil
            readAgain()
        }
        askForTheFichaDeckAskedToAdd()
    }

    /// Reads what the row of each deck the sidebar lists says under its
    /// title, as last read, from where it stands now and the queue new cards
    /// come from, with the pace the database holds and the window's active
    /// hours, and the decks' order in it, which the sidebar lists them in;
    /// and the hour Ficha's day starts at, among the same settings, which the
    /// detail's words count days by.
    mutating func readDeckLines() throws(EngineError) {
        let settings = try engine.cardsWindowQueueSettings(activeHours: activeHours)
        let lines = try engine.deckLines(of: listedDecks, with: settings)
        deckLines = lines.lines
        placedDecks = lines.places
        dayStartsAtHour = settings.dayStartsAtHour
    }

    /// The decks the sidebar lists, as last read, in `Engine.decks()`'s
    /// order, those in a folder too: each takes its own turn in the queue
    /// (ADR 0052).
    var listedDecks: [Deck] {
        decks.map(\.deck)
    }
}

extension Engine {
    /// The settings the Cards window reads the queue new cards come from
    /// with: those that decide progress, the pace among them, as the
    /// database holds them, `activeHours`, Settings' on this device, as the
    /// review panel's settings hold them, so today's new cards end when they
    /// do, and Ficha's own for the rest, which the queue doesn't read.
    func cardsWindowQueueSettings(activeHours: ActiveHours) throws(EngineError) -> ReviewSettings {
        var settings = ReviewSettings.defaults
        settings.progress = try progressSettings()
        settings.activeHours = activeHours
        return settings
    }

    /// What the rows of `decks` say under their titles in the Cards window's
    /// sidebar (#491), by their whole
    /// names, now, in one read: out of every card, whatever its standing, how
    /// many of each deck's are met, as `CardsInReviews.metCards(in:)` says;
    /// which decks are met in full, as `CardsInReviews.decksMetInFull` says,
    /// each with the days from when its first card came in to when its last
    /// way was met, each way met at its first entry; and the queue new cards
    /// come from, with `settings`' pace, as `queue(_:)` reads it, with its
    /// finish dates as they read by the engine's calendar; and the decks
    /// with cards in the user's reviews, by their whole names, in that
    /// queue's order, those met in full at their places, as
    /// `CardsInReviews.decksInQueueOrder` says.
    fileprivate func deckLines(of decks: [Deck], with settings: ReviewSettings) throws(EngineError)
        -> (lines: [String: CardsWindowState.DeckRow.Line], places: [String])
    {
        let now = time.now
        return try read { db in
            let log = try logEntries(in: db)
            let met = CardsInReviews.metCards(in: log)
            var metAt: [CardWay: Date] = [:]
            for entry in log {
                let way = CardWay(cardID: entry.cardID, way: entry.way)
                metAt[way] = min(metAt[way] ?? entry.answeredAt, entry.answeredAt)
            }
            let cards = try allCards(in: db)
            let counts = metCounts(of: cards, met: met)
            var cameIn: [String: Date] = [:]
            var lastMet: [String: Date] = [:]
            // A card in several decks counts in each (#622).
            for card in cards {
                for deck in card.decks {
                    cameIn[deck] = min(cameIn[deck] ?? card.createdAt, card.createdAt)
                    for way in [Way.frontFirst, .backFirst] {
                        if let at = metAt[CardWay(cardID: card.id, way: way)] {
                            lastMet[deck] = max(lastMet[deck] ?? at, at)
                        }
                    }
                }
            }
            let dayStartsAtHour = settings.dayStartsAtHour
            /// Ficha's days `deck` took to be met in full (ADR 0045), counting
            /// the day its first card came in and the day its last way was
            /// met: nil without both, or when the log's last first entry
            /// comes before the first card, as an import's reviews from Anki
            /// can.
            func daysToMeet(_ deck: String) -> Int? {
                guard let first = cameIn[deck], let last = lastMet[deck] else {
                    return nil
                }
                let start = calendar.calendarDay(ofFichasDayOf: first, startingAt: dayStartsAtHour)
                let end = calendar.calendarDay(ofFichasDayOf: last, startingAt: dayStartsAtHour)
                guard let days = calendar.dateComponents([.day], from: start, to: end).day, days >= 0 else {
                    return nil
                }
                return days + 1
            }
            let inReviews = try cardsThatShowUp(in: db).inReviews
            let metInFull = inReviews.decksMetInFull
            let queue = settings.queue(of: inReviews, now: now, calendar: calendar)
            var lines: [String: CardsWindowState.DeckRow.Line] = [:]
            for deck in decks {
                let count = counts[deck.name, default: (0, 0)]
                let place = queue.firstIndex { $0.deck == deck.name }
                let finishDate = place.flatMap { queue[$0].finish }
                let finish = finishDate?.wording(now: now, dayStartsAtHour: dayStartsAtHour, calendar: calendar)
                let line: CardsWindowState.DeckRow.Line =
                    if count.of == 0 {
                        .noCards
                    } else if deck.isSetAside {
                        .setAside(met: count.met, of: count.of)
                    } else if metInFull.contains(deck.name) {
                        .metThemAll(cards: count.of, days: daysToMeet(deck.name))
                    } else if let finish {
                        place == 0 ? .first(met: count.met, of: count.of, finish: finish) : .next(finish: finish)
                    } else {
                        .progress(met: count.met, of: count.of)
                    }
                lines[deck.name] = line
            }
            return (lines: lines, places: inReviews.decksInQueueOrder)
        }
    }
}

/// How many cards each deck has, and how many of them are met, by its whole
/// name, or `""` for Default, out of `cards`, every card whatever its
/// standing, a card in several decks in each (#622), and `met`, the cards
/// met, as `CardsInReviews.metCards(in:)` says: "9 of 14", as a deck's row in
/// the Cards window and the menu's deck line (`DeckInProgress.swift`) count
/// them.
func metCounts(of cards: [Card], met: Set<Int64>) -> [String: (met: Int, of: Int)] {
    var counts: [String: (met: Int, of: Int)] = [:]
    for card in cards {
        for deck in card.decks {
            counts[deck, default: (0, 0)].of += 1
            counts[deck, default: (0, 0)].met += met.contains(card.id) ? 1 : 0
        }
    }
    return counts
}

extension CardsWindowState.DeckRow: DeckInList {}

extension CountedDeck {
    /// The deck `name`, with nothing of its own, which counts no card.
    fileprivate static func empty(_ name: String) -> CountedDeck {
        CountedDeck(deck: Deck(name: name), counts: DeckCounts(cards: 0, due: 0))
    }
}
