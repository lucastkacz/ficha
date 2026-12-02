import FichaCore
import Foundation
internal import GRDB

// Decks (ADR 0024, `GLOSSARY.md`'s Deck, Folder and Default): each card lives
// in one, its home, which it names by the deck's whole name, its levels joined
// by `::` and cleaned up as `TagPath` cleans up a tag's, or by Default's,
// `Deck.defaultName`, and can show in others too, which it names in its
// `alsoIn`, with one progress and one review log (ADR 0052, #622): each of its
// decks lists and counts it, and a folder or a total counts it once. A name with more than one level puts its deck in a
// folder, its first level (ADR 0052): "Idiomas::Inglés" is the deck Inglés in
// the folder Idiomas, and "A::B::C" the deck "B › C" in the folder A. A folder
// exists through its decks' names alone, holds no card and no other folder,
// and has nothing of its own, so the database, sync, a deck's `.ficha` and
// `ficha` know none (`CardsWindowDecks.swift`). A deck whose whole name is
// a folder's, Idiomas beside Idiomas::Inglés, is a deck of its own, and each
// deck stands alone: none takes anything from another. A deck has a row of
// its own in the `deck` table while it exists (`Schema`'s "v31 decks"), so one the user makes
// stays while it has no cards; it holds the deck's switch, color, emoji,
// description (ADR 0044), choice to sync and place in the queue new cards come
// from (ADR 0034), which sync as a tag's do (`SyncedDecks.swift`), and whether
// the user made it on this device, which doesn't: making a deck, or putting
// cards in it, as New Deck…, Change Deck, the card form, `ficha add` and an
// import do, says so, also of a deck this device heard of from another, and
// nothing else does. Default gets its row once something is set on it, and is
// listed only while it holds cards or is set aside, so that it can be put
// back. Under selective sync, a device lists only the decks that sync,
// those it holds cards of and those made on it (`SelectiveSync.swift`).

/// A switch a deck can have on, which changes which of its cards show up
/// (ADR 0011, ADR 0024). A deck has one on at most. Its raw value is how the
/// `deck` table keeps it, so it never changes.
public enum DeckSwitch: String, Sendable {
    /// Kept unread (ADR 0041, #541): a deck a version of Ficha before #541,
    /// or another device, made a priority deck still holds it, as does one
    /// a priority tag became (`TagsIntoDecks.swift`), which the `deck` table
    /// and sync decode and keep, but nothing reads it, so the deck reads as
    /// one with no switch on.
    case priority
    /// Its cards are out of the user's reviews for now, each keeping whether
    /// it's set aside on its own: the deck's alone, never those of a deck
    /// whose name starts with its own (ADR 0052).
    case setAside
}

/// A deck of the user's cards, by its whole name, and what it has of its
/// own: the switch it has on, its color, its emoji and its description, each
/// optional, whether the user chose it to sync, and its place in the queue.
/// It takes nothing from another deck, nor from its folder, which has
/// nothing (ADR 0052).
public struct Deck: Sendable, Hashable {
    /// Default's name, as a card names it and the `deck` table keeps it:
    /// empty, which no name the user types is, since a blank one is refused
    /// (`Engine.makeDeck(named:)`). The app shows Default by a name of its
    /// own, from its String Catalog, as `Deck.defaultNames` lists it.
    public static let defaultName = ""

    /// Its whole name, its levels joined by `::`, as `TagPath` reads it, its
    /// first its folder's when it has more than one, or `defaultName` for
    /// Default.
    public let name: String
    /// The switch it has on, or nil for none: only `.setAside` counts, as
    /// `DeckSwitch.priority` is kept unread.
    public var switchedOn: DeckSwitch?
    /// Its color, or nil for none.
    public var color: TagColor?
    /// Its emoji, or nil for none.
    public var emoji: String?
    /// One or two lines on what it holds, or nil for none (ADR 0044).
    public var description: String?
    /// Whether the user chose it to sync, for selective sync (ADR 0020). A
    /// deck isn't, until the user ticks it.
    public var chosenToSync: Bool
    /// Its place in the queue new cards come from (ADR 0034), where a move
    /// put it, the user's of this deck, or another's that passed it or parted
    /// it from a deck that came in at once, or nil while it takes when its
    /// first card came in. A deck in a folder has its own, as any deck: a
    /// folder takes no place (ADR 0052).
    public var queuePlace: Date?

