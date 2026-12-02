import FichaCore
import Foundation
internal import GRDB

// Renaming a deck (ADR 0024), which moves it too, as its whole name carries
// its folder (ADR 0052): the Cards window's Rename…, Move to Folder ▸ and its
// drops in the sidebar, a folder's Rename… and Delete Folder…, and the
// `ficha` CLI. A deck's name is how its cards name it and the `deck` table's
// key, so renaming one moves every card in it, its home or another of its
// decks (#622), and moves its row: the old row is deleted and a new one
// written, which sync as a deck's rows do, and each card records a change to
// its decks, whose latest change wins (ADR 0017). The deck alone moves: a deck whose name starts with its own is
// another deck. The rename is also recorded as a change to the deck, which
// reaches the cards the user's other devices hold that don't sync
// (`DeckChanges.swift`), as a deletion is (`DeletingDecks.swift`). A folder
// has nothing to rename of its own: renaming it renames each of its decks,
// and deleting it renames each to its name past the folder, as one write.

extension Engine {
    /// Renames the deck `deck` to `newName`, its levels cleaned up as
    /// `makeDeck(named:)` cleans them up, in one write: each card in it, its
    /// home or another of its decks, is in the new name instead, keeping its
    /// progress, its review log and its tags, and a card in both comes once
    /// (#622); and its row of the `deck` table moves to the new name with
    /// what it has of its own, its switch, color, emoji, description, choice
    /// to sync and place in the queue, made on this device. A name with more
    /// than one level puts it in the folder its first level names. Onto a
    /// name that exists, as a row has it or a card lives in it, the two join,
    /// as in Anki: the deck there keeps exactly what it had of its own, which
    /// may be nothing, as the moved deck's row is dropped. The rename reaches
    /// every card on the user's other devices, those that don't sync too, as
    /// a change to the deck. Returns the deck's new name; renaming it to its
    /// own name changes nothing. Refuses renaming Default, or a deck that
    /// isn't there, and a name `makeDeck(named:)` refuses.
    @discardableResult
    public func renameDeck(_ deck: String, to newName: String) throws(EngineError) -> String {
        let name = try checkedDeckName(renaming: deck, to: newName)
        try write { db in
            try checkDeckToChange(deck, in: db)
            if name != deck {
                try makeDeckRename(deck, to: name, in: db)
            }
        }
        return name
    }

    /// Moves the deck `deck` into the folder `folder`, or out of any when
    /// it's nil, as Move to Folder ▸ does, and dropping it on a folder in the
    /// Cards window's sidebar, or on the Your Decks section's title: it's
    /// renamed `<folder>::<its name past its folder>`, or its name past its
    /// folder in none, as `renameDeck(_:to:)` renames it. Returns its new
    /// name, which is its name when it's in `folder` already, which changes
    /// nothing. Refuses what `renameDeck(_:to:)` refuses, a folder's name
    /// `renameFolder(_:to:)` refuses, a new name another deck has, which the
    /// two would join under, and, out of any folder, what
    /// `checkedNameOutOfFolder(_:)` refuses: rename one first.
    @discardableResult
    public func moveDeck(_ deck: String, toFolder folder: String?) throws(EngineError) -> String {
        guard deck != Deck.defaultName else {
            throw .defaultDeckStays
        }
        let name: String
        if let folder {
            name = try checkedDeckName(Deck.wholeName(deck, inFolder: try checkedFolderName(folder)))
        } else {
            name = try checkedNameOutOfFolder(deck)
        }
        try write { db in
            try checkDeckToChange(deck, in: db)
            guard name != deck else { return }
            guard !(try decksThatExist(apartFrom: deck, in: db)).contains(name) else {
                throw EngineError.deckNameTaken(name)
            }
            try makeDeckRename(deck, to: name, in: db)
        }
        return name
    }

    /// Renames the folder `folder` to `newName`, cleaned up as a deck's level
    /// is, in one write: each of its decks is renamed, as `renameDeck(_:to:)`
    /// renames it, to its name past the folder under the new one, joining the
    /// folder of that name, if any. Returns the folder's new name; renaming
    /// it to its own name, or a folder no deck is in, changes nothing.
    /// Refuses a blank name, one with more than one level, as a folder holds
    /// no folder, and one of Default's names; and a new name of one of its
    /// decks another deck has, which the two would join under: rename one
    /// first.
    @discardableResult
    public func renameFolder(_ folder: String, to newName: String) throws(EngineError) -> String {
        let name = try checkedFolderName(newName)
        guard name != folder else { return name }
        try write { db in
            try moveDecks(ofFolder: folder, in: db) { Deck.wholeName($0, inFolder: name) }
        }
        return name
    }

