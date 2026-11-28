import FichaCore
import Foundation
internal import GRDB

// Decks (ADR 0024, `GLOSSARY.md`'s Deck and Default): each card lives in
// exactly one, which it names by the deck's whole name, its levels joined by
// `::` and cleaned up as `TagPath` cleans up a tag's, or by Default's,
// `Deck.defaultName`. A parent exists through the decks inside it, as a tag's
// does (ADR 0021), and holds their cards. A deck has a row of its own in the
// `deck` table while it exists (`Schema`'s "v31 decks"), so one the user makes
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
    /// Its cards, and those of every deck inside it, are out of the user's
    /// reviews for now, each keeping whether it's set aside on its own.
    case setAside
}

/// A deck of the user's cards, by its whole name, with the decks it sits
/// inside, and what it has of its own: the switch it has on, its color, its
/// emoji and its description, each optional, whether the user chose it to
/// sync, and its place in the queue. It carries the color and the emoji it
/// takes from the decks it sits inside too, which it shows while it has none
/// of its own.
public struct Deck: Sendable, Hashable {
    /// Default's name, as a card names it and the `deck` table keeps it:
    /// empty, which no name the user types is, since a blank one is refused
    /// (`Engine.makeDeck(named:)`). The app shows Default by a name of its
    /// own, from its String Catalog, as `Deck.defaultNames` lists it.
    public static let defaultName = ""

    /// Its whole name, its levels joined by `::`, as `TagPath` reads it, or
    /// `defaultName` for Default.
    public let name: String
    /// The switch it has on, or nil for none: only `.setAside` counts, as
    /// `DeckSwitch.priority` is kept unread.
    public var switchedOn: DeckSwitch?
    /// Its color, or nil for none.
    public var color: TagColor?
    /// Its emoji, or nil for none.
    public var emoji: String?
    /// One or two lines on what it holds, or nil for none (ADR 0044): its
    /// own alone, which the decks inside it never take.
    public var description: String?
    /// Whether the user chose it to sync, for selective sync (ADR 0020). A
    /// deck isn't, until the user ticks it.
    public var chosenToSync: Bool
    /// Its place in the queue new cards come from (ADR 0034), where a move
    /// put it, the user's of this deck, or another's that passed it or parted
    /// it from a deck that came in at once, or nil while it takes when its
    /// first card came in. A deck inside another has none that counts: it
    /// comes with the deck at the top.
    public var queuePlace: Date?
    /// The color of the nearest deck it sits inside that has one, or nil when
    /// none does: never its own, and never stored.
    public let inheritedColor: TagColor?
    /// The emoji of the nearest deck it sits inside that has one, or nil when
    /// none does: never its own, and never stored.
    public let inheritedEmoji: String?

    public init(
        name: String, switchedOn: DeckSwitch? = nil, color: TagColor? = nil, emoji: String? = nil,
        description: String? = nil, chosenToSync: Bool = false, queuePlace: Date? = nil,
        inheritedColor: TagColor? = nil, inheritedEmoji: String? = nil
    ) {
        self.name = name
        self.switchedOn = switchedOn
        self.color = color
        self.emoji = emoji
        self.description = description
        self.chosenToSync = chosenToSync
        self.queuePlace = queuePlace
        self.inheritedColor = inheritedColor
        self.inheritedEmoji = inheritedEmoji
    }

    /// Whether it's Default.
    public var isDefault: Bool {
        name == Self.defaultName
    }

    /// The color it shows: its own, or else the nearest deck's it sits inside
    /// that has one, or nil for none.
    public var shownColor: TagColor? {
        color ?? inheritedColor
    }

