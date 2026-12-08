import FichaCore
import Foundation

// Renaming, moving and deleting decks and folders in the Cards window (ADR
// 0024, ADR 0052), as the engine does them (`RenamingDecks.swift`,
// `DeletingDecks.swift`). A deck's menu, in the sidebar and in the Actions
// menu above the grid, which is its keyboard path, offers Rename…, which
// asks for the deck's whole name in the rename sheet, so that a name of more
// than one level puts it in the folder its first level names; Move to
// Folder ▸, which lists the folders and None; and Delete…, which asks first,
// saying how many cards it deletes and how many stay in another deck;
// Default's offers none of them. A
// folder's menu, on its row and in the Actions menu above the grid while the
// sidebar chose it, which is its keyboard path, offers Rename…, which renames
// the first level of each of its decks, and Delete Folder…, which asks first
// and leaves its decks out of any, deleting none. In the sidebar, cards
// dropped on a deck move there, as Change Deck moves them, or, dropped with
// ⌥, are put in it too, as Add to Deck… puts them (#622); a deck dropped on
// a folder, or on a deck in one, moves into that folder, and dropped on the
// Your Decks section's title, out of any. A folder isn't dragged. The window
// follows a deck it holds by name to its new one: the deck the sidebar chose,
// the deck the card form and the editor hold, the one Description… edits, and
// the one the last card was added to; and lets go of one deleted. It does so
// as it reads the cards again, after each change to decks this device applied
// since it last read them (`DeckChangesSince`), whoever made it: the window
// itself, the `ficha` CLI on the same database, or another device, heard in a
// fetch; so that Add or Save never makes a deck again under a name it no
// longer has.

extension CardsWindowState.DeckMenu {
    /// Whether the menu offers Rename…, Move to Folder ▸ and Delete…: for
    /// every deck but Default, which is never renamed, moved or deleted.
    public var offersRenameAndDelete: Bool {
        !deck.isDefault
    }

    /// The menu's items, in its order: only what acts on its deck, Import
    /// Cards… among them, for every deck the user has (#674). New
    /// Deck… and Open Deck… act on no deck, so they're the sidebar's
    /// button, ⇧⌘N and ⌘O, and the Your Decks title's menu
    /// (`CardsWindowState.yourDecksTitleMenu`), never a deck's (#606).
    public var items: [CardsWindowState.DeckMenuItem] {
        let rename: [CardsWindowState.DeckMenuItem] = offersRenameAndDelete ? [.rename, .moveToFolder] : []
        let delete: [CardsWindowState.DeckMenuItem] = offersRenameAndDelete ? [.delete] : []
        return [.setAside] + rename + [.color, .emoji, .description, .importCards, .shareDeck, .statistics] + delete
    }
}

extension CardsWindowState {
    /// An item of a deck's menu, which acts on that deck: on its row in the
    /// sidebar and in the Actions menu above the grid (`DeckMenu.items`).
    public enum DeckMenuItem: Sendable, Hashable, CaseIterable {
        /// Set Aside.
        case setAside
        /// Rename….
        case rename
        /// Move to Folder ▸, a submenu of the folders and None (ADR 0052).
        case moveToFolder
        /// Color.
        case color
        /// Emoji….
        case emoji
        /// Description….
        case description
        /// Import Cards…, which brings a text file's cards, or pasted text's,
        /// into the deck (#674).
        case importCards
        /// Share Deck….
        case shareDeck
        /// Statistics…, which does what the button in its bar does, and
        /// reads Cards… while the Statistics view shows the deck
        /// (`viewLeadsTo(from:)`, #690, #698).
        case statistics
        /// Delete….
        case delete
    }

    /// An item of the menu of the sidebar's Your Decks title, which acts on
    /// no deck.
    public enum YourDecksTitleItem: Sendable, Hashable, CaseIterable {
        /// New Deck…, as the sidebar's New Deck… button and ⇧⌘N do.
        case newDeck
        /// New Folder…, as the sidebar's New Folder… button does.
        case newFolder
        /// Open Deck…, as ⌘O does.
        case openDeck
    }

    /// The items of the menu of the sidebar's Your Decks title, in its
    /// order.
    public static let yourDecksTitleMenu: [YourDecksTitleItem] = [.newDeck, .newFolder, .openDeck]