    /// Deletes the folder `folder`, in one write: each of its decks leaves
    /// it, renamed to its name past the folder, as `renameDeck(_:to:)`
    /// renames it, so "Arte::Pintura" becomes "Pintura". It deletes no deck
    /// and no card. A folder no deck is in changes nothing. Checks every deck
    /// first, and changes nothing when one would be refused: a new name
    /// another deck has, which the two would join under, and what
    /// `checkedNameOutOfFolder(_:)` refuses, such as "Arte::Barroco::Italia",
    /// which would make a folder of Barroco: rename it first.
    public func deleteFolder(_ folder: String) throws(EngineError) {
        try write { db in
            try moveDecks(ofFolder: folder, in: db) { (deck: String) throws(EngineError) -> String in
                try checkedNameOutOfFolder(deck)
            }
        }
    }
}

/// The whole name the deck `deck` takes out of its folder, its name past the
/// folder, cleaned up as `checkedDeckName(_:)` cleans it up, or its own when
/// it's in none; or an error when that name would have more than one level,
/// as a deck out of a folder would make a folder of its second level, or
/// would be one of Default's names: the user renames it first (ADR 0052).
func checkedNameOutOfFolder(_ deck: String) throws(EngineError) -> String {
    guard TagPath.levels(of: deck).count <= 2 else {
        throw .deckWithLevelsLeavingFolder(deck)
    }
    do throws(EngineError) {
        return try checkedDeckName(Deck.wholeName(deck, inFolder: nil))
    } catch .defaultDeckName where Deck.folder(of: deck) != nil {
        throw .deckNamedAsDefaultLeavingFolder(deck)
    }
}

/// `name`, a folder's name as the user gives it, cleaned up as a deck's level
/// is: or an error when it's blank, when it has more than one level, as a
/// folder holds decks and no folder, or when it's one of the names Default
/// goes by, as `checkedDeckName(_:)` refuses a deck's top level.
func checkedFolderName(_ name: String) throws(EngineError) -> String {
    guard let name = TagPath.normalized(name) else {
        throw .blankFolderName
    }
    guard TagPath.levels(of: name).count == 1 else {
        throw .folderNameWithLevels(name)
    }
    return try checkedDeckName(name)
}

/// Renames each deck in the folder `folder` to the name `renamed` gives it,
/// as the user does on this device, in the write `db`, as
/// `makeDeckRename(_:to:in:)` renames it; or refuses, renaming none, a name
/// `checkedDeckName(_:)` refuses, and a name another deck has, which the two
/// would join under.
private func moveDecks(
    ofFolder folder: String, in db: Database, renamed: (String) throws(EngineError) -> String
) throws {
    let existing = try decksThatExist(apartFrom: Deck.defaultName, in: db)
    let moving = existing.filter { Deck.folder(of: $0) == folder }.sorted()
    var renames: [(old: String, new: String)] = []
    for old in moving {
        let new = try checkedDeckName(renamed(old))
        guard new == old || !existing.contains(new) else {
            throw EngineError.deckNameTaken(new)
        }
        renames.append((old, new))
    }
    for (old, new) in renames where new != old {
        try makeDeckRename(old, to: new, in: db)
    }
}

/// The name the deck `deck` takes when it's renamed `newName`: `newName` with
/// its levels cleaned up as `checkedDeckName(_:)` cleans them up; or an error
/// when `deck` is Default, which is never renamed, or when
/// `checkedDeckName(_:)` refuses `newName`.
func checkedDeckName(renaming deck: String, to newName: String) throws(EngineError) -> String {
    guard deck != Deck.defaultName else {
        throw .defaultDeckStays
    }
    return try checkedDeckName(newName)
}

/// Renames the deck `deck` to `name`, which differs, as the user does on this
/// device, in the write `db`: its row moves, made on this device
/// (`moveRows(ofDeck:to:among:markingMadeHere:in:)`), the cards in it, its
/// home or another of their decks, move along (#622), and the rename is
/// recorded as a change to the deck, which reaches the user's other devices.
private func makeDeckRename(_ deck: String, to name: String, in db: Database) throws {
    try moveRows(ofDeck: deck, to: name, among: nil, markingMadeHere: true, in: db)
    for card in try cardsIn(deck: deck, in: db) {
        let renamed = card.decks(renaming: deck, to: name)
        try setDecks(of: card.id, home: renamed.home, alsoIn: renamed.alsoIn, in: db)
    }
    try recordDeckChange(.rename(deck, to: name), in: db)
}

/// The deck `held`, by its whole name, once the deck `deck` is renamed
/// `name`: `name` when it's `deck`, and as it is otherwise, a deck whose name
/// starts with `deck`'s too (ADR 0052). How what the Cards window holds of
/// decks by name follows a rename.
func deckName(_ held: String, afterRenaming deck: String, to name: String) -> String {
    held == deck ? name : held
}