    public init(
        name: String, switchedOn: DeckSwitch? = nil, color: TagColor? = nil, emoji: String? = nil,
        description: String? = nil, chosenToSync: Bool = false, queuePlace: Date? = nil
    ) {
        self.name = name
        self.switchedOn = switchedOn
        self.color = color
        self.emoji = emoji
        self.description = description
        self.chosenToSync = chosenToSync
        self.queuePlace = queuePlace
    }

    /// Whether it's Default.
    public var isDefault: Bool {
        name == Self.defaultName
    }

    /// The color it shows: its own, or nil for none, as a deck takes none
    /// from another (ADR 0052).
    public var shownColor: TagColor? {
        color
    }

    /// The emoji it shows: its own, or nil for none.
    public var shownEmoji: String? {
        emoji
    }

    /// The folder it sits in, its whole name's first level, or nil for a
    /// deck in none, whose name has one level, and Default (ADR 0052).
    public var folder: String? {
        Self.folder(of: name)
    }

    /// What it's titled in its folder, its whole name past the folder, levels
    /// joined with " › ", as "B › C" for "A::B::C"; or its whole name, written
    /// so, in none (ADR 0052).
    public var titleInFolder: String {
        Self.titleInFolder(of: name)
    }

    /// The folder of the deck named `name`, the first of its levels when it
    /// has more than one, or nil.
    public static func folder(of name: String) -> String? {
        let levels = TagPath.levels(of: name)
        return levels.count > 1 ? levels[0] : nil
    }

    /// The title of the deck named `name` in its folder, as
    /// `titleInFolder` says.
    public static func titleInFolder(of name: String) -> String {
        let levels = TagPath.levels(of: name)
        return levels.count > 1 ? levels.dropFirst().joined(separator: " › ") : TagPath.shown(name)
    }

    /// The whole name of the deck named `name` once it's in `folder`, or in
    /// none for nil: its title in its folder now, its levels kept, under
    /// `folder`'s name, so "Arte::Pintura" goes to "Pintura" out of any, and
    /// "Pintura" to "Arte::Pintura" (ADR 0052).
    public static func wholeName(_ name: String, inFolder folder: String?) -> String {
        let levels = TagPath.levels(of: name)
        let past = levels.count > 1 ? Array(levels.dropFirst()) : levels
        return ((folder.map { [$0] } ?? []) + past).joined(separator: TagPath.separator)
    }

    /// The deck named `name` as the app names it on its own, in a message
    /// too: its whole name, written with " › ", or Default's as the app
    /// shows it.
    public static func shownName(_ name: String) -> String {
        name == defaultName ? defaultShownName : TagPath.shown(name)
    }

    /// Default's name as the app shows it: the key "Default" of the app's
    /// String Catalog, which the app's own sources put there
    /// (`CardsNames.swift`), since Xcode fills the catalog from no package.
    static var defaultShownName: String {
        String(localized: "Default", comment: "The deck a card lives in when it has no other.")
    }

    /// The names Default goes by, which no deck the user makes takes at its
    /// top level: "Default", and its name as the app shows it
    /// (`defaultShownName`), the same while the app is in English alone (ADR
    /// 0036).
    static var defaultNames: [String] {
        ["Default", defaultShownName]
    }

    /// Whether `level`, a level of a deck's name, is one of the names Default
    /// goes by (`defaultNames`), ignoring case and accents, as a user type's
    /// name is compared.
    static func isOneOfDefaultNames(_ level: String) -> Bool {
        defaultNames.contains { UserType.isSameName(level, as: $0) }
    }
}