    /// An item of a folder's menu, on its row in the sidebar and in the
    /// Actions menu above the grid (`FolderBar`), which acts on that folder
    /// (ADR 0052). A folder has nothing of its own, so no Set Aside, Color,
    /// Emoji…, Description… or Share Deck….
    public enum FolderMenuItem: Sendable, Hashable, CaseIterable {
        /// Rename…, which renames each of its decks' first level.
        case rename
        /// Statistics…, which does what the button in its bar does, the
        /// sum of its decks, and reads Cards… while the Statistics view
        /// shows the folder (`viewLeadsTo(from:)`, #690, #698).
        case statistics
        /// Delete Folder…, which asks first, and leaves its decks out of
        /// any.
        case delete
    }

    /// The items of a folder's menu, in its order.
    public static let folderMenu: [FolderMenuItem] = [.rename, .statistics, .delete]

    /// What a folder's menu offers (ADR 0052): in the sidebar, as its row's
    /// context menu, and above the grid while the sidebar chose it, as the
    /// Actions menu, which is how the keyboard reaches it, as a deck's
    /// (`DeckMenu`). The same menu in both places, which acts on the one
    /// folder.
    public struct FolderMenu: Sendable, Equatable {
        /// The folder, by its name.
        public let folder: String

        /// The menu's items, in its order (`folderMenu`).
        public var items: [FolderMenuItem] {
            CardsWindowState.folderMenu
        }
    }

    /// What the menu of the folder `folder` offers, while the sidebar lists
    /// it; nil otherwise.
    public func menu(forFolder folder: String) -> FolderMenu? {
        folderRow(folder) == nil ? nil : FolderMenu(folder: folder)
    }

    /// The menu of the folder the sidebar chose, which the Actions menu above
    /// the grid offers, the keyboard's way to a folder's menu: nil while the
    /// sidebar chose something else.
    public var chosenFolderMenu: FolderMenu? {
        guard case .cards(.folder(let folder)) = sidebarItem else { return nil }
        return menu(forFolder: folder)
    }
}

extension CardsWindowState.DeckRow {
    /// Whether Lucas can drag its row, to drop it on a folder, a deck in one,
    /// or the Your Decks section's title: every deck but Default.
    public var isDraggable: Bool {
        !deck.isDefault
    }
}

extension CardsWindowState {
    /// Asks which name the deck `deck` gets, in the rename sheet, after
    /// Rename… in its menu, while the menu offers it.
    public mutating func askToRenameDeck(_ deck: String) {
        guard let menu = menu(forDeck: deck), menu.offersRenameAndDelete else { return }
        question = .renameDeck(menu.deck)
    }

    /// `text`, what the rename sheet's field holds for the deck `deck`, as OK
    /// takes it: the deck's new whole name, its levels cleaned up, or a
    /// refusal of a blank name, or one whose top level is one of Default's,
    /// as the engine refuses them.
    func deckNameEntry(_ text: String, renaming deck: String) -> RenameEntry {
        do throws(EngineError) {
            return .name(try checkedDeckName(renaming: deck, to: text))
        } catch {
            return .refused(error)
        }
    }

    /// Renames the deck `deck` to `name`, for `action`, and reads the cards
    /// again, the window following it to its new name, and listing it there
    /// while it holds no card (`keepListing(_:as:)`); or records why it
    /// couldn't. Whether it did.
    mutating func renameDeck(_ deck: String, to name: String, as action: FailedAction) -> Bool {
        var newName: String?
        let done = perform(action) { engine throws(EngineError) in
            newName = try engine.renameDeck(deck, to: name)
        }
        if done, let newName {
            keepListing(deck, as: newName)
            readAgain()
        }
        return done
    }

    /// Keeps listing the deck `deck`, which the window renamed or moved to
    /// `newName`, as it lists one New Deck… made (`decksMadeInWindow`): while
    /// it holds no card, or the window made it, so that an empty deck named
    /// as a folder doesn't leave the sidebar the moment Lucas names it so
    /// (#620). Its old name goes. Called before the cards are read again,
    /// while the sidebar still lists it by its old name.
    private mutating func keepListing(_ deck: String, as newName: String) {
        let madeInWindow = decksMadeInWindow.remove(deck) != nil
        let isEmpty = decks.first { $0.deck.name == deck }?.counts.cards == 0
        if madeInWindow || isEmpty {
            decksMadeInWindow.insert(newName)
        }
    }

