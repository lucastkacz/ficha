import Foundation

/// The text file of cards a deck's `.ficha` holds, as Ficha writes and reads
/// it, and a text Import Cards… is given, a CSV, TSV or text file or pasted
/// text, of which it reads the front and the back alone (ADR 0058), in the
/// shape of Anki's "Notes in Plain Text": UTF-8 text, one card per line,
/// its columns separated by tabs, commas or semicolons, with a field in
/// quotes when it holds the separator, a quote or a line break, and a quote
/// inside it doubled. Its columns are, in order, the card's
/// front, back, tags, type and source, of which a line may leave out the
/// last three. The type is one of the four
/// Ficha comes with, by its raw value, or a user type, by its name, as
/// `CardType.writtenName` writes it, which an import makes when the user has
/// none by that name only in a file whose `#columns` header names the Type
/// column (`ImportReading.typeColumnIsNamed`). A line starting with `#` is a
/// comment, and so is a blank one. In the `.ficha`, with the images and the
/// sounds of its cards, a column for each side and each kind, which the `#columns`
/// header names, names its image or its sound. A `Both ways` column, which
/// the header names too, holds any text for a card that goes both ways, as
/// Anki's "Add Reverse" field does for a note that makes a reversed card. A
/// `Deck` column, which the header names, or Anki's `#deck column` header
/// numbers, holds the card's deck by its whole name, with `::` between a
/// deck and a deck inside it, as Anki writes its decks, or nothing for none.
/// A `Front HTML` and a `Back HTML` column, which the header names too, hold
/// a side's formatting as HTML (ADR 0052, #619), beside its plain text in
/// the Front or Back column, which a Ficha from before them, or Anki, reads
/// alone: a line with a side's HTML takes the side's text from it.
public enum CardsTextFile {
    /// A column of the file.
    public enum Column: String, Sendable, CaseIterable {
        case front = "Front"
        case back = "Back"
        case tags = "Tags"
        case type = "Type"
        case source = "Source"
        /// The card's deck, by its whole name, or blank for none.
        case deck = "Deck"
        /// The name of the front's image, a file in the zip beside the text
        /// file, or blank for none.
        case frontImage = "Front image"
        /// The name of the back's image, as the front's.
        case backImage = "Back image"
        /// The name of the front's sound, a file in the zip beside the text
        /// file, or blank for none.
        case frontSound = "Front sound"
        /// The name of the back's sound, as the front's.
        case backSound = "Back sound"
        /// Any text for a card that goes both ways, which an export writes
        /// as `y`, or blank for one that goes one way.
        case bothWays = "Both ways"
        /// The front's formatting as HTML, whose plain text is the front's,
        /// or blank for none.
        case frontHTML = "Front HTML"
        /// The back's formatting as HTML, as the front's.
        case backHTML = "Back HTML"

        /// Whether it holds a side's formatting.
        var isFormatting: Bool {
            self == .frontHTML || self == .backHTML
        }

        /// Whether it names a side's image.
        var isImage: Bool {
            self == .frontImage || self == .backImage
        }

        /// Whether it names a side's sound.
        var isSound: Bool {
            self == .frontSound || self == .backSound
        }

        /// Whether it names a side's file, an image or a sound.
        var isFile: Bool {
            isImage || isSound
        }

        /// Whether a line holds it as it is, never read as plain text from
        /// HTML when `#html` says its fields hold HTML: the tags, the deck, a
        /// side's file, and a side's formatting, which is HTML whatever the
        /// header says.
        var isNeverHTML: Bool {
            self == .tags || self == .deck || isFile || isFormatting
        }

        /// Whether a file has it only when a header names it, as an export
        /// writes it only when a card needs it: a side's file, Both ways, a
        /// side's formatting, or the deck, which Anki's `#deck column` header
        /// numbers too.
        var comesOnlyByName: Bool {
            isFile || self == .bothWays || self == .deck || isFormatting
        }
    }