/// A deck in a list of decks, as `deckList(of:named:_:)` builds them: a
/// `CardsWindowState.DeckRow` in the Cards window's sidebar and the Change
/// Deck sheet, and a `DeckToChoose` in the Sync tab. Each deck stands alone,
/// with no deck inside it (ADR 0052).
public protocol DeckInList {
    /// The deck, with what it has of its own.
    var deck: Deck { get }
    /// What it says: its whole name, written with " › ", or, in a folder of
    /// the sidebar, its name past the folder; nothing for Default, which the
    /// app names from its String Catalog.
    var title: String { get }
}

/// `elements`, each of which `name` names a deck, in their order, each made
/// by `node` from the element and its title, its whole name as
/// `TagPath.shown(_:)` writes it, or nothing for Default: the one builder of
/// the lists of decks the app shows, but for the sidebar's folders, which
/// title a deck by its name past the folder (`CardsWindowDecks.swift`).
func deckList<Element, Node>(
    of elements: [Element], named name: (Element) -> String, _ node: (Element, String) -> Node
) -> [Node] {
    elements.map { element in
        let deck = name(element)
        return node(element, deck == Deck.defaultName ? "" : TagPath.shown(deck))
    }
}

/// A deck's counts, as the Cards window's sidebar shows them.
public struct DeckCounts: Sendable, Equatable {
    /// How many cards the deck lists when it's chosen: those in it, its home
    /// or another of their decks (#622), set-aside ones too (#539); or a
    /// folder's, those of its decks, each once.
    public let cards: Int
    /// How many of those are due now and in the user's reviews.
    public let due: Int

    public init(cards: Int, due: Int) {
        self.cards = cards
        self.due = due
    }
}

/// A deck with its counts, read together, so that every deck has its own.
public struct CountedDeck: Sendable, Equatable {
    /// The deck, with what it has of its own.
    public let deck: Deck
    /// How many cards it lists, and how many of those are due.
    public let counts: DeckCounts

    public init(deck: Deck, counts: DeckCounts) {
        self.deck = deck
        self.counts = counts
    }
}

extension Engine {
    /// Every deck this device lists, by name, as `TagPath.sortedAsTree(_:)`
    /// sorts them, so a folder's decks come together, Default first: every
    /// deck with a row, or under selective sync, while sync is on, those of
    /// them that sync and those made on this device; and every deck a card
    /// is in, its home or another, set-aside cards too; each with what it has
    /// of its own; and Default only while it holds cards or is set aside, so
    /// that it can be put back. A folder is no deck, so a name's first level is listed only
    /// when it's a deck of its own too (ADR 0052).
    public func decks() throws(EngineError) -> [Deck] {
        try read { db in
            let own = try OwnDecks(in: db)
            return try listedDeckNames(of: own, livedInBy: allCards(in: db), in: db).map(own.deck)
        }
    }

    /// Every deck `decks()` lists, in its order, each with its counts, each
    /// card standing as `scheduler` replays its log now, in one read: a deck
    /// no card is in counts none, and a card in several decks counts in each
    /// (#622). With `asTheSyncTabLists`, as `ficha decks` lists them, it
    /// lists every deck the Sync tab lists to choose from instead, whatever
    /// selective sync hides here: Default first, whether or not it holds
    /// cards, then every deck with a row and every deck a card is in.
    public func countedDecks(with scheduler: Scheduler, asTheSyncTabLists: Bool = false) throws(EngineError)
        -> [CountedDeck]
    {
        let now = time.now
        return try read { db in
            let own = try OwnDecks(in: db)
            var counts: [String: (cards: Int, due: Int)] = [:]
            // Every card, as each deck's grid lists every card in it.
            for row in try everyCardRow(with: scheduler, at: now, in: db) {
                for deck in row.card.decks {
                    counts[deck, default: (0, 0)].cards += 1
                    counts[deck, default: (0, 0)].due += row.isDue(at: now) ? 1 : 0
                }
            }
            let cards = try allCards(in: db)
            let names =
                asTheSyncTabLists
                ? everyDeckName(of: own, livedInBy: cards) : try listedDeckNames(of: own, livedInBy: cards, in: db)
            return names.map { name in
                let count = counts[name, default: (0, 0)]
                return CountedDeck(deck: own.deck(name), counts: DeckCounts(cards: count.cards, due: count.due))
            }
        }
    }

