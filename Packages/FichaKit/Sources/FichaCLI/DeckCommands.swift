import ArgumentParser
import FichaCore
import FichaData
import Foundation

// The `ficha` CLI's control of decks (ADR 0024): `ficha decks` lists every
// deck, as the Sync tab lists them to choose from, Default included, and
// each of `ficha deck`'s commands, and `ficha change-deck`, makes one change
// through the engine's actions, as the Cards window does, so it syncs, and
// prints what it changed; but `ficha deck export`, which changes nothing and
// writes a deck's `.ficha` to standard output, as Share Deck… writes it
// (ADR 0044). None asks first: an agent runs it only in a session where Lucas
// asked for it (`CLAUDE.md`).

/// `ficha decks`: lists every deck.
struct DecksCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "decks",
        abstract: "List every deck, Default included, with its counts and what it has of its own.",
        discussion: """
            Decks come in the order a tree lists them, Default first, each deck inside another right after it. \
            Each says its whole name in "name", with "::" between a deck and a deck inside it, as in \
            "Idiomas::Inglés", or "" for Default, where a card lives when it has no other deck; in "cards", how \
            many cards live in it or in a deck inside it, set-aside ones too; in "due", how many of those are \
            due now and in your reviews, which those of a set-aside deck never are; in "setAside" whether it's \
            set aside on its own, which a deck inside it doesn't show; its own "color", "emoji" and "description", \
            each left out when it has none; and in "chosenToSync" whether you chose it to sync. `ficha queue` \
            prints its place in the queue new cards come from. While only the cards in chosen decks sync, it lists \
            your other devices' decks too, as Settings' Sync tab does. `ficha deck` changes them, and \
            `ficha change-deck` moves cards between them.
            """
    )

    func run(on engine: Engine) throws -> any Encodable {
        try PrintedDecks(of: engine).decks
    }
}

/// `ficha deck`: the commands that change decks.
struct DeckCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "deck",
        abstract: "Change your decks, one change a command, and print what changed, or write a deck's file.",
        discussion: """
            Name a deck by its whole name, as `ficha decks` prints it, with "::" between a deck and a deck inside \
            it, or "" for Default. Each change syncs to your other devices, as the Cards window's does, and none \
            asks first.
            """,
        subcommands: [
            MakeDeckCommand.self, RenameDeckCommand.self, DeleteDeckCommand.self, SetDeckAsideCommand.self,
            DeckColorCommand.self, DeckEmojiCommand.self, DeckDescriptionCommand.self, ChooseDeckToSyncCommand.self,
            QueueDeckCommand.self, ExportDeckCommand.self,
        ]
    )
}

/// `ficha deck make`: makes a deck.
struct MakeDeckCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "make",
        abstract: "Make a deck, which stays while it holds no card, and print it.",
        discussion: """
            A name with "::" makes it inside another deck, which it makes too when you have none by that name. A \
            deck that's there already stays as it is. A deck at the top can't take Default's name. For example:

              ficha deck make Idiomas::Inglés
            """
    )

    @Argument(help: "The deck's whole name.")
    var name: String

    func run(on engine: Engine) throws -> any Encodable {
        let name = try engine.makeDeck(named: name)
        return try PrintedDecks(of: engine).deck(name)
    }
}

/// `ficha deck rename`: renames or moves a deck.
struct RenameDeckCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "rename",
        abstract: "Rename a deck, or move it, with every deck inside it, and print it and the decks inside it.",
        discussion: """
            A new name with "::" moves the deck inside another, and one without moves it to the top. Every card \
            in it, or in a deck inside it, moves along, on every device, keeping its progress, its review log and its \
            tags, and the deck keeps its switch, color, emoji, description, choice to sync and place in the queue. \
            Onto a deck that exists, the two join, and the deck there keeps what it had of its own. Default is never \
            renamed, and no deck moves inside itself. For example:

              ficha deck rename Idiomas::Inglés Inglés
            """
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it.")
    var deck: String

    @Argument(help: "Its new whole name.")
    var newName: String

    func run(on engine: Engine) throws -> any Encodable {
        let deck = try PrintedDecks(of: engine).existing(deck)
        let name = try engine.renameDeck(deck, to: newName)
        return try PrintedDecks(of: engine).decks.filter { TagPath.isTag($0.name, within: name) }
    }
}