    /// The cards in the file `data` holds, in its order, and the lines it
    /// left out, with why, or why it can't be read at all. `images` and
    /// `sounds` look up each image and each sound a line names for a side,
    /// by the name it gives: a side left with neither text, an image nor a
    /// sound by a file that isn't found leaves the line out, and one with
    /// something else comes in without that file. Without them, as for a
    /// text file alone, no file is found. A sound takes a while to come in,
    /// so `sounds` may wait. With `frontAndBackAlone`, as Import Cards…
    /// reads a text into a deck (#674, ADR 0058), a file without a
    /// `#columns` header gives its first two columns as the front and the
    /// back, and leaves the rest out, where it would read a third, a fourth
    /// and a fifth as the tags, the type and the source; one with the header
    /// reads what it names.
    public static func read(
        _ data: Data, frontAndBackAlone: Bool = false, images: (String) -> ImageLookup = { _ in .missing },
        sounds: (String) async -> SoundLookup = { _ in .missing }
    ) async throws(CardsFileProblem) -> ImportReading {
        guard let text = String(validating: data, as: UTF8.self) else {
            throw .notUTF8
        }
        var file = Lines(text)
        let headers = try Headers(file.headerLines())
        let separator = headers.separator ?? file.guessedSeparator()
        let columns = try ColumnMap(headers, separatedBy: separator, frontAndBackAlone: frontAndBackAlone)
        var cards: [ImportedCard] = []
        var leftOut: [LeftOutLine] = []
        while let record = file.nextRecord(separatedBy: separator) {
            switch record {
            case .fields(let fields, let line):
                do throws(LeftOut) {
                    cards.append(
                        try await card(
                            in: fields, on: line, columns: columns, isHTML: headers.isHTML, images: images,
                            sounds: sounds))
                } catch {
                    leftOut.append(error.line)
                }
            case .leftOut(let line):
                leftOut.append(line)
            }
        }
        return ImportReading(cards: cards, leftOut: leftOut, typeColumnIsNamed: columns.namesType)
    }

    /// The tags a tags column holds: separated by spaces, as Anki separates
    /// them, with an underscore standing for a space inside a tag, since a
    /// tag in Ficha can hold one. A tag repeated is the tag once.
    public static func tags(inColumn text: String) -> [String] {
        var tags: [String] = []
        for word in text.split(whereSeparator: \.isWhitespace) {
            let tag = word.replacingOccurrences(of: "_", with: " ")
            if !tags.contains(tag) {
                tags.append(tag)
            }
        }
        return tags
    }