    /// Each folder's counts, by its name, each card standing as `scheduler`
    /// replays its log now, in one read: every card in one of its decks, as
    /// choosing the folder lists them, a card in two of them once (#622).
    /// A folder no card is in has none.
    public func countedFolders(with scheduler: Scheduler) throws(EngineError) -> [String: DeckCounts] {
        let now = time.now
        return try read { db in
            var counts: [String: (cards: Int, due: Int)] = [:]
            for row in try everyCardRow(with: scheduler, at: now, in: db) {
                for folder in Set(row.card.decks.compactMap(Deck.folder(of:))) {
                    counts[folder, default: (0, 0)].cards += 1
                    counts[folder, default: (0, 0)].due += row.isDue(at: now) ? 1 : 0
                }
            }
            return counts.mapValues { DeckCounts(cards: $0.cards, due: $0.due) }
        }
    }

    /// Makes the deck named `name` on this device, its levels cleaned up as
    /// `TagPath` cleans up a tag's, and returns that name: it stays, also
    /// while no card lives in it, and so does its folder, if any. A deck
    /// that's there already keeps what it has of its own, and is made on
    /// this device from then on. Refuses a blank name, and one whose top
    /// level is one of Default's names (`checkedDeckName(_:)`).
    @discardableResult
    public func makeDeck(named name: String) throws(EngineError) -> String {
        let name = try checkedDeckName(name)
        try write { db in try makeRow(ofDeck: name, madeHere: true, in: db) }
        return name
    }

    /// Moves the cards with the ids `cardIDs` to the deck `deck`, by its whole
    /// name, its levels cleaned up as `makeDeck(named:)` cleans them up, or
    /// to Default, by `Deck.defaultName`, in one write: Change Deck. Each
    /// card leaves `shown`, the deck the sidebar shows, for it: where
    /// `shown` is one of a card's other decks, that one is replaced, and
    /// otherwise, with `shown` its home, a folder's deck or nil, as any
    /// other view moves cards, its home moves (#622). A card keeps its other
    /// decks, but `deck`, which it's never in twice, its progress, its review
    /// log and its tags, and the change syncs as one to its decks. The deck
    /// is made on this device, as `makeDeck(named:)` makes it, also when it's
    /// there already. Refuses a name `makeDeck(named:)` refuses, and a card
    /// that isn't there, moving none.
    public func changeDeck(of cardIDs: Set<Int64>, to deck: String, from shown: String? = nil) throws(EngineError) {
        try write { db in
            let deck = try madeDeck(named: deck, in: db)
            for cardID in cardIDs.sorted() {
                let card = try existingCard(cardID, in: db)
                if let shown, shown != card.deck, let index = card.alsoIn.firstIndex(of: shown) {
                    var alsoIn = card.alsoIn
                    alsoIn[index] = deck
                    try setDecks(of: cardID, home: card.deck, alsoIn: alsoIn, in: db)
                } else {
                    try setDecks(of: cardID, home: deck, alsoIn: card.alsoIn, in: db)
                }
            }
        }
    }

    /// Puts the cards with the ids `cardIDs` in the deck `deck` too, by its
    /// whole name, or Default, by `Deck.defaultName`, in one write: Add to
    /// Deck… (#622). Each card keeps its home, its other decks, its progress
    /// and its review log, and the deck comes last among its other decks; a
    /// card in it already is left as it is. The deck is made on this device,
    /// as `changeDeck(of:to:from:)` makes it. Refuses a name
    /// `makeDeck(named:)` refuses, and a card that isn't there, changing
    /// none.
    public func addToDeck(_ cardIDs: Set<Int64>, deck: String) throws(EngineError) {
        try write { db in
            let deck = try madeDeck(named: deck, in: db)
            for cardID in cardIDs.sorted() {
                let card = try existingCard(cardID, in: db)
                try setDecks(of: cardID, home: card.deck, alsoIn: card.alsoIn + [deck], in: db)
            }
        }
    }

