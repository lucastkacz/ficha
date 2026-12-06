import FichaCore
import Foundation
internal import GRDB

/// One small thing Lucas wants to remember, with a front and a back, as the
/// engine saved it when an agent added it, the user created it or an import
/// brought it. Each side holds text, an image, a sound, or any of them
/// together, and its text may have its formatting, as HTML beside it. The
/// `ficha` CLI prints it as JSON, without the type, a side's formatting,
/// images, sounds, source, edited time, flag, time it was set aside on its
/// own (`buriedAt`) or set-aside decks it doesn't have, and with its other
/// decks, `alsoIn`, always, empty for none.
public struct Card: Sendable, Equatable, Encodable {
    public let id: Int64
    /// Its type, or nil when it has none, as when its user type was deleted,
    /// or hasn't come from another device yet. The CLI prints its name as a
    /// text file writes it (`CardType.writtenName`).
    public let type: CardType?
    /// The front's text, or empty when the front holds only an image or a
    /// sound.
    public let front: String
    /// The back's text, or empty when the back holds only an image or a
    /// sound.
    public let back: String
    /// The front's formatting as canonical HTML (`Formatting.html`), whose
    /// plain text is the front's, or nil when it has none.
    public let frontHTML: String?
    /// The back's formatting as canonical HTML, as the front's, or nil when
    /// it has none.
    public let backHTML: String?
    /// The front's image, or nil when it has none.
    public let frontImage: ImageName?
    /// The back's image, or nil when it has none.
    public let backImage: ImageName?
    /// The front's sound, or nil when it has none.
    public let frontSound: SoundName?
    /// The back's sound, or nil when it has none.
    public let backSound: SoundName?
    /// The deck it lives in, its home, by its whole name, its levels joined
    /// by `::`, or `Deck.defaultName`, which is empty, for Default.
    public let deck: String
    /// The other decks it shows in, beside its home, by their whole names,
    /// `Deck.defaultName` for Default, in the order they were added, never
    /// its home nor a deck twice (ADR 0052, #622). Its progress and its
    /// review log are one, whichever deck shows it.
    public let alsoIn: [String]
    public let tags: [String]
    public let source: String?
    /// When it came in: when it was added with `ficha add`, the user created
    /// it or an import brought it.
    public let createdAt: Date
    /// When its front or back last changed, a side's formatting, image or
    /// sound included, or nil when neither changed since it came in, or since
    /// before Ficha kept it.
    public let editedAt: Date?
    /// Lucas's flag, while the card waits to be fixed, set aside or not.
    /// Where the card stands is read from `standing`, never from this.
    public let flag: Flag?
    /// When Lucas set it aside on its own, while it is: its burial, as the
    /// database keeps a card set aside with no migration, and as the CLI
    /// prints it, under this name (ADR 0041, #539). Where the card stands is
    /// read from `standing`, never from this.
    public let buriedAt: Date?
    /// The set-aside decks it's set aside by, every deck it's in, its home
    /// and the others, once each is set aside (ADR 0052, #622), flagged or
    /// set aside on its own or not, or nil when it isn't set aside.
    /// Where the card stands is read from `standing`, never from this.
    public let setAsideBy: [String]?
    /// Whether the user also reviews it back first, its back and then its
    /// front, as well as front first (ADR 0016). How it's reviewed, not what
    /// it holds: changing its content keeps it.
    public let bothWays: Bool

    /// Where the card stands: in Lucas's reviews, flagged and waiting in its
    /// deck to be fixed, or set aside, on its own or with its decks.
    public var standing: CardStanding {
        CardStanding(flag: flag, buriedAt: buriedAt, setAsideBy: setAsideBy ?? [])
    }
}

extension Card {
    /// Every deck it's in: its home first, then the others, as `alsoIn`
    /// orders them (#622).
    public var decks: [String] {
        [deck] + alsoIn
    }