/// `ficha deck delete`: deletes a deck with its cards.
struct DeleteDeckCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "delete",
        abstract: "Delete a deck, with every deck inside it and every card in them, and print what it did.",
        discussion: """
            Every card in it, or in a deck inside it, set-aside ones too, is deleted with its review log, on every \
            device, whether or not it syncs, as in Anki. A card another device holds in it that wasn't in it here, \
            and that doesn't sync, moves to Default there. The decks' switches, colors, emoji, descriptions, choices \
            to sync and places in the queue go too. Nothing undoes it, but the daily backups keep what it deleted, \
            and `ficha restore` brings one back. Default is never deleted: to keep a deck's cards, move them first \
            with `ficha change-deck`. It prints the deck in "deck", the decks inside it that went with it in \
            "decksInside", and how many cards it deleted in "cards".
            """
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it.")
    var deck: String

    func run(on engine: Engine) throws -> any Encodable {
        try engine.deleteDeck(try PrintedDecks(of: engine).existing(deck))
    }
}

/// `ficha deck set-aside`: sets a deck aside, or stops.
struct SetDeckAsideCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "set-aside",
        abstract: "Set a deck aside, or with --off stop setting it aside, and print the deck.",
        discussion: """
            A set-aside deck's cards, and those of the decks inside it, are out of your reviews for now; they keep \
            their progress.
            """
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it, or \"\" for Default.")
    var deck: String

    @ArgumentParser.Flag(help: "Stop setting it aside instead.")
    var off = false

    func run(on engine: Engine) throws -> any Encodable {
        try PrintedDecks.changing(deck, on: engine) { deck in
            if off {
                try engine.stopSettingAside(deck: deck)
            } else {
                try engine.setAside(deck: deck)
            }
        }
    }
}

/// `ficha deck color`: gives a deck a color, or takes it away.
struct DeckColorCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "color",
        abstract: "Give a deck a color, or take its color away with none, and print the deck.",
        discussion: """
            The colors are Finder's: \(TagColor.allCases.map(\.rawValue).joined(separator: ", ")). A deck inside \
            it with no color of its own shows it.
            """
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it, or \"\" for Default.")
    var deck: String

    @Argument(help: ArgumentHelp("One of Finder's colors, or none.", valueName: "color"))
    var color: String

    func validate() throws {
        _ = try chosenColor(color, for: .deck)
    }

    func run(on engine: Engine) throws -> any Encodable {
        try PrintedDecks.changing(deck, on: engine) { try engine.setColor(chosenColor(color, for: .deck), ofDeck: $0) }
    }
}

/// `ficha deck emoji`: gives a deck an emoji, or takes it away.
struct DeckEmojiCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "emoji",
        abstract: "Give a deck an emoji, or take its emoji away with none, and print the deck.",
        discussion: "A deck inside it with no emoji of its own shows it."
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it, or \"\" for Default.")
    var deck: String

    @Argument(help: ArgumentHelp("One emoji, or none.", valueName: "emoji"))
    var emoji: String

    func run(on engine: Engine) throws -> any Encodable {
        try PrintedDecks.changing(deck, on: engine) { try engine.setEmoji(chosenEmoji(emoji), ofDeck: $0) }
    }
}

/// `ficha deck description`: gives a deck a description, or takes it away.
struct DeckDescriptionCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "description",
        abstract: "Give a deck a description, or take its description away with none, and print the deck.",
        discussion: """
            One or two lines on what the deck holds, at most \(Deck.longestDescription) characters, which travel \
            with it in its .ficha, as `ficha deck export` writes it. The decks inside it never take it. For example:

              ficha deck description "Arte argentino" "50 pinturas argentinas, del siglo XIX a hoy."
            """
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it, or \"\" for Default.")
    var deck: String

    @Argument(help: ArgumentHelp("Its description, or none.", valueName: "description"))
    var text: String

    func run(on engine: Engine) throws -> any Encodable {
        try PrintedDecks.changing(deck, on: engine) { deck in
            try engine.setDescription(text == "none" ? nil : text, ofDeck: deck)
        }
    }
}

/// `ficha deck choose-to-sync`: chooses a deck to sync, or not.
struct ChooseDeckToSyncCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "choose-to-sync",
        abstract: "Choose a deck to sync, or with --off untick it, and print the deck.",
        discussion: """
            While only the cards in chosen decks sync, as Settings' Sync tab chooses, a card syncs when its deck, \
            or a deck its deck sits inside, is chosen; Default can be chosen too. A card that stops syncing leaves \
            iCloud and stays on every device. Choosing between every card and chosen decks stays in Settings.
            """
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it, or \"\" for Default.")
    var deck: String

    @ArgumentParser.Flag(help: "Untick it instead.")
    var off = false

    func run(on engine: Engine) throws -> any Encodable {
        try PrintedDecks.changing(deck, on: engine) { try engine.setChosenToSync(!off, ofDeck: $0) }
    }
}