    /// Asks whether to delete the deck `deck`, with every card in it and in
    /// no other deck, saying what that does on this device, how many cards
    /// stay in another of their decks too (#622), after
    /// Delete… in its menu, while the menu offers it; or records why it
    /// couldn't count them.
    public mutating func askToDeleteDeck(_ deck: String) {
        guard let menu = menu(forDeck: deck), menu.offersRenameAndDelete else { return }
        var deletion: DeckDeletion?
        let counted = perform(.deleteDeck(deck: deck)) { engine throws(EngineError) in
            deletion = try engine.deletion(ofDeck: deck)
        }
        if counted, let deletion {
            question = .deleteDeck(deletion)
        }
    }

    /// Deletes the deck of `deletion`, which the window asked about and Lucas
    /// confirmed, with every card in it and in no other deck, those in
    /// another too staying there (#622), and reads the cards again, the
    /// window letting go of those it deleted; or records why
    /// it couldn't. The dialog hands `deletion` back, as Delete's hands its
    /// cards.
    public mutating func deleteDeck(_ deletion: DeckDeletion) {
        question = nil
        let done = perform(.deleteDeck(deck: deletion.deck)) { engine throws(EngineError) in
            try engine.deleteDeck(deletion.deck)
        }
        if done {
            readAgain()
        }
        askForTheFichaDeckAskedToAdd()
    }

    /// Chooses `folder` in the Move to Folder ▸ submenu of the deck `deck`'s
    /// menu, by its whole name, or None when it's nil (ADR 0052): the deck
    /// moves into the folder, or out of any, as `Engine.moveDeck(_:toFolder:)`
    /// moves it, and the window opens the folder, follows the deck, listing
    /// it while it holds no card (`keepListing(_:as:)`), and reads the cards
    /// again; or records why it couldn't, as for a deck of that
    /// name there already. Whether it moved it: never Default, nor a deck the
    /// sidebar doesn't list, nor one in `folder` already.
    @discardableResult
    public mutating func moveDeck(_ deck: String, toFolder folder: String?) -> Bool {
        guard let listed = listedDeck(deck), !listed.isDefault, listed.folder != folder else { return false }
        var newName: String?
        let done = perform(.moveDeck(deck: deck)) { engine throws(EngineError) in
            newName = try engine.moveDeck(deck, toFolder: folder)
        }
        guard done, let newName else { return false }
        keepListing(deck, as: newName)
        if let folder {
            closedFolders.remove(folder)
        }
        readAgain()
        return true
    }

    /// Asks which name the folder `folder` gets, in the rename sheet, after
    /// Rename… in its menu, while the sidebar lists it.
    public mutating func askToRenameFolder(_ folder: String) {
        guard folderRow(folder) != nil else { return }
        question = .renameFolder(folder)
    }

    /// `text`, what the rename sheet's field holds for a folder, as OK takes
    /// it: the folder's new name, cleaned up, or a refusal of a blank name,
    /// one with more than one level, or one of Default's, as the engine
    /// refuses them.
    func folderNameEntry(_ text: String) -> RenameEntry {
        do throws(EngineError) {
            return .name(try checkedFolderName(text))
        } catch {
            return .refused(error)
        }
    }

    /// Renames the folder `folder` to `name`, as its Rename… and the rename
    /// sheet's OK do: each of its decks' first level becomes `name`, as
    /// `Engine.renameFolder(_:to:)` renames them, and the window follows
    /// the folder, chosen or closed, to its new name and reads the cards
    /// again; or records why it couldn't, as for a deck of a new name there
    /// already. Whether it did.
    @discardableResult
    public mutating func renameFolder(_ folder: String, to name: String) -> Bool {
        let done = perform(.renameFolder(folder: folder)) { engine throws(EngineError) in
            try engine.renameFolder(folder, to: name)
        }
        guard done else { return false }
        if closedFolders.remove(folder) != nil {
            closedFolders.insert(name)
        }
        if sidebarItem == .cards(.folder(folder)) {
            sidebarItem = .cards(.folder(name))
        }
        readAgain()
        return true
    }