    /// The text of a file holding `cards`, in their order, as Ficha exports
    /// them, each with its deck's whole name, or an empty one for Default:
    /// `read` reads it back as the same cards, and Anki as notes with a
    /// front, a back and tags, in their decks. Its headers say that tabs
    /// separate its columns, that its fields hold no HTML to read as text,
    /// which columns it has, by their names, and which one holds the tags;
    /// then each card has a line with its front, back, tags, type and
    /// source, and a blank field for what it lacks. When a card lives in a
    /// deck other than Default, every line also names its card's deck, or
    /// leaves the field blank for Default, and a header says which column
    /// holds the decks, as Anki's `#deck column` does. When a card has an
    /// image, every line also names the image of its front and of its back,
    /// by the name Ficha keeps it by, which is the name of its file in the
    /// zip the text goes in; and when a card has a sound, the sound of each
    /// side, the same way. When a card goes both ways, every line also says
    /// whether its card does, with `y` or a blank field. When a side of a
    /// card has formatting, every line also holds the HTML of its front and
    /// of its back, or a blank field for a side with none, while its Front
    /// and Back columns keep the plain text, which `#html:false` says.
    public static func text(of cards: [ExportedCard]) -> String {
        let hasDecks = cards.contains { !$0.deck.isEmpty }
        let hasImages = cards.contains { !$0.content.images.isEmpty }
        let hasSounds = cards.contains { !$0.content.sounds.isEmpty }
        let hasBothWays = cards.contains(where: \.bothWays)
        let hasFormatting = cards.contains { $0.content.frontHTML != nil || $0.content.backHTML != nil }
        let columns = Column.allCases.filter {
            (hasDecks || $0 != .deck) && (hasImages || !$0.isImage) && (hasSounds || !$0.isSound)
                && (hasBothWays || $0 != .bothWays) && (hasFormatting || !$0.isFormatting)
        }
        var lines = [
            "#separator:tab",
            "#html:false",
            "#columns:" + columns.map(\.rawValue).joined(separator: "\t"),
        ]
        if let tags = columns.firstIndex(of: .tags) {
            lines.append("#tags column:\(tags + 1)")
        }
        if let deck = columns.firstIndex(of: .deck) {
            lines.append("#deck column:\(deck + 1)")
        }
        for card in cards {
            lines.append(columns.map { written(field($0, of: card)) }.joined(separator: "\t"))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// A card as an export writes it: what it holds, its deck's whole name,
    /// or an empty one for Default, and whether it goes both ways.
    public struct ExportedCard: Sendable {
        public let content: CardContent
        public let deck: String
        public let bothWays: Bool

        public init(content: CardContent, deck: String, bothWays: Bool) {
            self.content = content
            self.deck = deck
            self.bothWays = bothWays
        }
    }

    /// What `card` holds in `column`, before it's written.
    private static func field(_ column: Column, of card: ExportedCard) -> String {
        let content = card.content
        return switch column {
        case .front: content.front
        case .back: content.back
        case .tags: tagsColumn(holding: content.tags)
        case .type: content.type?.writtenName ?? ""
        case .source: content.source ?? ""
        case .deck: card.deck
        case .frontImage: content.frontImage?.rawValue ?? ""
        case .backImage: content.backImage?.rawValue ?? ""
        case .frontSound: content.frontSound?.rawValue ?? ""
        case .backSound: content.backSound?.rawValue ?? ""
        case .bothWays: card.bothWays ? "y" : ""
        case .frontHTML: content.frontHTML ?? ""
        case .backHTML: content.backHTML ?? ""
        }
    }

    /// What a tags column holds for `tags`, which `tags(inColumn:)` reads
    /// back: the tags separated by spaces, with an underscore for each space
    /// inside a tag.
    private static func tagsColumn(holding tags: [String]) -> String {
        tags.map { tag in String(tag.map { $0.isWhitespace ? "_" : $0 }) }.joined(separator: " ")
    }

    /// `field` as a line of the file holds it: in quotes, with each quote in
    /// it doubled, when it holds a tab, a quote or a line break, or starts
    /// with `#`, which would make the line a comment; as it is otherwise.
    private static func written(_ field: String) -> String {
        let needsQuotes =
            field.unicodeScalars.first == "#"
            || field.unicodeScalars.contains { ["\t", "\"", "\n", "\r"].contains($0) }
        guard needsQuotes else {
            return field
        }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// The card that `fields`, the columns of the record on `line`, make,
    /// each the column `columns` says, and as plain text when `isHTML`, but
    /// its tags, its deck, its files' names and its sides' formatting, with
    /// the images `images` finds and the sounds `sounds` finds, in its deck,
    /// its levels cleaned up as a tag's are; or the line left out, with why
    /// it makes none. A side with its HTML takes its text from the HTML.
    private static func card(
        in fields: [String], on line: Int, columns: ColumnMap, isHTML: Bool, images: (String) -> ImageLookup,
        sounds: (String) async -> SoundLookup
    ) async throws(LeftOut) -> ImportedCard {
        guard fields.count > 1 else {
            throw LeftOut(line: line, reason: .oneColumn)
        }
        var values: [Column: String] = [:]
        for (index, field) in fields.enumerated() {
            if let column = columns.column(at: index), values[column] == nil {
                values[column] = isHTML && !column.isNeverHTML ? plainText(fromHTML: field) : field
            }
        }
        let frontHTML = nonBlank(values[.frontHTML])
        let backHTML = nonBlank(values[.backHTML])
        let front = frontHTML.map { plainText(fromHTML: $0) } ?? values[.front] ?? ""
        let back = backHTML.map { plainText(fromHTML: $0) } ?? values[.back] ?? ""
        let (frontImage, frontSound) = try await files(
            beside: front, image: values[.frontImage], sound: values[.frontSound], on: line, images: images,
            sounds: sounds)
        let (backImage, backSound) = try await files(
            beside: back, image: values[.backImage], sound: values[.backSound], on: line, images: images,
            sounds: sounds)
        guard
            let content = CardContent(
                type: nil, front: front, back: back, tags: tags(inColumn: values[.tags] ?? ""),
                source: values[.source], frontImage: frontImage, backImage: backImage, frontSound: frontSound,
                backSound: backSound, frontHTML: frontHTML, backHTML: backHTML)
        else {
            throw LeftOut(
                line: line,
                reason: CardContent.isBlank(front, image: frontImage, sound: frontSound) ? .blankFront : .blankBack)
        }
        return ImportedCard(
            content: content, typeName: nonBlank(values[.type]), bothWays: nonBlank(values[.bothWays]) != nil,
            line: line, deck: values[.deck].flatMap(TagPath.normalized))
    }

    /// The image and the sound a side with `text` gets from what its image
    /// and sound columns hold, if anything, `imageName` and `soundName`,
    /// which `images` and `sounds` look up: each file found, or none when its
    /// column is blank or it isn't found. A side left with neither text, an
    /// image nor a sound by a file that isn't found leaves the line on
    /// `line` out, saying why for its image, or else for its sound.
    private static func files(
        beside text: String, image imageName: String?, sound soundName: String?, on line: Int,
        images: (String) -> ImageLookup, sounds: (String) async -> SoundLookup
    ) async throws(LeftOut) -> (image: ImageName?, sound: SoundName?) {
        let imageName = nonBlank(imageName)
        let soundName = nonBlank(soundName)
        let imageLookup = imageName.map(images)
        var soundLookup: SoundLookup?
        if let soundName {
            soundLookup = await sounds(soundName)
        }
        let image: ImageName? = if case .found(let image)? = imageLookup { image } else { nil }
        let sound: SoundName? = if case .found(let sound)? = soundLookup { sound } else { nil }
        guard CardContent.isBlank(text, image: image, sound: sound) else {
            return (image, sound)
        }
        // A side left blank found neither file its columns name.
        if let imageName, let imageLookup {
            throw LeftOut(
                line: line, reason: imageLookup == .unreadable ? .notAnImage(imageName) : .missingImage(imageName))
        }
        if let soundName, let soundLookup {
            throw LeftOut(
                line: line, reason: soundLookup == .unreadable ? .notASound(soundName) : .missingSound(soundName))
        }
        return (nil, nil)
    }
}

/// A line left out, as reading it throws it, on its way to the list of lines
/// left out.
private struct LeftOut: Error {
    let line: LeftOutLine

    init(line: Int, reason: LeftOutLine.Reason) {
        self.line = LeftOutLine(line: line, reason: reason)
    }
}

/// Why the text file of cards a deck's `.ficha` holds, or the zip itself,
/// can't be read at all, rather than some of its lines: the engine logs it,
/// and refuses the file as a damaged deck's file (`DeckFileProblem`).
public enum CardsFileProblem: Error, Sendable, Equatable {
    /// It couldn't be opened or read, as the engine finds when it opens it.
    case cannotOpen
    /// It isn't UTF-8 text.
    case notUTF8
    /// Its `#separator` header names this, which isn't a separator.
    case unknownSeparator(String)
    /// Its `#html` header says this, which is neither true nor false.
    case unknownHTML(String)
    /// Its header `header`, like `tags column`, which says which column
    /// holds something, says `value`, which isn't a column's number.
    case unknownColumnNumber(header: String, value: String)
    /// Its `#columns` header names no column `column`, which every card
    /// needs: a front or a back.
    case missingColumn(CardsTextFile.Column)
    /// It's a zip that can't be read as one: it's damaged, or not a zip.
    case unreadableZip
    /// It's a zip that holds no text file of cards.
    case noTextFileInZip
    /// It's a zip that holds several text files of cards, these, of which
    /// Ficha wouldn't know which to import.
    case severalTextFilesInZip([String])
}

/// The separators a `#separator` header can name, by the names it takes for
/// them, as Anki's: a tab, a comma or a semicolon, which Ficha also tells
/// apart without a header, and a space, a pipe or a colon.
private let separatorNames: [String: Unicode.Scalar] = [
    "tab": "\t", "comma": ",", "semicolon": ";", "space": " ", "pipe": "|", "colon": ":",
]

/// What the file's headers say, the `#key:value` lines at its top, as Anki
/// writes and reads them: its keys in any case, and each other `#` line a
/// comment.
private struct Headers {
    /// The separator `#separator` names, or nil without it.
    var separator: Unicode.Scalar?
    /// Whether `#html` says its fields hold HTML, which isn't so without it.
    var isHTML = false
    /// What `#columns` says, the columns' names separated by the file's
    /// separator, or nil without it.
    var columnNames: String?
    /// The column, from 0, that `#tags column` says holds the tags, or nil
    /// without it.
    var tagsColumn: Int?
    /// The column, from 0, that `#deck column` says holds the decks, or nil
    /// without it.
    var deckColumn: Int?
    /// The columns, from 0, that `#guid column` and `#notetype column` say
    /// hold an Anki note's id and note type, which Ficha leaves out.
    var skippedColumns: Set<Int> = []

    init(_ lines: [String]) throws(CardsFileProblem) {
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else {
                continue
            }
            let key = line[line.index(after: line.startIndex)..<colon].trimmingCharacters(in: .whitespaces)
                .lowercased()
            let value = String(line[line.index(after: colon)...])
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            switch key {
            case "separator":
                let literal = value.unicodeScalars.count == 1 ? value.unicodeScalars.first : nil
                guard
                    let separator = separatorNames[trimmed.lowercased()]
                        ?? literal.flatMap({ literal in separatorNames.values.first { $0 == literal } })
                else {
                    throw .unknownSeparator(trimmed)
                }
                self.separator = separator
            case "html":
                switch trimmed.lowercased() {
                case "true": isHTML = true
                case "false": isHTML = false
                default: throw .unknownHTML(trimmed)
                }
            case "columns":
                columnNames = value
            case "tags column":
                tagsColumn = try Self.column(trimmed, in: key)
            case "deck column":
                deckColumn = try Self.column(trimmed, in: key)
            case "guid column", "notetype column":
                if let column = try Self.column(trimmed, in: key) {
                    skippedColumns.insert(column)
                }
            default:
                break
            }
        }
    }

    /// The column, from 0, that `text` numbers, counted from 1, as the
    /// header `header` says it, or nil for 0, which names none.
    private static func column(_ text: String, in header: String) throws(CardsFileProblem) -> Int? {
        guard let number = Int(text), number >= 0 else {
            throw .unknownColumnNumber(header: header, value: text)
        }
        return number == 0 ? nil : number - 1
    }
}

/// Which column of the file each column of a line is, by its place: the
/// tags and the decks where `#tags column` and `#deck column` put them,
/// nothing where the other column headers put what Ficha leaves out, and the
/// others as `#columns` names them, or else, in order, the front, the back,
/// the tags, the type and the source, without the tags when a header puts
/// them elsewhere. A column beyond those, or one `#columns` names otherwise,
/// is left out: the deck, image, sound, Both ways and HTML columns come only
/// by a header, so a file without headers reads as before them. For Import
/// Cards…, the columns that go by their place are the front and the back
/// alone.
private struct ColumnMap {
    /// The columns a header numbers, the tags' and the decks', by their
    /// place: the tags' first, when both headers number one place.
    private let numbered: [Int: CardsTextFile.Column]
    private let skippedColumns: Set<Int>
    /// The columns `#columns` names, by their place, or nil without it.
    private let named: [CardsTextFile.Column?]?
    /// The columns that go by their place, in order, without `#columns`.
    private let unplaced: [CardsTextFile.Column]

    init(_ headers: Headers, separatedBy separator: Unicode.Scalar, frontAndBackAlone: Bool)
        throws(CardsFileProblem)
    {
        let numbered = [(headers.deckColumn, CardsTextFile.Column.deck), (headers.tagsColumn, .tags)]
            .reduce(into: [Int: CardsTextFile.Column]()) { numbered, header in
                if let place = header.0 {
                    numbered[place] = header.1
                }
            }
        self.numbered = numbered
        skippedColumns = headers.skippedColumns
        unplaced = CardsTextFile.Column.allCases.filter {
            !$0.comesOnlyByName && !numbered.values.contains($0)
                && (!frontAndBackAlone || $0 == .front || $0 == .back)
        }
        guard let columnNames = headers.columnNames else {
            named = nil
            return
        }
        var names = Lines(columnNames)
        var named: [CardsTextFile.Column?] = []
        if case .fields(let fields, _)? = names.nextRecord(separatedBy: separator) {
            for name in fields {
                let column = CardsTextFile.Column.allCases.first {
                    $0.rawValue.lowercased() == name.trimmingCharacters(in: .whitespaces).lowercased()
                }
                // A column named twice is the first one, and a header's
                // number goes before a name.
                let isLeftOut = column.map { named.contains($0) || numbered.values.contains($0) } ?? true
                named.append(isLeftOut ? nil : column)
            }
        }
        for needed in [CardsTextFile.Column.front, .back] where !named.contains(needed) {
            throw .missingColumn(needed)
        }
        self.named = named
    }

    /// Whether `#columns` names the Type column, so that a line's type is
    /// read by name rather than by its place.
    var namesType: Bool {
        named?.contains(.type) == true
    }

    /// The column of the file a line's column at `index`, from 0, is, or nil
    /// when Ficha leaves it out.
    func column(at index: Int) -> CardsTextFile.Column? {
        if let column = numbered[index] {
            return column
        }
        if skippedColumns.contains(index) {
            return nil
        }
        if let named {
            return index < named.count ? named[index] : nil
        }
        let placedBefore = skippedColumns.union(numbered.keys).count { $0 < index }
        let place = index - placedBefore
        return place < unplaced.count ? unplaced[place] : nil
    }
}

/// A record of the file: a line's columns, or a line left out, with why.
private enum Record {
    /// The fields of the record that starts on `line`.
    case fields([String], line: Int)
    case leftOut(LeftOutLine)
}

/// The file's text, read from its start: its comments, its blank lines and
/// its records, each a line or several, when a quoted field holds a line
/// break.
private struct Lines {
    private let scalars: [Unicode.Scalar]
    private var index = 0
    /// The line `index` is on, counted from 1.
    private var line = 1

    /// The file's text, without the byte order mark a file may start with,
    /// and with its line breaks as `\n`, whether they were `\r\n` or `\r`.
    init(_ text: String) {
        var scalars = Array(
            text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
                .unicodeScalars)
        if scalars.first == "\u{FEFF}" {
            scalars.removeFirst()
        }
        self.scalars = scalars
    }

    private var current: Unicode.Scalar? {
        index < scalars.count ? scalars[index] : nil
    }

    private mutating func advance() {
        if current == "\n" {
            line += 1
        }
        index += 1
    }

    /// The header lines at the file's top, each starting with `#`, up to the
    /// first line that doesn't, which it moves to.
    mutating func headerLines() -> [String] {
        var lines: [String] = []
        while current == "#" {
            var header = String.UnicodeScalarView()
            while let scalar = current, scalar != "\n" {
                header.append(scalar)
                advance()
            }
            advance()
            lines.append(String(header))
        }
        return lines
    }

    /// Moves to the start of the next line.
    private mutating func skipLine() {
        while let scalar = current, scalar != "\n" {
            advance()
        }
        advance()
    }

    /// Skips comments and blank lines, up to the next record, if there's one.
    private mutating func skipToRecord() {
        while let scalar = current {
            if scalar == "#" {
                skipLine()
                continue
            }
            var next = index
            while next < scalars.count, scalars[next] != "\n", scalars[next].properties.isWhitespace {
                next += 1
            }
            guard next == scalars.count || scalars[next] == "\n" else {
                return
            }
            while index < next {
                advance()
            }
            advance()
        }
    }

    /// The separator the file's first record uses, outside its quoted
    /// fields: a tab if it has one, else a semicolon, else a comma. A record
    /// with none of them has one column, whatever separates the file's.
    func guessedSeparator() -> Unicode.Scalar {
        var lines = self
        lines.skipToRecord()
        var isQuoted = false
        var found: Set<Unicode.Scalar> = []
        while let scalar = lines.current, isQuoted || scalar != "\n" {
            if scalar == "\"" {
                isQuoted.toggle()
            } else if !isQuoted {
                found.insert(scalar)
            }
            lines.advance()
        }
        return ["\t", ";", ","].first { found.contains($0) } ?? "\t"
    }

    /// The next record, with its fields separated by `separator`, or nil at
    /// the end of the file. A record whose quoted field is never closed is
    /// left out, and the next record starts on the line after it; one with a
    /// stray quote is left out up to the end of the line the quote is on.
    mutating func nextRecord(separatedBy separator: Unicode.Scalar) -> Record? {
        skipToRecord()
        guard current != nil else {
            return nil
        }
        let start = (index: index, line: line)
        var fields: [String] = []
        var field = String.UnicodeScalarView()
        while true {
            if current == "\"" {
                advance()
                var isClosed = false
                while let scalar = current {
                    advance()
                    if scalar != "\"" {
                        field.append(scalar)
                    } else if current == "\"" {
                        field.append("\"")
                        advance()
                    } else {
                        isClosed = true
                        break
                    }
                }
                guard isClosed else {
                    (index, line) = start
                    skipLine()
                    return .leftOut(LeftOutLine(line: start.line, reason: .unclosedQuote))
                }
                guard current == nil || current == "\n" || current == separator else {
                    skipLine()
                    return .leftOut(LeftOutLine(line: start.line, reason: .strayQuote))
                }
            } else {
                while let scalar = current, scalar != separator, scalar != "\n" {
                    field.append(scalar)
                    advance()
                }
            }
            fields.append(String(field))
            field = String.UnicodeScalarView()
            let end = current
            advance()
            if end != separator {
                return .fields(fields, line: start.line)
            }
        }
    }
}