    /// A card read from a row of the `card` table, whose tags and other
    /// decks are JSON arrays, when the decks in `setAsideDecks` are set
    /// aside, and the user's types are `userTypes`.
    init(row: Row, setAsideDecks: Set<String>, userTypes: UserTypes) throws {
        let id: Int64 = try row.decode(forColumn: "id")
        self.id = id
        let typeColumn: String? = try row.decode(forColumn: "type")
        type = try typeColumn.flatMap { try CardType(column: $0, ofCard: id, among: userTypes) }
        front = try row.decode(forColumn: "front")
        back = try row.decode(forColumn: "back")
        frontHTML = try formatting(in: row, column: "frontHTML", of: front)
        backHTML = try formatting(in: row, column: "backHTML", of: back)
        frontImage = try fileName(in: row, column: ImageName.columns.front, ofCard: id)
        backImage = try fileName(in: row, column: ImageName.columns.back, ofCard: id)
        frontSound = try fileName(in: row, column: SoundName.columns.front, ofCard: id)
        backSound = try fileName(in: row, column: SoundName.columns.back, ofCard: id)
        deck = try row.decode(forColumn: "deck")
        // Without its home, which a Ficha from before other decks can move
        // to one of them through sync.
        alsoIn = otherDecks(try otherDecksFromJSON(try row.decode(forColumn: "alsoIn")), home: deck)
        tags = try tagsFromJSON(try row.decode(forColumn: "tags"))
        source = try row.decode(forColumn: "source")
        createdAt = try row.decode(forColumn: "createdAt")
        editedAt = try row.decode(forColumn: "editedAt")
        switch (try row.decode(forColumn: "flagNote") as String?, try row.decode(forColumn: "flaggedAt") as Date?) {
        case (nil, nil):
            flag = nil
        case (let note?, let flaggedAt?):
            flag = Flag(note: note, flaggedAt: flaggedAt)
        default:
            throw unreadable("Card \(id) has a flag without its note or its time")
        }
        buriedAt = try row.decode(forColumn: "buriedAt")
        let setAside = CardStanding.setAsideDecks(of: [deck] + alsoIn, among: setAsideDecks)
        setAsideBy = setAside.isEmpty ? nil : setAside
        bothWays = try row.decode(forColumn: "bothWays")
    }

    /// Whether it carries the tag `tag`, or a tag inside it, as an export of
    /// the tag takes it.
    func hasTag(within tag: String) -> Bool {
        tags.contains { TagPath.isTag($0, within: tag) }
    }

    /// The images on its sides, each once.
    var images: Set<ImageName> {
        Set([frontImage, backImage].compactMap(\.self))
    }

    /// The sounds on its sides, each once.
    var sounds: Set<SoundName> {
        Set([frontSound, backSound].compactMap(\.self))
    }

    /// The text on `side`, which may be empty when the side has an image or a
    /// sound.
    public func text(on side: CardSide) -> String {
        switch side {
        case .front: front
        case .back: back
        }
    }

    /// The formatting of the text on `side` (ADR 0052), as the review panel
    /// and the Cards window show it, and the editor starts from, or nil when
    /// it has none, which a card read from the database also has when its
    /// HTML was no longer the formatting of its text.
    public func textFormatting(on side: CardSide) -> Formatting? {
        switch side {
        case .front: frontHTML.map { Formatting(html: $0) }
        case .back: backHTML.map { Formatting(html: $0) }
        }
    }

    /// What the front holds when it has no text: its image, or else its
    /// sound, which the Cards window names with a word where it lists the
    /// front (#229). Nil when the front has text.
    public var frontWithoutText: SideMedia? {
        guard front.isEmpty else {
            return nil
        }
        if frontImage != nil {
            return .image
        }
        return frontSound != nil ? .sound : nil
    }

    /// The image on `side`, or nil for none.
    public func image(on side: CardSide) -> ImageName? {
        switch side {
        case .front: frontImage
        case .back: backImage
        }
    }

    /// How many pictures the card has: none, one, or one on each side, which
    /// share the room the review panel leaves them (ADR 0057).
    public var pictureCount: Int {
        CardSide.allCases.count(where: { image(on: $0) != nil })
    }

    /// The sound on `side`, or nil for none.
    public func sound(on side: CardSide) -> SoundName? {
        switch side {
        case .front: frontSound
        case .back: backSound
        }
    }
}

/// What a side without text holds instead: an image or a sound.
public enum SideMedia: Sendable, Equatable {
    case image
    case sound
}

/// The formatting a side whose text is `text` has in `column` of its row, its
/// HTML, or nil for none, or when it's no longer the formatting of the text,
/// as a record from a Ficha that knows no HTML can leave it, beside a newer
/// text.
private func formatting(in row: Row, column: String, of text: String) throws -> String? {
    let html: String? = try row.decode(forColumn: column)
    return html.flatMap { CardContent.isFormatting($0, of: text) ? $0 : nil }
}