    /// Asks whether to delete the folder `folder`, after Delete Folder… in
    /// its menu, while the sidebar lists it: its decks leave it, deleting
    /// no deck and no card.
    public mutating func askToDeleteFolder(_ folder: String) {
        guard let row = folderRow(folder) else { return }
        question = .deleteFolder(row)
    }

    /// Deletes the folder `folder`, which the window asked about and Lucas
    /// confirmed, or which `make render` deletes: each of its decks leaves
    /// it, renamed to its name past the folder, as
    /// `Engine.deleteFolder(_:)` renames them, deleting no deck and no card,
    /// and the window reads the cards again; or records why it couldn't, as
    /// for a deck of a new name there already.
    public mutating func deleteFolder(_ folder: String) {
        if case .deleteFolder = question {
            question = nil
        }
        let done = perform(.deleteFolder(folder: folder)) { engine throws(EngineError) in
            try engine.deleteFolder(folder)
        }
        if done {
            closedFolders.remove(folder)
            readAgain()
        }
        askForTheFichaDeckAskedToAdd()
    }

    /// What Lucas drags onto the sidebar's decks: a card of the grid, by its
    /// id, each of the selected ones when he drags one of them, or a deck's
    /// row, by its whole name.
    public enum Dragged: Sendable, Hashable, Codable {
        case card(CardRow.ID)
        case deck(String)
    }

    /// Drops `dragged`, what Lucas drags, on the sidebar's deck `deck`,
    /// Default too: cards move there, or, with `adding`, a drag with ⌥, are
    /// put in it too, where they are, as Add to Deck… puts them (#622); a
    /// deck goes into its folder, with ⌥ or not. Whether it took the drop,
    /// as `dropCards(_:onDeck:adding:)` and `dropDeck(_:onDeck:)` say, and
    /// never for a drop of cards with a deck, of several decks or of nothing,
    /// which it refuses without a word, as what's dragged goes back.
    @discardableResult
    public mutating func drop(_ dragged: [Dragged], onDeck deck: String, adding: Bool = false) -> Bool {
        switch Self.drop(of: dragged) {
        case .cards(let cardIDs)?: dropCards(cardIDs, onDeck: deck, adding: adding)
        case .deck(let dropped)?: dropDeck(dropped, onDeck: deck)
        case nil: false
        }
    }

    /// Drops `dragged`, what Lucas drags, on the sidebar's folder `folder`:
    /// a deck moves into it, as Move to Folder ▸ moves it. Whether it took
    /// the drop: never for cards, since a folder holds none of its own, nor
    /// for a deck in the folder already, nor for a drop `drop(_:onDeck:)`
    /// refuses.
    @discardableResult
    public mutating func drop(_ dragged: [Dragged], onFolder folder: String) -> Bool {
        guard case .deck(let dropped)? = Self.drop(of: dragged) else { return false }
        return moveDeck(dropped, toFolder: folder)
    }

    /// Drops `dragged`, what Lucas drags, on the Your Decks section's title: a
    /// deck leaves its folder, as None in Move to Folder ▸ does. Whether it
    /// took the drop: never for cards, which go in no deck there, nor for a
    /// deck in no folder, nor for a drop `drop(_:onDeck:)` refuses.
    @discardableResult
    public mutating func dropOnDecksTitle(_ dragged: [Dragged]) -> Bool {
        guard case .deck(let dropped)? = Self.drop(of: dragged) else { return false }
        return moveDeck(dropped, toFolder: nil)
    }

    /// What a drop of `dragged` drops: cards alone, or one deck alone; or nil
    /// for anything else.
    private static func drop(of dragged: [Dragged]) -> Drop? {
        var cardIDs: [CardRow.ID] = []
        var decks: [String] = []
        for item in dragged {
            switch item {
            case .card(let id): cardIDs.append(id)
            case .deck(let deck): decks.append(deck)
            }
        }
        if decks.isEmpty, !cardIDs.isEmpty {
            return .cards(cardIDs)
        }
        if cardIDs.isEmpty, decks.count == 1, let deck = decks.first {
            return .deck(deck)
        }
        return nil
    }

