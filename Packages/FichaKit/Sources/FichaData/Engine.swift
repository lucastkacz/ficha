import FichaCore
import FichaSVG
import Foundation
internal import GRDB
// SQLite's own API, for what GRDB leaves to it: keeping the side files.
internal import SQLite3
import os

/// The engine's log, for FichaData's files.
let logger = Logger(subsystem: "com.lucastkacz.ficha", category: "engine")

/// Where the engine keeps the database.
public enum DatabaseLocation: Sendable {
    /// A file in this data folder, which is created if it doesn't exist yet.
    case folder(URL)
    /// In memory, gone with the engine: for tests and the import-preview tool.
    case inMemory
}

/// The engine: the one way the app and the `ficha` CLI read and write Lucas's
/// cards (ADRs 0004 and 0005). It owns the database and its migrations, and
/// writes each change in one transaction. The app and the CLI each open their
/// own engine on the same database, and each hears about the other's changes.
public struct Engine: Sendable {
    let database: any DatabaseWriter
    let databaseChanges: DatabaseChanges
    /// The data folder the database is in, or nil when it's in memory.
    let dataFolder: URL?
    let time: any TimeSource
    /// Where the review log's entries the engine writes get their IDs
    /// unique across devices: random ones, except in tests and the render
    /// tool.
    let ids: any IDSource
    /// The device's calendar, by whose clock Ficha's days are counted, from
    /// the hour the settings say (ADR 0045), and a backup's days and weeks,
    /// from midnight.
    let calendar: Calendar
    /// Where the images on cards are kept: the Images folder beside the
    /// database, or memory with it.
    let images: FileStore<ImageName>
    /// Where the sounds on cards are kept: the Sounds folder beside the
    /// database, or memory with it.
    let sounds: FileStore<SoundName>
    /// The Downloads folder, when the files the `ficha` CLI puts on cards may
    /// come from there alone, as in its sandbox (ADR 0018), or nil when they
    /// may come from anywhere.
    let cardFilesOnlyIn: URL?
    /// A new SVG drawer for each import's SVGs, or nil when its imports draw
    /// none.
    let newSVGDrawer: (@Sendable () -> any SVGDrawer)?

    /// Opens the database at `location`, creating it if it doesn't exist yet,
    /// and migrates it to this version's schema. Before migrating a database
    /// that an older version of Ficha left, it saves a copy before an update in
    /// the Backups folder, where it first moves those that versions before
    /// backups left next to the database. A database that a newer version
    /// migrated is refused, and left as it was. The review log's entries it
    /// writes get their IDs from `ids`, random ones except in tests. Ficha's
    /// days start at the hour the settings say (ADR 0045), and a backup's days
    /// and weeks at midnight, by `calendar`: the device's, except in tests and
    /// the render tool. The files the `ficha` CLI puts on cards come from
    /// `downloads` alone, the Downloads folder, when it's given, and from
    /// anywhere when it isn't. An import draws its SVGs with a drawer
    /// `newSVGDrawer` makes, in the app its XPC service, and without one, as in
    /// the CLI and on the iPhone, which don't import, it draws none.
    public init(
        location: DatabaseLocation,
        time: any TimeSource,
        ids: any IDSource = RandomIDSource(),
        calendar: Calendar = .autoupdatingCurrent,
        cardFilesOnlyIn downloads: URL? = nil,
        drawingSVGsWith newSVGDrawer: (@Sendable () -> any SVGDrawer)? = nil
    ) throws(EngineError) {
        switch location {
        case .folder(let folder):
            let file = databaseFile(in: folder)
            let pool = try whileNoOtherProcessOpens(file) { () throws(EngineError) in
                let pool = try reportingStorageErrors {
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    // The app and the CLI write to the same file, so a write
                    // waits for the other process's to end instead of failing,
                    // as GRDB's guide to sharing a database says. The widget
                    // reads it alone, which needs SQLite's side files, so as
                    // the guide says, the writers keep them between
                    // connections (persistent WAL).
                    var configuration = Configuration()
                    configuration.busyMode = .timeout(5)
                    configuration.prepareDatabase(keepingSideFiles)
                    return try DatabasePool(path: file.path(percentEncoded: false), configuration: configuration)
                }
                let backups = folderOfBackups(in: folder)
                moveOldCopiesBeforeAnUpdate(from: folder, into: backups)
                try migrate(pool, savingACopyIn: backups, at: time.now)
                return pool
            }
            self.init(
                database: pool, in: folder, time: time, ids: ids, calendar: calendar, cardFilesOnlyIn: downloads,
                drawingSVGsWith: newSVGDrawer)
        case .inMemory:
            let queue = try reportingStorageErrors { try DatabaseQueue() }
            try migrate(queue, savingACopyIn: nil, at: time.now)
            self.init(
                database: queue, in: nil, time: time, ids: ids, calendar: calendar, cardFilesOnlyIn: downloads,
                drawingSVGsWith: newSVGDrawer)
        }
    }