/// `ficha change-deck`: moves cards to a deck.
struct ChangeDeckCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "change-deck",
        abstract: "Move cards to a deck, as Change Deck… in the Cards window does, and print them.",
        discussion: """
            Name the deck by its whole name, as `ficha decks` prints it, with "::" between a deck and a deck \
            inside it, or "" for Default; one you have none by that name is made. Each card keeps its progress, its \
            review log and its tags. For example:

              ficha change-deck 12 15 --to Idiomas::Inglés
            """
    )

    @Argument(help: "The cards' ids, as `ficha cards` shows them.")
    var cardIDs: [Int64]

    @Option(help: ArgumentHelp("The deck's whole name, or \"\" for Default.", valueName: "deck"))
    var to: String

    func run(on engine: Engine) throws -> any Encodable {
        let cardIDs = Set(cardIDs)
        try engine.changeDeck(of: cardIDs, to: to)
        return try engine.cards().filter { cardIDs.contains($0.id) }
    }
}

/// `ficha deck export`: writes a deck's `.ficha` to standard output.
struct ExportDeckCommand: FileCommand {
    static let configuration = CommandConfiguration(
        commandName: "export",
        abstract: "Write a deck's .ficha to standard output, which you redirect to a file, to share the deck.",
        discussion: """
            The file holds every card in the deck and in the decks inside it, set-aside ones too, with their images \
            and sounds, and the deck's own emoji and description, and never where its cards stand or their review \
            log, as Share Deck… in the Cards window writes it. Another Ficha opens it with a double-click or Open \
            Deck…. It prints no JSON: the file goes to standard output, and on a terminal, with nothing \
            redirected, it refuses. A deck with no card has no file. For example:

              ficha deck export "Arte argentino" > "Arte argentino.ficha"
            """
    )

    @Argument(help: "The deck's whole name, as `ficha decks` prints it, or \"\" for Default.")
    var deck: String

    func file(on engine: Engine, toATerminal: Bool) throws -> Data {
        let printed = try PrintedDecks(of: engine)
        let name = try printed.existing(deck)
        guard printed.deck(name).cards > 0 else {
            throw EmptyDeckError(deck: deck)
        }
        let fileName = "\(DeckFile.fileName(ofDeck: name)).\(DeckFile.fileExtension)"
        guard !toATerminal else {
            throw TerminalOutputError(deck: deck, fileName: fileName)
        }
        // The engine writes a deck's file to a file alone, and the CLI's
        // sandbox writes nowhere but its own container, whose temporary
        // folder this is, and the App Group's, which holds the cards.
        let folder = URL.temporaryDirectory.appending(
            path: "Exported decks/\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: fileName)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            throw FileOutputError.temporaryFolder(fileName, String(describing: error))
        }
        do {
            try engine.export(.deck(name), to: file)
        } catch EngineError.unwritableFile {
            // The engine logs the system's reason, and its message would
            // have the user choose another folder, which here they can't.
            throw FileOutputError.temporaryFolder(
                fileName, "Ficha's log, subsystem com.lucastkacz.ficha, says why")
        }
        do {
            return try Data(contentsOf: file)
        } catch {
            throw FileOutputError.temporaryFolder(fileName, String(describing: error))
        }
    }
}

/// A deck as `ficha decks` prints it.
struct PrintedDeck: Encodable, Equatable {
    let name: String
    let cards: Int
    let due: Int
    let setAside: Bool
    let color: String?
    let emoji: String?
    let description: String?
    let chosenToSync: Bool
}

extension PrintedDeck {
    /// The deck `name` with nothing of its own and no card, as a command
    /// would print a deck `ficha decks` doesn't list, which no command leaves
    /// a deck it changed, since each keeps its row, or Default, always listed.
    init(withNothingNamed name: String) {
        self.init(
            name: name, cards: 0, due: 0, setAside: false, color: nil, emoji: nil, description: nil,
            chosenToSync: false)
    }
}

/// Every deck as `ficha decks` prints it, read from the engine at once.
struct PrintedDecks {
    /// Every deck, in the order a tree lists them, Default first.
    let decks: [PrintedDeck]

    /// The decks `engine` holds now, every one, as the Sync tab lists them,
    /// each with its counts by the engine's scheduling settings, read together.
    init(of engine: Engine) throws {
        let scheduler = try engine.progressSettings().scheduler
        decks = try engine.countedDecks(with: scheduler, asTheSyncTabLists: true).map { counted in
            let (deck, count) = (counted.deck, counted.counts)
            return PrintedDeck(
                name: deck.name, cards: count.cards, due: count.due, setAside: deck.isSetAside,
                color: deck.color?.rawValue, emoji: deck.emoji, description: deck.description,
                chosenToSync: deck.chosenToSync)
        }
    }