    /// The emoji it shows: its own, or else the nearest deck's it sits inside
    /// that has one, or nil for none.
    public var shownEmoji: String? {
        emoji ?? inheritedEmoji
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

/// A deck in a tree of decks, as `deckTree(of:named:_:)` builds them: a
/// `CardsWindowState.DeckRow` in the Cards window's sidebar and the Change
/// Deck sheet, and a `DeckToChoose` in the Sync tab.
public protocol DeckInTree {
    /// The deck, with what it has of its own and takes from the decks it
    /// sits inside.
    var deck: Deck { get }
    /// What it says: its last level under its parent, or nothing for
    /// Default, which the app names from its String Catalog.
    var title: String { get }
    /// The decks right inside it, in the order a tree lists them.
    var children: [Self] { get }
}

extension DeckInTree {
    /// It, and every deck inside it, in the order a tree lists them.
    var flattened: [Self] {
        [self] + children.flatMap(\.flattened)
    }
}

/// A deck of a tree of decks, with how deep it sits in it, as a list shows
/// the tree when it indents each deck by its depth: the Change Deck sheet
/// and the Sync tab.
public struct DeckLine<Node: DeckInTree>: Identifiable {
    /// The deck, as the tree holds it.
    public let node: Node
    /// How many decks of the tree it sits inside: 0 at the top.
    public let depth: Int

    public var id: String {
        node.deck.name
    }
}

extension DeckLine: Sendable where Node: Sendable {}

extension DeckLine: Equatable where Node: Equatable {}

extension Array where Element: DeckInTree {
    /// Each deck of these trees, followed by the decks inside it, in the
    /// order a tree lists them, each with how deep it sits.
    public var lines: [DeckLine<Element>] {
        lines(depth: 0)
    }

    /// The lines of these trees, whose tops sit `depth` decks in.
    private func lines(depth: Int) -> [DeckLine<Element>] {
        flatMap { node in [DeckLine(node: node, depth: depth)] + node.children.lines(depth: depth + 1) }
    }
}

/// `elements`, each of which `name` names a deck, as a tree, in the order a
/// tree lists them (`TagTree.forest(of:)`): each made by `node` from the
/// element, its title, its last level under its parent, and the nodes of the
/// decks right inside it. A deck whose parent isn't among them heads a tree
/// of its own. The one builder of the trees of decks the app lists.
func deckTree<Element, Node>(
    of elements: [Element], named name: (Element) -> String, _ node: (Element, String, [Node]) -> Node
) -> [Node] {
    let byName = Dictionary(elements.map { (name($0), $0) }, uniquingKeysWith: { first, _ in first })
    /// The nodes of `trees`, listed under `parent`.
    func nodes(of trees: [TagTree], under parent: String?) -> [Node] {
        trees.compactMap { tree in
            // The forest holds `elements`' names alone, so each tree finds
            // its own.
            guard let element = byName[tree.name] else { return nil }
            return node(element, TagPath.shown(tree.name, under: parent), nodes(of: tree.children, under: tree.name))
        }
    }
    return nodes(of: TagTree.forest(of: elements.map(name)), under: nil)
}

/// A deck's counts, as the Cards window's sidebar shows them.
public struct DeckCounts: Sendable, Equatable {
    /// How many cards the deck lists when it's chosen: those that live in it
    /// or in a deck inside it, set-aside ones too (#539).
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
    /// The deck, with what it has of its own and takes from the decks it sits
    /// inside.
    public let deck: Deck
    /// How many cards it lists, and how many of those are due.
    public let counts: DeckCounts

    public init(deck: Deck, counts: DeckCounts) {
        self.deck = deck
        self.counts = counts
    }
}

extension Engine {
    /// Every deck this device lists, in the order a tree lists them, Default
    /// first: every deck with a row, or under selective sync, while sync is
    /// on, those of them that sync and those made on this device; every deck
    /// a card lives in, set-aside cards too; and every deck those sit inside,
    /// each with what it has of its own and takes from the decks it sits
    /// inside; and Default only while it holds cards or is set aside, so
    /// that it can be put back.
    public func decks() throws(EngineError) -> [Deck] {
        try read { db in
            let own = try OwnDecks(in: db)
            return try listedDeckNames(of: own, livedInBy: allCards(in: db), in: db).map(own.deck)
        }
    }

    /// Every deck `decks()` lists, in its order, each with its counts, each
    /// card standing as `scheduler` replays its log now, in one read: a deck
    /// no card lives in counts none. With `asTheSyncTabLists`, as `ficha
    /// decks` lists them, it lists every deck the Sync tab lists to choose
    /// from instead, whatever selective sync hides here: Default first,
    /// whether or not it holds cards, then every deck with a row, every deck
    /// a card lives in, and every deck those sit inside.
    public func countedDecks(with scheduler: Scheduler, asTheSyncTabLists: Bool = false) throws(EngineError)
        -> [CountedDeck]
    {
        let now = time.now
        return try read { db in
            let own = try OwnDecks(in: db)
            var counts: [String: (cards: Int, due: Int)] = [:]
            // Every card, as each deck's grid lists every card in it.
            for row in try everyCardRow(with: scheduler, at: now, in: db) {
                let isDue = row.isDue(at: now)
                for deck in TagPath.lineage(of: row.card.deck) {
                    counts[deck, default: (0, 0)].cards += 1
                    counts[deck, default: (0, 0)].due += isDue ? 1 : 0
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

    /// Makes the deck named `name` on this device, its levels cleaned up as
    /// `TagPath` cleans up a tag's, and returns that name: it stays, also
    /// while no card lives in it, with the decks it sits inside. A deck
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
    /// card keeps its progress, its review log and its tags, and the change syncs
    /// as one to its deck. The deck is made on this device, as
    /// `makeDeck(named:)` makes it, also when it's there already. Refuses a
    /// name `makeDeck(named:)` refuses, and a card that isn't there, moving
    /// none.
    public func changeDeck(of cardIDs: Set<Int64>, to deck: String) throws(EngineError) {
        try write { db in try moveCards(cardIDs.sorted(), to: deck, in: db) }
    }
}

/// `name`, a deck's whole name as the user gives it, its levels cleaned up as
/// `TagPath.normalized(_:)` cleans up a tag's: or an error when no level is
/// left, or when its top level is one of the names Default goes by
/// (`Deck.defaultNames`), ignoring case and accents, as a user type's name is
/// compared, so that no deck looks like Default in the sidebar. A deck inside
/// another can be named so: “Arte › Default”.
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

/// Moves the cards with the ids `cardIDs` to the deck `deck`, in the write
/// `db`, made as `madeDeck(named:in:)` makes it: the one way the user's
/// Change Deck and edits set the deck a card lives in. Sync sets it on its
/// own, as another device's rename or deletion of a deck reaches a card
/// (`DeckChanges.swift`) and as a card that left iCloud takes its deck
/// (`takeWhatLeft(_:of:in:)`), which make no deck on this device. Refuses a
/// name `madeDeck(named:in:)` refuses, and a card that isn't there.
func moveCards(_ cardIDs: [Int64], to deck: String, in db: Database) throws {
    let deck = try madeDeck(named: deck, in: db)
    for cardID in cardIDs {
        _ = try updateCard(cardID, setting: "deck = ?", to: [deck], in: db)
    }
}

/// Moves `card` to the deck `deck`, in the write `db`, as `moveCards(_:to:in:)`
/// moves it, unless `deck` is nil or the deck the card lives in, which leaves
/// it there and makes no deck on this device: how an edit and a fix set a
/// card's deck. Refuses a name `madeDeck(named:in:)` refuses.
func move(_ card: Card, to deck: String?, in db: Database) throws {
    if let deck, try checkedDeckOrDefault(deck) != card.deck {
        try moveCards([card.id], to: deck, in: db)
    }
}

/// What every deck has of its own, as the `deck` table keeps it, read at
/// once: a deck the table has no row for, one a card lives in or one other
/// decks sit inside, has nothing of its own. It knows which of them the user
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
    /// when the `deck` table has no row for it, and the color and the emoji of
    /// the nearest decks it sits inside that have one.
    func deck(_ name: String) -> Deck {
        let ancestors = TagPath.ancestors(of: name).compactMap { byName[$0] }
        let own = byName[name] ?? Deck(name: name)
        return Deck(
            name: name, switchedOn: own.switchedOn, color: own.color, emoji: own.emoji,
            description: own.description, chosenToSync: own.chosenToSync, queuePlace: own.queuePlace,
            inheritedColor: ancestors.lazy.compactMap(\.color).first,
            inheritedEmoji: ancestors.lazy.compactMap(\.emoji).first)
    }
}

/// The name of every deck this device lists, as `Engine.decks()` lists them,
/// in the order a tree lists them, with `own` as the `deck` table of `db`
/// keeps it: Default first, while one of `cards` lives in it or it's set
/// aside, so that it can always be put back, then every deck
/// one of `cards` lives in, every deck with a row this device lists
/// (`decksListedWithRows(of:in:)`), which selective sync decides, and every
/// deck those sit inside.
func listedDeckNames(of own: OwnDecks, livedInBy cards: [Card], in db: Database) throws -> [String] {
    let listsDefault =
        cards.contains { $0.deck == Deck.defaultName } || own.deck(Deck.defaultName).isSetAside
    return deckNamesAsTree(cards.map(\.deck) + (try decksListedWithRows(of: own, in: db)), withDefault: listsDefault)
}

/// The name of every deck the user has, in the order a tree lists them, as
/// the Sync tab lists them to choose from and `ficha decks` lists them,
/// whatever selective sync hides on this device, with `own` as the `deck`
/// table keeps it: Default first, whether or not one of `cards` lives in it,
/// then every deck with a row, which every device has, every deck one of
/// `cards` lives in, and every deck those sit inside.
func everyDeckName(of own: OwnDecks, livedInBy cards: [Card]) -> [String] {
    deckNamesAsTree(cards.map(\.deck) + own.names, withDefault: true)
}

/// The decks `names` names, and every deck they sit inside, each once, in the
/// order a tree lists them: Default first when `withDefault` says so, and
/// nowhere else.
func deckNamesAsTree(_ names: [String], withDefault: Bool) -> [String] {
    let named = TagPath.lineages(of: names).subtracting([Deck.defaultName])
    return (withDefault ? [Deck.defaultName] : []) + TagPath.sortedAsTree(named)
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
/// so that unticking a switch or choosing no color never makes a deck of a
/// parent that exists through the decks inside it (ADR 0021).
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