    /// What a drop the sidebar takes drops.
    private enum Drop {
        case cards([CardRow.ID])
        case deck(String)
    }

    /// Drops the cards with the ids `cardIDs`, which Lucas drags from the
    /// grid, on the sidebar's deck `deck`, Default too: those the grid lists
    /// move there, out of the deck the sidebar shows, as Change Deck moves
    /// them, or, `adding`, are put in it too, as Add to Deck… puts them
    /// (#622), in one go, and the window reads the cards again. Whether it
    /// took the drop: not while he edits a card, nor when none of them would
    /// change, as each is in it already, nor when the engine couldn't change
    /// them, which it records.
    private mutating func dropCards(_ cardIDs: [CardRow.ID], onDeck deck: String, adding: Bool) -> Bool {
        guard editing == nil, listedDeck(deck) != nil, case .success(.cards(let rows))? = listing else {
            return false
        }
        let shown = selectedDeck
        /// The deck the card in `row` leaves as it moves: the one the
        /// sidebar shows, when it's one of its decks, or its home.
        func leaving(_ row: CardRow) -> String {
            shown.flatMap { row.card.decks.contains($0) ? $0 : nil } ?? row.card.deck
        }
        let changing = Set(
            rows.filter { row in
                cardIDs.contains(row.id) && (adding ? !row.card.decks.contains(deck) : leaving(row) != deck)
            }
            .map(\.id))
        guard !changing.isEmpty else {
            return false
        }
        let done: Bool
        if adding {
            done = perform(.addToDeck(cardCount: changing.count)) { engine throws(EngineError) in
                try engine.addToDeck(changing, deck: deck)
            }
        } else {
            done = perform(.changeDeck(cardCount: changing.count)) { engine throws(EngineError) in
                try engine.changeDeck(of: changing, to: deck, from: shown)
            }
        }
        if done {
            readAgain()
        }
        return done
    }

    /// Drops the sidebar's deck `deck` on its deck `target`: it moves into
    /// `target`'s folder, as Move to Folder ▸ moves it, the closest to
    /// dropping a deck on a deck before folders, when it went inside it.
    /// Whether it took the drop: never on a deck in no folder, Default too,
    /// as no deck goes inside another (ADR 0052), nor on a deck in its own
    /// folder, which it refuses without a word, as the row goes back; nor
    /// when the engine couldn't move it, which it records.
    private mutating func dropDeck(_ deck: String, onDeck target: String) -> Bool {
        guard let folder = listedDeck(target)?.folder else { return false }
        return moveDeck(deck, toFolder: folder)
    }

    /// Points what the window holds of decks by name at their names after
    /// `changes`, the renames and deletions of decks since it last read the
    /// cards, whoever made them, as it reads them, once it read the decks
    /// (`DeckChangesSince.name(of:)`): the deck the sidebar chose, the deck
    /// the card form holds, and the one Show Card set
    /// aside, the editor's, the one Description… edits, and the one the last
    /// card was added to. A deck deleted lets go: the sidebar chooses
    /// nothing, until the read chooses the deck the window opens on
    /// (`deckToOpenOn`), Description…'s edit ends, the forms' decks go to
    /// the deck a new card starts in, and the editor's and the one the last
    /// card was added to, to Default.
    mutating func follow(_ changes: DeckChangesSince) {
        lastDeckChangeFollowed = changes.last
        guard !changes.new.isEmpty else { return }
        if case .cards(.deck(let chosen)) = sidebarItem {
            sidebarItem = changes.name(of: chosen).map { SidebarItem.cards(.deck($0)) }
        }
        editedDeck = changes.name(of: editedDeck) ?? Deck.defaultName
        describedDeckName = describedDeckName.flatMap(changes.name(of:))
        lastDeckAddedTo = changes.name(of: lastDeckAddedTo) ?? Deck.defaultName
        let startingDeck = deckANewCardStartsIn
        if let formsDeck = cardForm?.draft.deck {
            cardForm?.draft.deck = changes.name(of: formsDeck) ?? startingDeck
        }
        if let setAsideFormsDeck = setAsideCardForm?.draft.deck {
            setAsideCardForm?.draft.deck = changes.name(of: setAsideFormsDeck) ?? startingDeck
        }
    }
}