    /// The deck `name` names: Default for `Deck.defaultName`, which is
    /// always there, or a deck's whole name, its levels cleaned up as a
    /// card's deck's are; or an error when it's blank or no deck has it.
    func existing(_ name: String) throws -> String {
        guard name != Deck.defaultName else {
            return name
        }
        guard let normalized = TagPath.normalized(name) else {
            throw EngineError.blankDeckName
        }
        guard decks.contains(where: { $0.name == normalized }) else {
            throw UnknownDeckError(deck: name)
        }
        return normalized
    }

    /// The deck named `name` as it stands now: as `ficha decks` lists it, or
    /// with nothing of its own and no card when it doesn't.
    func deck(_ name: String) -> PrintedDeck {
        decks.first { $0.name == name } ?? PrintedDeck(withNothingNamed: name)
    }

    /// Makes `change` to the deck `name` names, checked as `existing(_:)`
    /// checks it, on `engine`, and returns the deck as it stands then: what
    /// each `ficha deck` command that changes a deck's own does.
    static func changing(_ name: String, on engine: Engine, _ change: (String) throws -> Void) throws -> PrintedDeck {
        let deck = try PrintedDecks(of: engine).existing(name)
        try change(deck)
        return try PrintedDecks(of: engine).deck(deck)
    }
}

/// A deck a `ficha deck` command names that no device has. Its message says
/// where the decks are.
struct UnknownDeckError: LocalizedError {
    /// The name, as it was given.
    let deck: String

    var errorDescription: String? {
        """
        You have no deck named “\(deck)”, so nothing changed. `ficha decks` lists yours, each by its whole name, \
        with “::” between a deck and a deck inside it, and Default as "". `ficha deck make` makes one.
        """
    }
}

/// A deck `ficha deck export` names that holds no card, in it or in a deck
/// inside it, so it has no file: another Ficha opens no deck's file without
/// a card, as Share Deck… is off for it. Its message says how to add some.
struct EmptyDeckError: LocalizedError {
    /// The name, as it was given.
    let deck: String

    var errorDescription: String? {
        """
        Your deck “\(deck)” holds no card, in it or in a deck inside it, so it has no .ficha to write: another \
        Ficha opens none without a card. `ficha add` adds cards to it.
        """
    }
}

/// `ficha deck export` run with its standard output on a terminal, which
/// would show the file's bytes. Its message shows the redirect that writes
/// it to a file.
struct TerminalOutputError: LocalizedError {
    /// The deck's name, as it was given.
    let deck: String
    /// The name of the deck's file, as Share Deck… names it.
    let fileName: String

    var errorDescription: String? {
        """
        `ficha deck export` writes the deck's .ficha to standard output, a terminal here, so nothing was written. \
        Redirect it to a file, as in:

          ficha deck export \(shellQuoted(deck)) > \(shellQuoted(fileName))
        """
    }
}

/// What kept a `FileCommand`, `ficha deck export`, from writing its file:
/// the CLI writes a deck's `.ficha` in its container's temporary folder
/// first, since the engine writes a deck's file to a file alone, and then to
/// standard output. Each message says what happened, with the system's
/// reason or where Ficha's log holds it, and what to do.
enum FileOutputError: LocalizedError {
    /// The file `fileName` couldn't be written in, or read back from, the
    /// CLI's temporary folder: `reason` is the system's reason, or where
    /// Ficha's log holds it, as the engine logs it.
    case temporaryFolder(_ fileName: String, _ reason: String)
    /// The file couldn't be written to standard output, for the reason
    /// `reason`.
    case standardOutput(_ reason: String)

    var errorDescription: String? {
        switch self {
        case .temporaryFolder(let fileName, let reason):
            """
            `ficha deck export` couldn't write “\(fileName)” in its own temporary folder, so nothing was written \
            (\(reason)). Check that your Mac's disk has room, and run it again.
            """
        case .standardOutput(let reason):
            """
            `ficha` couldn't write the file to standard output, so the file you redirected it to may be cut short \
            (\(reason)). Check that the disk you redirect it to has room and that you can write there, delete that \
            file, and run it again.
            """
        }
    }
}

/// `text` as a shell reads it back as one word: as it is when it holds only
/// letters, digits and `.`, `_`, `-`, `:` or `/`, or else in double quotes,
/// with the characters a shell reads inside them escaped.
private func shellQuoted(_ text: String) -> String {
    let plain = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-:/"))
    guard !text.isEmpty, text.unicodeScalars.allSatisfy(plain.contains) else {
        let escaped = text.reduce(into: "") { quoted, character in
            if "\"\\$`".contains(character) {
                quoted.append("\\")
            }
            quoted.append(character)
        }
        return "\"\(escaped)\""
    }
    return text
}