    /// Takes the deck `deck`, by its whole name, or Default, by
    /// `Deck.defaultName`, out of the decks of the cards with the ids
    /// `cardIDs`, in one write: Remove from This Deck (#622). Each card stays
    /// in its other decks, with its progress and its review log; one whose
    /// home it was lives in the first of its other decks from then on. A
    /// card not in it is left as it is. Refuses a card in no other deck,
    /// whose last deck it would take, and a card that isn't there, changing
    /// none.
    public func removeFromDeck(_ cardIDs: Set<Int64>, deck: String) throws(EngineError) {
        let deck = try checkedDeckOrDefault(deck)
        try write { db in
            for cardID in cardIDs.sorted() {
                let card = try existingCard(cardID, in: db)
                guard card.decks.contains(deck) else { continue }
                let left = card.decks.filter { $0 != deck }
                guard let home = left.first else {
                    throw EngineError.cardInOneDeck(cardID, deck: deck)
                }
                try setDecks(of: cardID, home: home, alsoIn: Array(left.dropFirst()), in: db)
            }
        }
    }
}

/// `name`, a deck's whole name as the user gives it, its levels cleaned up as
/// `TagPath.normalized(_:)` cleans up a tag's: or an error when no level is
/// left, or when its top level is one of the names Default goes by
/// (`Deck.defaultNames`), ignoring case and accents, as a user type's name is
/// compared, so that no deck or folder looks like Default in the sidebar. A
/// deck in a folder can be named so: “Arte › Default”.
func checkedDeckName(_ name: String) throws(EngineError) -> String {
    guard let name = TagPath.normalized(name) else {
        throw .blankDeckName
    }
    let top = TagPath.levels(of: name).first ?? name
    guard !Deck.isOneOfDefaultNames(top) else {
        throw .defaultDeckName(top)
    }
    return name
}

/// `name`, the name of any deck, Default's included, as one comes in where
/// Default is a deck like the others, one cards go to as they're made,
/// edited, moved or imported, or that a switch, a color, an emoji or the
/// choice to sync is set on: Default, by `Deck.defaultName`, as it is, or any
/// other deck's whole name as `checkedDeckName(_:)` cleans it up, or an error
/// when it refuses it.
func checkedDeckOrDefault(_ name: String) throws(EngineError) -> String {
    name == Deck.defaultName ? name : try checkedDeckName(name)
}

/// Gives the deck `name` its row, with nothing of its own, in the write `db`,
/// unless it has one, which keeps what it has; either way made on this device
/// from then on when `madeHere` says so: how a deck the user makes, and one
/// another device's record names, get their rows. Whether a deck was made
/// here never syncs, so it changes nothing to send.
func makeRow(ofDeck name: String, madeHere: Bool, in db: Database) throws {
    try db.execute(
        sql: """
            INSERT INTO deck (name, madeHere) VALUES (?, ?)
            ON CONFLICT (name) DO UPDATE SET madeHere = madeHere OR excluded.madeHere
            """,
        arguments: [name, madeHere])
}

/// The deck `name`, which cards go to as they're made, edited, moved or
/// imported, made on this device in the write `db`: its whole name, its
/// levels cleaned up as `checkedDeckName(_:)` cleans them up, with its row,
/// as `makeRow(ofDeck:madeHere:in:)` makes it; or Default, by
/// `Deck.defaultName`, which gets none. Refuses a name
/// `checkedDeckOrDefault(_:)` refuses.
func madeDeck(named name: String, in db: Database) throws -> String {
    let name = try checkedDeckOrDefault(name)
    if name != Deck.defaultName {
        try makeRow(ofDeck: name, madeHere: true, in: db)
    }
    return name
}