    /// Opens the database in the data folder `folder` to read it alone, as the
    /// widget's extension does (#171), beside the app and the CLI, which write
    /// it: it never creates, migrates or writes it, and a write through it
    /// fails. So it's nil while there's no database there yet, or while its
    /// schema is older than this version's, until the app or the CLI opens it,
    /// and a database a newer version migrated is refused. Ficha's days start
    /// at the hour the settings say (ADR 0045), by `calendar`: the device's,
    /// except in tests.
    public init?(
        readingOnlyIn folder: URL,
        time: any TimeSource,
        calendar: Calendar = .autoupdatingCurrent
    ) throws(EngineError) {
        let file = databaseFile(in: folder)
        guard
            let pool = try whileNoOtherProcessOpens(file, to: .read, { () throws(EngineError) in try openToRead(file) })
        else {
            return nil
        }
        self.init(
            database: pool, in: folder, time: time, ids: RandomIDSource(), calendar: calendar, cardFilesOnlyIn: nil,
            drawingSVGsWith: nil)
    }

    /// An engine on `database`, which is in the data folder `folder`, with
    /// its images and sounds beside it, or in memory with them when `folder`
    /// is nil.
    private init(
        database: any DatabaseWriter,
        in folder: URL?,
        time: any TimeSource,
        ids: any IDSource,
        calendar: Calendar,
        cardFilesOnlyIn downloads: URL?,
        drawingSVGsWith newSVGDrawer: (@Sendable () -> any SVGDrawer)?
    ) {
        self.database = database
        if let folder {
            databaseChanges = DatabaseChanges(database: databaseFile(in: folder).path(percentEncoded: false))
            dataFolder = folder
            images = .folder(folderOfImages(in: folder))
            sounds = .folder(FichaData.folder(of: SoundName.self, in: folder))
        } else {
            databaseChanges = DatabaseChanges(database: "in memory \(UUID().uuidString)")
            dataFolder = nil
            images = .memory(FilesInMemory())
            sounds = .memory(FilesInMemory())
        }
        self.time = time
        self.ids = ids
        self.calendar = calendar
        cardFilesOnlyIn = downloads
        self.newSVGDrawer = newSVGDrawer
    }

    /// Every change to the database from now on, by this engine or by another
    /// one on the same database, such as the CLI's while the app runs, but
    /// the plan of appearances the engine keeps, which changes no card.
    /// Changes that come while one waits to be handled are merged into it.
    public func changes() -> AsyncStream<Void> {
        databaseChanges.stream()
    }

    /// The current time the engine works with: the system's, except in tests
    /// and in Ficha Dev, whose debug tools move it forward.
    public var now: Date {
        time.now
    }

    /// Every card, in the order they came in.
    public func cards() throws(EngineError) -> [Card] {
        try read(allCards(in:))
    }

    /// Runs `work` on the database as it is, in one read.
    func read<Value>(_ work: (Database) throws -> Value) throws(EngineError) -> Value {
        try reportingStorageErrors { try database.read(work) }
    }

    /// Runs `updates` in one transaction, then tells every engine on the
    /// database that it changed.
    func write<Value>(_ updates: (Database) throws -> Value) throws(EngineError) -> Value {
        let value = try writeWithoutTelling(updates)
        databaseChanges.post()
        return value
    }

    /// Runs `updates` in one transaction, as `write` does, but tells no
    /// engine that the database changed: for a write that changes no card,
    /// which an engine listening for changes would answer with another one.
    /// Every write to the cards, their review log, their tags and the rest
    /// of what syncs goes through here, which first tells the triggers that
    /// record each change to sync when the write happens. Two writes don't,
    /// and record nothing: a restore, which replaces the whole database, as
    /// it was when it was copied, and a migration, which changes the schema.
    func writeWithoutTelling<Value>(_ updates: (Database) throws -> Value) throws(EngineError) -> Value {
        let now = time.now
        return try reportingStorageErrors {
            try database.write { db in
                try db.execute(sql: "UPDATE syncWrite SET at = ?", arguments: [now])
                return try updates(db)
            }
        }
    }
}

/// The name of the database's file in a data folder.
let databaseFileName = "Ficha.sqlite"

/// The database's file in the data folder `folder`.
func databaseFile(in folder: URL) -> URL {
    folder.appending(path: databaseFileName)
}

/// What a process opens the database for.
enum DatabaseOpening {
    /// To write it, as the app and the CLI do, which may create, migrate or
    /// restore it.
    case write
    /// To read it alone, as the widget's extension does.
    case read
}

/// Runs `work`, which opens `file` to write it, or to read it alone, while no
/// other process opens it to write, as GRDB's guide to sharing a database
/// says: Ficha and its CLI may open the database at the same time, and both
/// could migrate it, or copy it once it's migrated, and the widget never
/// reads a database the app or the CLI is creating or migrating. Processes
/// that open it to read don't wait for each other.
func whileNoOtherProcessOpens<Value>(
    _ file: URL,
    to opening: DatabaseOpening = .write,
    _ work: () throws(EngineError) -> Value
) throws(EngineError) -> Value {
    var result: Result<Value, EngineError>?
    var coordinationError: NSError?
    let coordinator = NSFileCoordinator(filePresenter: nil)
    switch opening {
    case .write:
        coordinator.coordinate(writingItemAt: file, options: .forMerging, error: &coordinationError) { _ in
            result = Result(catching: work)
        }
    case .read:
        coordinator.coordinate(readingItemAt: file, options: .withoutChanges, error: &coordinationError) { _ in
            result = Result(catching: work)
        }
    }
    guard let result else {
        logger.error("Couldn't wait for other processes to open the database: \(String(describing: coordinationError))")
        throw .storage
    }
    return try result.get()
}

