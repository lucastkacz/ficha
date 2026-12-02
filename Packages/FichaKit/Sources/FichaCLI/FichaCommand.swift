import ArgumentParser
import FichaCore
import FichaData
import Foundation

/// The `ficha` command: how an agent, such as Claude, reads and writes the
/// user's cards in a session they start, and adds new ones straight into
/// their decks (ADR 0001, ADR 0043). Like the app, it goes through the
/// engine, and it prints JSON for the agent, or, for `ficha deck export`, a
/// deck's `.ficha` (ADR 0044).
public struct FichaCommand: ParsableCommand {
    public static let configuration = CommandConfiguration(
        commandName: "ficha",
        abstract: "Add, read and change your cards and decks from the terminal.",
        discussion: "Every command prints its result as JSON, but `ficha deck export`, which writes a deck's file.",
        subcommands: [
            AddCommand.self, FixCommand.self, AttachCommand.self, DetachCommand.self, SetCardAsideCommand.self,
            CardsCommand.self, ChangeDeckCommand.self, AddToDeckCommand.self, RemoveFromDeckCommand.self,
            DecksCommand.self, DeckCommand.self,
            TagsCommand.self, TagCommand.self, TypesCommand.self, TypeCommand.self, PaceCommand.self, QueueCommand.self,
            RestoreCommand.self,
        ]
    )

    public init() {}

    /// Runs the command in the process's arguments on the database in the
    /// folder `dataFolder` names, or says why it names none, prints its result
    /// as JSON, or writes the file a `FileCommand` writes to standard output,
    /// and exits. A command that fails says why on standard error and
    /// exits with an error code. It runs on the system's time or, for Ficha
    /// Dev's CLI, on the time Ficha Dev's debug menu moved forward, as Ficha
    /// Dev does. The files it puts on cards come from `downloads` alone, the
    /// Downloads folder, when the CLI's sandbox lets it read no other. A
    /// restore, which would change the cards under the app that the CLI
    /// belongs to, `appName`, is refused while `appIsRunning` says it runs,
    /// before the database opens.
    public static func main(
        dataFolder: () throws -> URL, cardFilesOnlyIn downloads: URL?, runsOnDebugTime: Bool, appName: String,
        appIsRunning: @MainActor () -> Bool
    ) async -> Never {
        do {
            var command = try parseAsRoot()
            guard command is any EngineCommand || command is any FileCommand else {
                // `ficha` on its own, which prints the help.
                try command.run()
                Self.exit()
            }
            if let restore = command as? RestoreCommand, restore.copy != nil, await appIsRunning() {
                throw AppIsRunningError(appName: appName)
            }
            let folder = try dataFolder()
            let time: any TimeSource =
                if runsOnDebugTime {
                    try DebugTimeSource(savedIn: folder)
                } else {
                    SystemTimeSource()
                }
            let engine = try Engine(location: .folder(folder), time: time, cardFilesOnlyIn: downloads)
            if let fileCommand = command as? any FileCommand {
                let toATerminal = isatty(FileHandle.standardOutput.fileDescriptor) == 1
                let file = try await fileCommand.file(on: engine, toATerminal: toATerminal)
                do {
                    try FileHandle.standardOutput.write(contentsOf: file)
                } catch {
                    throw FileOutputError.standardOutput(String(describing: error))
                }
            } else if let engineCommand = command as? any EngineCommand {
                print(try json(await engineCommand.run(on: engine)))
            }
            Self.exit()
        } catch {
            Self.exit(withError: error)
        }
    }
}

/// A `ficha` subcommand, which reads or writes Lucas's cards through the engine.
protocol EngineCommand: ParsableCommand {
    /// Does the command's work on the cards, and returns what it prints: a
    /// file it puts on a card can take a while to come in.
    func run(on engine: Engine) async throws -> any Encodable
}

/// A `ficha` subcommand that writes a file to standard output in place of
/// JSON, which the shell redirects to a file, since the CLI's sandbox writes
/// nowhere outside its own container and the App Group's (ADR 0018,
/// ADR 0044): `ficha deck export`.
protocol FileCommand: ParsableCommand {
    /// The file the command writes from the cards, or an error when
    /// `toATerminal` says its standard output is a terminal, which would show
    /// the file's bytes, with a message that shows the redirect.
    func file(on engine: Engine, toATerminal: Bool) async throws -> Data
}

/// `value` as the CLI prints it: indented JSON, with its keys in order and its
/// dates in ISO 8601, in UTC.
func json(_ value: any Encodable) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    encoder.dateEncodingStrategy = .iso8601
    return String(decoding: try encoder.encode(value), as: UTF8.self)
}