/// Drops the HTML of `side` of card `cardID` when it's no longer the
/// formatting of the side's text: as sync takes a side from a record that a
/// Ficha that knows no HTML saved with a new text, leaving the HTML it
/// doesn't know (`SyncedTable.cards`).
func dropFormatting(ofSide side: CardSide, ofCard cardID: Int64, in db: Database) throws {
    let (textColumn, htmlColumn) = side == .front ? ("front", "frontHTML") : ("back", "backHTML")
    guard
        let row = try Row.fetchOne(
            db, sql: "SELECT \(textColumn), \(htmlColumn) FROM card WHERE id = ?", arguments: [cardID])
    else {
        return
    }
    let text: String = try row.decode(forColumn: textColumn)
    let html: String? = try row.decode(forColumn: htmlColumn)
    if let html, !CardContent.isFormatting(html, of: text) {
        try db.execute(sql: "UPDATE card SET \(htmlColumn) = NULL WHERE id = ?", arguments: [cardID])
    }
}

/// The file, an image or a sound, a side of card `cardID` refers to in
/// `column` of its row, or nil for none. A name that isn't one of `Name`
/// fails, as a card the engine never saved.
private func fileName<Name: NameOfFileOnCard>(in row: Row, column: String, ofCard cardID: Int64) throws -> Name? {
    let rawName: String? = try row.decode(forColumn: column)
    return try rawName.map { rawName in
        guard let name = Name(rawValue: rawName) else {
            throw unreadable("Card \(cardID) refers to a file that isn't named as Ficha names its \(Name.kind)s")
        }
        return name
    }
}

extension CardContent {
    /// The formatting of the text on `side`, or nil when it has none, as a
    /// card of one of Ficha's decks the user hasn't added shows it, its tile
    /// and the card whole, as `Card.textFormatting(on:)` gives an added
    /// card's (#644).
    public func textFormatting(on side: CardSide) -> Formatting? {
        switch side {
        case .front: frontHTML.map { Formatting(html: $0) }
        case .back: backHTML.map { Formatting(html: $0) }
        }
    }

    /// This content with the images and sounds of `card` where the card has
    /// them, as a card fixed with a content alone keeps its own, as with a
    /// draft that leaves them out.
    func keepingFiles(of card: Card) -> CardContent {
        keepingFiles(
            frontImage: card.frontImage, backImage: card.backImage, frontSound: card.frontSound,
            backSound: card.backSound)
    }

    /// This content with the formatting of `card`'s sides where a side gives
    /// none and its text is the card's, as a way in that doesn't speak HTML
    /// changes a card: `ficha fix` without `"html": true`, or
    /// `Engine.fix(_:with:)` with a content. A side whose text changed has
    /// none.
    func keepingFormatting(of card: Card) -> CardContent {
        keepingFormatting(front: card.front, frontHTML: card.frontHTML, back: card.back, backHTML: card.backHTML)
    }
}

/// The cards in `rows` of the `card` table, as they are now, each knowing
/// which decks set it aside.
func cards(in rows: [Row], in db: Database) throws -> [Card] {
    let setAside = try setAsideDecks(in: db)
    let userTypes = try UserTypes(in: db)
    return try rows.map { try Card(row: $0, setAsideDecks: setAside, userTypes: userTypes) }
}

/// Every card, in the order they came in.
func allCards(in db: Database) throws -> [Card] {
    try cards(in: Row.fetchAll(db, sql: "SELECT * FROM card ORDER BY id"), in: db)
}

/// The card with this id, as it is now, or an error when there's none.
func existingCard(_ cardID: Int64, in db: Database) throws -> Card {
    guard let row = try Table("card").filter(Column("id") == cardID).fetchOne(db) else {
        throw EngineError.cardNotFound(cardID)
    }
    return try Card(row: row, setAsideDecks: setAsideDecks(in: db), userTypes: UserTypes(in: db))
}

/// Sets some of a card's columns, as `assignments` say, to `values` in
/// order, and returns the card as it is then.
func updateCard(
    _ cardID: Int64,
    setting assignments: String,
    to values: StatementArguments = [],
    in db: Database
) throws -> Card {
    try db.execute(sql: "UPDATE card SET \(assignments) WHERE id = ?", arguments: values + [cardID])
    return try existingCard(cardID, in: db)
}

/// Replaces a card's content with `content`, its formatting, images and
/// sounds included, keeping its review log, its flag and its burial, at
/// `now`, which becomes when its front or back last changed when either
/// differs from before, a side's formatting, image or sound included; a
/// change to its type, tags or source alone leaves that time as it was.
/// Returns the card as it is then. Every change to a card's content made on
/// this device goes through here, with content `CardContent` checked, as
/// every new card goes through `insertCard`, but four. An edit saved in the
/// Cards window writes its sides alone (`replaceSides(of:with:at:in:)`).
/// Three write a column or two of many cards at once: renaming a tag writes
/// their tags (`RenamingTags.swift`), turning tags into decks writes their
/// decks and their tags (`TagsIntoDecks.swift`), and deleting a user type
/// clears their type (`forgetType`). None can make a card `CardContent`
/// refuses, and going through here would clean up each card's other fields
/// as `CardContent` does, changing what the user didn't touch, such as a
/// tag stored before tags sat inside tags. An image or a sound the card no
/// longer refers to stays where Ficha keeps it: the engine removes it once
/// no card uses it. A user type deleted meanwhile is refused.
func replaceContent(of cardID: Int64, with content: CardContent, at now: Date, in db: Database) throws -> Card {
    try checkExists(content.type, in: db)
    try db.execute(
        sql: "UPDATE card SET type = ?, tags = ?, source = ? WHERE id = ?",
        arguments: [content.type?.column, try tagsJSON(content.tags), content.source, cardID])
    return try replaceSides(of: cardID, with: content, at: now, in: db)
}