/// Moves `card`'s home to the deck `deck`, in the write `db`, made as
/// `madeDeck(named:in:)` makes it, unless `deck` is nil or the deck the card
/// lives in, which leaves it there and makes no deck on this device: how an
/// edit and a fix set a card's deck, as Change Deck… from its home does,
/// keeping its other decks but `deck` (#622). Refuses a name
/// `madeDeck(named:in:)` refuses.
func move(_ card: Card, to deck: String?, in db: Database) throws {
    guard let deck, try checkedDeckOrDefault(deck) != card.deck else { return }
    let home = try madeDeck(named: deck, in: db)
    try setDecks(of: card.id, home: home, alsoIn: card.alsoIn, in: db)
}

/// Sets the decks of the card with the id `cardID`, in the write `db`, to its
/// home, `home`, and its other decks, `alsoIn`, which it keeps as
/// `otherDecks(_:home:)` keeps them, without `home` or a deck twice, and
/// returns the card as it is then: the one way the user's Change Deck…, Add
/// to Deck…, Remove from This Deck and edits, and deleting or renaming a
/// deck, set the decks a card is in (#622), and sync too, as another
/// device's rename or deletion of a deck reaches a card
/// (`DeckChanges.swift`). The deck makers are the callers': sync's make no
/// deck on this device. A card that left iCloud takes its decks on its own
/// (`takeWhatLeft(_:of:in:)`). Refuses a card that isn't there.
@discardableResult
func setDecks(of cardID: Int64, home: String, alsoIn: [String], in db: Database) throws -> Card {
    try updateCard(
        cardID, setting: "deck = ?, alsoIn = ?", to: [home, try otherDecksJSON(otherDecks(alsoIn, home: home))],
        in: db)
}

/// What every deck has of its own, as the `deck` table keeps it, read at
/// once: a deck the table has no row for, one a card is in, has nothing
/// of its own. It knows which of them the user
/// made on this device too, which the table keeps beside them.
struct OwnDecks: Sendable {
    /// Every deck the `deck` table has a row for, by name.
    private let byName: [String: Deck]
    /// The decks the user made on this device (`Schema`'s "v31 decks").
    let madeHere: Set<String>

    /// What every deck has of its own, as the `deck` table keeps it now.
    init(in db: Database) throws {
        var byName: [String: Deck] = [:]
        var madeHere = Set<String>()
        for row in try Row.fetchAll(db, sql: "SELECT * FROM deck") {
            let deck = try Deck(row: row)
            byName[deck.name] = deck
            if try row.decode(Bool.self, forColumn: "madeHere") {
                madeHere.insert(deck.name)
            }
        }
        self.byName = byName
        self.madeHere = madeHere
    }

    /// The name of every deck the `deck` table has a row for, as every device
    /// has the same rows.
    var names: [String] {
        Array(byName.keys)
    }

    /// The decks the user chose to sync, by name, as their rows say, and as
    /// `WhatSyncs` reads them straight from the table.
    var chosenToSync: Set<String> {
        Set(byName.values.filter(\.chosenToSync).map(\.name))
    }

    /// The deck with this name, with what it has of its own, which is nothing
    /// when the `deck` table has no row for it.
    func deck(_ name: String) -> Deck {
        byName[name] ?? Deck(name: name)
    }
}

/// The name of every deck this device lists, as `Engine.decks()` lists them,
/// in its order, with `own` as the `deck` table of `db` keeps it: Default
/// first, while one of `cards` is in it or it's set aside, so that it can
/// always be put back, then every deck one of `cards` is in, its home or
/// another (#622), and every deck with a row this device lists
/// (`decksListedWithRows(of:in:)`), which selective sync decides.
func listedDeckNames(of own: OwnDecks, livedInBy cards: [Card], in db: Database) throws -> [String] {
    let listsDefault =
        cards.contains { $0.decks.contains(Deck.defaultName) } || own.deck(Deck.defaultName).isSetAside
    return sortedDeckNames(
        cards.flatMap(\.decks) + (try decksListedWithRows(of: own, in: db)), withDefault: listsDefault)
}