/// Has a connection that writes the database keep SQLite's side files, its
/// `-wal` and `-shm`, once it closes (persistent WAL), as GRDB's guide to
/// sharing a database does: a process that reads alone, as the widget's
/// extension does, needs them. A connection that only reads leaves them be.
@Sendable
private func keepingSideFiles(_ db: Database) throws {
    guard !db.configuration.readonly else { return }
    var flag: CInt = 1
    let code = withUnsafeMutablePointer(to: &flag) { flag in
        sqlite3_file_control(db.sqliteConnection, nil, SQLITE_FCNTL_PERSIST_WAL, flag)
    }
    guard code == SQLITE_OK else {
        throw DatabaseError(resultCode: ResultCode(rawValue: code))
    }
}

/// The database in `file`, opened to read alone, as GRDB's guide to sharing a
/// database opens it in a process that only reads, or nil when there's none
/// yet, or when its schema is older than this version's. One a newer version
/// migrated is refused.
private func openToRead(_ file: URL) throws(EngineError) -> DatabasePool? {
    let path = file.path(percentEncoded: false)
    let pool: DatabasePool
    do {
        var configuration = Configuration()
        configuration.readonly = true
        pool = try DatabasePool(path: path, configuration: configuration)
    } catch {
        guard FileManager.default.fileExists(atPath: path) else {
            logger.info("No database to read yet: the app hasn't made it")
            return nil
        }
        logger.error("Couldn't open the database to read it: \(String(describing: error))")
        throw .storage
    }
    let (isNewer, isUpToDate) = try reportingStorageErrors {
        try pool.read { db in
            (try Schema.migrator.hasBeenSuperseded(db), try Schema.migrator.hasCompletedMigrations(db))
        }
    }
    if isNewer {
        logger.error("Refused to read a database that a newer version of Ficha migrated")
        throw .migratedByNewerVersion
    }
    guard isUpToDate else {
        logger.info("The database waits for the app to migrate it before it can be read")
        return nil
    }
    return pool
}

/// Migrates the database to this version's schema. A database that a newer
/// version migrated is refused, and one that an older version left is saved
/// first, at `time`, as a copy before an update in `backups`, the Backups
/// folder, if there's one.
func migrate(_ database: any DatabaseWriter, savingACopyIn backups: URL?, at time: Date) throws(EngineError) {
    if try reportingStorageErrors({ try database.read(Schema.migrator.hasBeenSuperseded) }) {
        logger.error("Refused a database that a newer version of Ficha migrated")
        throw .migratedByNewerVersion
    }
    if let backups, let migration = try reportingStorageErrors({ try database.read(firstMigrationToApply) }) {
        try saveCopy(of: database, as: .beforeUpdate, at: time, in: backups)
        logger.notice("Saved a copy of the database before the migration \(migration, privacy: .public)")
    }
    try reportingStorageErrors { try Schema.migrator.migrate(database) }
}

/// The first migration this version would apply to a database that an older
/// version left, or nil when the database is new or already up to date.
private func firstMigrationToApply(_ db: Database) throws -> String? {
    let applied = try Schema.migrator.appliedIdentifiers(db)
    guard !applied.isEmpty else {
        return nil
    }
    return Schema.migrator.migrations.first { !applied.contains($0) }
}

/// A card `Engine.add(_:)` adds: what it holds, the deck it goes to, its
/// home, by its whole name, made if it isn't there, or Default, the other
/// decks it's in too, each made so (#622), and whether it goes both ways.
struct CardToAdd {
    let content: CardContent
    let deck: String
    let alsoIn: [String]
    let bothWays: Bool
}

/// Runs work on the database. The engine's own errors pass through as they
/// are; when the scheduler can't follow a card's review log or fsrs-rs
/// fails, or SQLite fails, it logs why and throws the engine's error, whose
/// message Lucas can read.
func reportingStorageErrors<Value>(_ work: () throws -> Value) throws(EngineError) -> Value {
    do {
        return try work()
    } catch let error as EngineError {
        throw error
    } catch let error as SchedulingError {
        logger.error("\(error.description)")
        switch error {
        case .unexpectedReviewLog(let cardID): throw .unreadableReviewLog(cardID)
        case .fsrsFailed: throw .schedulerFailed
        }
    } catch {
        logger.error("The database failed: \(String(describing: error))")
        throw .storage
    }
}

/// The error for a row whose values this version of Ficha doesn't know.
func unreadable(_ description: String) -> DecodingError {
    DecodingError.dataCorrupted(DecodingError.Context(codingPath: [], debugDescription: description))
}