/// Replaces a card's sides with `content`'s, as
/// `replaceContent(of:with:at:in:)` does, at `now`, but leaves its type, its
/// tags and its source as the database holds them, whatever `content` says:
/// the update leaves those columns out, so a user type this device doesn't
/// hold yet, which the card reads as no type until the type's record comes,
/// stays too. How an edit saved in the Cards window changes a card, since
/// the window shows none of the three (#538, #607). Returns the card as it
/// is then.
func replaceSides(of cardID: Int64, with content: CardContent, at now: Date, in db: Database) throws -> Card {
    let before = try existingCard(cardID, in: db)
    return try updateCard(
        cardID,
        setting: """
            front = ?, back = ?, frontHTML = ?, backHTML = ?, frontImage = ?, backImage = ?, frontSound = ?,
            backSound = ?, editedAt = ?
            """,
        to: [
            content.front, content.back, content.frontHTML, content.backHTML, content.frontImage?.rawValue,
            content.backImage?.rawValue, content.frontSound?.rawValue, content.backSound?.rawValue,
            before.hasSides(of: content) ? before.editedAt : now,
        ],
        in: db
    )
}

extension Card {
    /// Whether the card's front and back are those of `content`, each with
    /// its formatting, its image and its sound.
    fileprivate func hasSides(of content: CardContent) -> Bool {
        (front, back, frontImage, backImage, frontSound, backSound)
            == (
                content.front, content.back, content.frontImage, content.backImage, content.frontSound,
                content.backSound
            )
            && (frontHTML, backHTML) == (content.frontHTML, content.backHTML)
    }
}

/// A card's tags as the `card` table keeps them: a JSON array, which
/// `tagsFromJSON(_:)` reads back.
func tagsJSON(_ tags: [String]) throws -> String {
    String(decoding: try JSONEncoder().encode(tags), as: UTF8.self)
}

/// The tags `column`, a card's `tags` column, holds, as `tagsJSON(_:)` writes
/// them.
func tagsFromJSON(_ column: String) throws -> [String] {
    try JSONDecoder().decode([String].self, from: Data(column.utf8))
}

/// A card's other decks as the `card` table keeps them in `alsoIn`: a JSON
/// array, as its tags are, `[]` for none, which `otherDecksFromJSON(_:)`
/// reads back (#622).
func otherDecksJSON(_ decks: [String]) throws -> String {
    try tagsJSON(decks)
}

/// The other decks `column`, a card's `alsoIn` column, holds, as
/// `otherDecksJSON(_:)` writes them.
func otherDecksFromJSON(_ column: String) throws -> [String] {
    try tagsFromJSON(column)
}

/// `decks`, a card's other decks, each once, in their order, without `home`,
/// its home: as a card keeps them (#622).
func otherDecks(_ decks: [String], home: String) -> [String] {
    var seen: Set = [home]
    return decks.filter { seen.insert($0).inserted }
}

/// Keeps the other decks of the card with the id `cardID` in `db` as
/// `otherDecks(_:home:)` keeps them, once sync wrote its decks from a
/// record: a Ficha from before other decks moves a card's home by itself,
/// onto one of them too, which the record's `alsoIn` still names (#622).
/// Writes nothing when they're kept so already, or when there's no such
/// card.
func dropHomeFromOtherDecks(ofCard cardID: Int64, in db: Database) throws {
    guard let row = try Row.fetchOne(db, sql: "SELECT deck, alsoIn FROM card WHERE id = ?", arguments: [cardID])
    else {
        return
    }
    let home: String = try row.decode(forColumn: "deck")
    let stored = try otherDecksFromJSON(try row.decode(forColumn: "alsoIn"))
    let kept = otherDecks(stored, home: home)
    guard kept != stored else {
        return
    }
    try db.execute(sql: "UPDATE card SET alsoIn = ? WHERE id = ?", arguments: [try otherDecksJSON(kept), cardID])
}