/// The name of every deck the user has, in `Engine.decks()`'s order, as the
/// Sync tab lists them to choose from and `ficha decks` lists them, whatever
/// selective sync hides on this device, with `own` as the `deck` table keeps
/// it: Default first, whether or not one of `cards` is in it, then every
/// deck with a row, which every device has, and every deck one of `cards`
/// is in, its home or another (#622).
func everyDeckName(of own: OwnDecks, livedInBy cards: [Card]) -> [String] {
    sortedDeckNames(cards.flatMap(\.decks) + own.names, withDefault: true)
}

/// The decks `names` names, each once, as `TagPath.sortedAsTree(_:)` sorts
/// them, so that a folder's decks come together, right after the deck named
/// as the folder, if any: Default first when `withDefault` says so, and
/// nowhere else. No name's first level is listed as a deck for the decks in
/// its folder (ADR 0052).
func sortedDeckNames(_ names: [String], withDefault: Bool) -> [String] {
    (withDefault ? [Deck.defaultName] : []) + TagPath.sortedAsTree(Set(names).subtracting([Deck.defaultName]))
}

/// The deck with this name, with what it has of its own, which is nothing
/// when the `deck` table has no row for it.
func ownDeck(_ name: String, in db: Database) throws -> Deck {
    try deckWithRow(name, in: db) ?? Deck(name: name)
}

/// The deck with this name, with what it has of its own, as its row of the
/// `deck` table holds it, or nil when it has none.
func deckWithRow(_ name: String, in db: Database) throws -> Deck? {
    try Row.fetchOne(db, sql: "SELECT * FROM deck WHERE name = ?", arguments: [name]).map(Deck.init(row:))
}

/// Changes what each of `decks` has of its own with `change`, in the write
/// `db`, and saves each one `change` changed, giving a deck without a row its
/// row then: the loop behind every change the engine makes to decks'
/// switches, colors, emoji, descriptions, choices to sync and places in the
/// queue, in one write, which an error `change` throws undoes whole. A deck
/// `change` leaves as it was stays as it is, without a row when it had none,
/// so that unticking a switch or choosing no color never gives a row to a
/// deck that had none.
func changeOwnDecks(_ decks: [String], in db: Database, _ change: (inout Deck) throws -> Void) throws {
    for name in decks {
        let before = try ownDeck(name, in: db)
        var own = before
        try change(&own)
        if own != before {
            try save(own, in: db)
        }
    }
}

/// Saves what `deck` has of its own in its row of the `deck` table, which it
/// gets when it has none.
func save(_ deck: Deck, in db: Database) throws {
    try db.execute(
        sql: """
            INSERT INTO deck (name, switchedOn, color, emoji, description, chosenToSync, queuePlace)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (name) DO UPDATE SET
                switchedOn = excluded.switchedOn, color = excluded.color, emoji = excluded.emoji,
                description = excluded.description, chosenToSync = excluded.chosenToSync,
                queuePlace = excluded.queuePlace
            """,
        arguments: [
            deck.name, deck.switchedOn?.rawValue, deck.color?.rawValue, deck.emoji, deck.description,
            deck.chosenToSync, deck.queuePlace,
        ])
}

extension Deck {
    /// A deck read from a row of the `deck` table.
    fileprivate init(row: Row) throws {
        let switchName: String? = try row.decode(forColumn: "switchedOn")
        let colorName: String? = try row.decode(forColumn: "color")
        self.init(
            name: try row.decode(forColumn: "name"),
            switchedOn: try switchName.map { switchName in
                guard let deckSwitch = DeckSwitch(rawValue: switchName) else {
                    throw unreadable("A deck has an unknown switch on")
                }
                return deckSwitch
            },
            color: try colorName.map { colorName in
                guard let color = TagColor(rawValue: colorName) else {
                    throw unreadable("A deck has an unknown color")
                }
                return color
            },
            emoji: try row.decode(forColumn: "emoji"), description: try row.decode(forColumn: "description"),
            chosenToSync: try row.decode(forColumn: "chosenToSync"),
            queuePlace: try row.decode(forColumn: "queuePlace"))
    }
}
