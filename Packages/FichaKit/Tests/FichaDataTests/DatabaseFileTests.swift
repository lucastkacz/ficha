import FichaCore
import Foundation
import GRDB
import Testing

// For the schema's migrations, which save databases as older versions of
// Ficha left them.
@testable import FichaData

/// Tests on a database file in a data folder, the way the app opens it.
final class DatabaseFileTests {
    let time = ManualTimeSource(now: Date(timeIntervalSince1970: 1_760_000_000))
    /// A data folder of the test's own, which the engine creates when it first opens it.
    let folder = URL.temporaryDirectory.appending(
        path: "FichaDataTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
    )

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    // Ficha no longer reads them (ADR 0041, #540), and deletes nothing an
    // older version on another device may still sync.
    @Test("the database keeps its captures, unread, after it's opened again", .bug(id: 540))
    func capturesSurviveReopening() throws {
        let engine = try Engine(location: .folder(folder), time: time)
        let serendipia = try engine.olderCapture("serendipia")
        let cielo = try engine.olderCapture("¿Por qué el cielo es azul?", source: "Una charla")

        let reopened = try Engine(location: .folder(folder), time: time)

        #expect(try reopened.olderCaptures().map(\.capture) == [serendipia, cielo])
    }

    @Test("a database that a newer version of Ficha migrated is refused")
    func newerDatabaseIsRefused() throws {
        _ = try Engine(location: .folder(folder), time: time)
        // A newer Ficha migrates the database further than this version knows,
        // in the file the engine keeps in the data folder.
        var newerFicha = DatabaseMigrator()
        newerFicha.registerMigration("a migration from a newer Ficha") { _ in }
        try newerFicha.migrate(DatabaseQueue(path: folder.appending(path: "Ficha.sqlite").path(percentEncoded: false)))

        #expect(throws: EngineError.migratedByNewerVersion) {
            try Engine(location: .folder(folder), time: time)
        }
    }

    @Test("before migrating a database from an older version, the engine saves a copy before an update in Backups")
    func olderDatabaseIsCopiedBeforeMigrating() throws {
        try saveFirstVersionDatabase(capturing: "serendipia")

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(try engine.olderCaptures().map(\.capture.text) == ["serendipia"])
        let copy = try #require(try engine.copies().first)
        #expect(try engine.copies().map(\.kind) == [.beforeUpdate])
        #expect(copy.savedAt == time.now)
        let backups = try #require(engine.backupsFolder)
        let (captures, hasCards) = try DatabaseQueue(
            path: backups.appending(path: copy.name).path(percentEncoded: false)
        ).read { db in
            (try String.fetchAll(db, sql: "SELECT text FROM capture"), try db.tableExists("card"))
        }
        #expect(captures == ["serendipia"])
        #expect(!hasCards)
    }

    // Before backups, the copy before a migration was saved next to the
    // database, named after the migration.
    @Test("the copies before an update that older versions left next to the database move into Backups")
    func oldCopiesBeforeAnUpdateMoveIntoBackups() throws {
        try saveFirstVersionDatabase(capturing: "serendipia")
        let oldCopy = folder.appending(path: "Ficha before v2 cards.sqlite")
        try FileManager.default.copyItem(at: folder.appending(path: "Ficha.sqlite"), to: oldCopy)
        let savedAt = time.now - days(30)
        try FileManager.default.setAttributes(
            [.modificationDate: savedAt], ofItemAtPath: oldCopy.path(percentEncoded: false))

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(!FileManager.default.fileExists(atPath: oldCopy.path(percentEncoded: false)))
        let moved = try #require(try engine.copies().last)
        #expect(moved.kind == .beforeUpdate)
        #expect(moved.savedAt == savedAt)
        #expect(try engine.copies().count == 2)
    }

    @Test(
        "an old copy with a log next to it, which may hold or undo part of it, stays next to the database",
        arguments: ["-wal", "-journal"])
    func oldCopyWithALogStays(log: String) throws {
        try saveFirstVersionDatabase(capturing: "serendipia")
        let oldCopy = folder.appending(path: "Ficha before v2 cards.sqlite")
        try FileManager.default.copyItem(at: folder.appending(path: "Ficha.sqlite"), to: oldCopy)
        let oldCopyPath = oldCopy.path(percentEncoded: false)
        try Data([1]).write(to: URL(filePath: oldCopyPath + log))

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(FileManager.default.fileExists(atPath: oldCopyPath))
        #expect(try engine.copies().count == 1)
    }

    // The review log's table is made again for answers from card
    // notifications, which have no response time.
    // Its first view comes in as the first review, rated again, that took
    // its place (#407), and each review with the interval the scheduler
    // gives it: hard on the first learning step waits halfway to the second.
    @Test("a database from before card notifications migrates, and its review log keeps every entry as it was")
    func reviewLogKeepsItsEntriesThroughTheMigration() throws {
        try saveDatabaseBeforeCardNotifications()

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(
            try engine.reviewLog().map(\.withoutIDs) == [
                ReviewLogEntry(
                    cardID: 1, kind: .review(.again), answeredAt: time.now, responseTime: .milliseconds(8_250),
                    trigger: .reviewNow, interval: .seconds(hours(1))),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.hard), answeredAt: time.now + hours(1),
                    responseTime: .milliseconds(2_500), trigger: .appearance, interval: .seconds(hours(2) + minutes(30))
                ),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.good), answeredAt: time.now + hours(2), responseTime: .seconds(4),
                    trigger: .reviewNow, isAhead: true, interval: .seconds(hours(4))),
            ])
    }

    @Test("a database from before tags of their own migrates with every card where it stood, and no tag set aside")
    func cardsKeepTheirStandingThroughTheTagMigration() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeTags(at: folder.appending(path: "Ficha.sqlite"), at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(
            try engine.cards().map(\.standing) == [
                .inReviews, .flagged(Flag(note: "Falta un ejemplo", flaggedAt: time.now)),
                .buried(at: time.now, flag: nil),
            ])
        #expect(
            try engine.standing(of: 1, with: ReviewSettings.defaults.scheduler).stageAndDue
                == learning(step: 0, due: time.now + hours(1)))
        #expect(try engine.allTags() == [CardTag(name: "filosofía"), CardTag(name: "lenguaje")])
    }

    // The card table is made again for cards without a type or a capture.
    @Test(
        "a database from before cards without a type or a capture migrates with every card's type, capture, progress and review log as they were"
    )
    func cardsKeepEverythingThroughTheMigrationToOptionalTypes() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeOptionalTypes(at: folder.appending(path: "Ficha.sqlite"), at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        try expectEveryCardAsItWasBeforeOptionalTypes(in: engine, at: time.now)
        // The id of the card deleted before isn't given again.
        #expect(try engine.create(card(nil, front: "petricor", back: "El olor de la lluvia.")).id == 5)
    }

    // The review log's table is made again for placements, which have no
    // trigger.
    @Test(
        "a database from before placements migrates with every card's review log as it was, each card standing as its log says"
    )
    func cardsKeepTheirLogsThroughTheMigrationToPlacements() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforePlacements(at: folder.appending(path: "Ficha.sqlite"), at: time.now)
        let scheduler = ReviewSettings.defaults.scheduler

        let engine = try Engine(location: .folder(folder), time: time)

        // serendipia: its first view, good an hour later, then good ahead on
        // the second learning step, which graduates it, as any review would.
        let serendipia = try engine.standing(of: 1, with: scheduler)
        let graduatedInterval = try #require(serendipia.interval)
        #expect(serendipia.stage == .graduated)
        #expect(graduatedInterval >= .seconds(days(1)))
        // ubuntu: its first view, from a card notification, then again.
        #expect(
            try engine.standing(of: 2, with: scheduler).stageAndDue == learning(step: 0, due: time.now + hours(3)))
        #expect(try engine.standing(of: 3, with: scheduler) == .new)
        #expect(
            try engine.reviewLog().map(\.withoutIDs) == [
                ReviewLogEntry(
                    cardID: 1, kind: .review(.again), answeredAt: time.now, responseTime: .milliseconds(8_250),
                    trigger: .reviewNow, interval: .seconds(hours(1))),
                ReviewLogEntry(
                    cardID: 2, kind: .review(.again), answeredAt: time.now, responseTime: nil, trigger: .appearance,
                    interval: .seconds(hours(1))),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.good), answeredAt: time.now + hours(1), responseTime: .seconds(3),
                    trigger: .appearance, interval: .seconds(hours(4))),
                ReviewLogEntry(
                    cardID: 2, kind: .review(.again), answeredAt: time.now + hours(2), responseTime: .seconds(5),
                    trigger: .reviewNow, interval: .seconds(hours(1))),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.good), answeredAt: time.now + hours(3), responseTime: .seconds(2),
                    trigger: .reviewNow, isAhead: true, interval: graduatedInterval),
            ])
    }

    @Test(
        "a database from before Both ways migrates with every card going one way, and its progress, due time and review log as they were"
    )
    func aDatabaseFromBeforeBothWaysMigratesWithEveryCardGoingOneWay() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeBothWays(at: folder.appending(path: "Ficha.sqlite"), at: time.now)
        let scheduler = ReviewSettings.defaults.scheduler

        let engine = try Engine(location: .folder(folder), time: time)

        let cards = try engine.cards()
        #expect(cards.map(\.front) == ["serendipia", "ubuntu"])
        #expect(cards.map(\.bothWays) == [false, false])
        // serendipia: its first view, then good an hour later: the second
        // learning step, four hours from the good.
        #expect(
            try engine.standing(of: 1, with: scheduler).stageAndDue == learning(step: 1, due: time.now + hours(5)))
        #expect(try engine.standing(of: 2, with: scheduler) == .new)
        #expect(
            try engine.reviewLog().map(\.withoutIDs) == [
                ReviewLogEntry(
                    cardID: 1, kind: .review(.again), answeredAt: time.now, responseTime: .milliseconds(8_250),
                    trigger: .reviewNow, interval: .seconds(hours(1))),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.good), answeredAt: time.now + hours(1), responseTime: .seconds(3),
                    trigger: .appearance, interval: .seconds(hours(4))),
            ])
    }

    @Test(
        "a database from before each answer's way migrates with every entry front first, and a card that goes both ways ready to start back first"
    )
    func aDatabaseFromBeforeWaysMigratesWithEveryEntryFrontFirst() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeWays(at: folder.appending(path: "Ficha.sqlite"), at: time.now)
        let scheduler = ReviewSettings.defaults.scheduler

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(try engine.reviewLog().map(\.way) == [.frontFirst, .frontFirst])
        #expect(
            try engine.standing(of: 1, with: scheduler).stageAndDue == learning(step: 1, due: time.now + hours(5)))
        #expect(try engine.standing(of: 1, way: .backFirst, with: scheduler) == .new)
        #expect(try engine.reviewNow(.defaults).map(\.way) == [.backFirst])
    }

    // The card, capture and review log tables are made again for the IDs'
    // defaults. The device holds cards and never synced, so sync starts off
    // until the user turns it on (#355).
    @Test(
        "a database from before IDs unique across devices migrates with every row as it was, each with an ID of its own sent once sync is turned on"
    )
    func aDatabaseFromBeforeIDsMigratesWithAnIDForEveryRow() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeIDs(at: folder.appending(path: "Ficha.sqlite"), at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(try engine.syncStatus().offBecause == .firstSync)
        #expect(try engine.changesToSend().isEmpty)
        try engine.turnSyncOn()
        let waiting = try engine.changesToSend()
        try expectEveryRowWithAnIDAsBeforeIDs(in: engine, at: time.now)
        #expect(
            waiting.map(\.row.recordType) == [
                .card, .card, .capture, .capture, .capture, .reviewLogEntry, .reviewLogEntry, .reviewLogEntry,
                .reviewLogEntry, .tag,
            ])
        #expect(waiting.allSatisfy { $0.kind == .saved && $0.fieldTimes.isEmpty })
        #expect(Set(waiting.map(\.row)).count == waiting.count)
        #expect(
            waiting.filter { $0.row.recordType == .reviewLogEntry }.map(\.row)
                == (try engine.reviewLog().compactMap(\.uuid).map(SyncedRow.reviewLogEntry)))
        #expect(waiting.last?.row == .tag("lenguaje"))
        #expect(try engine.recorded { try engine.unbury(2) }.map(\.row) == [waiting[1].row])
    }

    @Test(
        "a database from before how sync stands migrates with sync off as the user turned it off, and nothing known of iCloud yet"
    )
    func aDatabaseFromBeforeHowSyncStandsMigratesWithSyncOffByTheUser() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeHowSyncStands(at: folder.appending(path: "Ficha.sqlite"), syncIsOn: false, synced: false)

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(
            try engine.syncStatus()
                == SyncStatus(offBecause: .user, hasICloudAccount: nil, iCloudIsFull: false, lastSynced: nil))
    }

    @Test(
        "a database from before the cards' zones migrates with a device that synced going on in “Cards”, sync on or off",
        arguments: [true, false])
    func aDatabaseFromBeforeTheCardsZonesGoesOnInCards(syncIsOn: Bool) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeHowSyncStands(
            at: folder.appending(path: "Ficha.sqlite"), syncIsOn: syncIsOn, synced: true)

        let engine = try Engine(location: .folder(folder), time: time)

        let standing = try engine.read(CardsZoneStanding.init(in:))
        #expect(standing.zone == .first)
        #expect(!standing.chooses)
        #expect(standing.left == nil)
        #expect(standing.user == nil)
        #expect(try engine.syncStatus().isOn == syncIsOn)
    }

    @Test("a database from before the cards' zones migrates with a device that never synced choosing its zone")
    func aDatabaseFromBeforeTheCardsZonesChoosesWhenItNeverSynced() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeHowSyncStands(at: folder.appending(path: "Ficha.sqlite"), syncIsOn: true, synced: false)

        let engine = try Engine(location: .folder(folder), time: time)

        let standing = try engine.read(CardsZoneStanding.init(in:))
        #expect(standing.zone == nil)
        #expect(standing.chooses)
        #expect(standing.left == nil)
        #expect(standing.user == nil)
        #expect(try engine.syncStatus().isOn)
    }

    // Lucas's database has had sync on since "v24 how sync stands", and never
    // synced: its cards wait for him to say what goes up. One that synced
    // goes on, and so does one with no card yet, as a new install's.
    @Test(
        "a database from before selective sync migrates with sync off when it holds cards and never synced, as it was otherwise, and every card syncing",
        arguments: [(true, false), (true, true), (false, false)])
    func aDatabaseFromBeforeSelectiveSync(holdsCards: Bool, synced: Bool) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeSelectiveSync(
            at: folder.appending(path: "Ficha.sqlite"), holdsCards: holdsCards, synced: synced, at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        let waits = holdsCards && !synced
        #expect(try engine.syncStatus().offBecause == (waits ? .firstSync : nil))
        #expect(try !engine.syncsOnlyChosenDecks())
        if waits {
            #expect(try engine.changesToSend().isEmpty)
            try engine.turnSyncOn()
            #expect(try engine.changesToSend().map(\.row.recordType) == [.card])
        }
    }

    // Before tags sat inside tags, a card's tags lost only the spaces around
    // the whole name (ADR 0021). Nothing rewrites them: a name with an empty
    // level, or with spaces around one, is a tag at the top of its own, as
    // it was, written whole, until Lucas renames it.
    @Test(
        "a database from before tags inside tags lists a tag with an empty level, or with spaces around one, whole, at the top"
    )
    func aDatabaseFromBeforeTagsInsideTagsListsUncleanTagsWhole() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeTagsInsideTags(
            at: folder.appending(path: "Ficha.sqlite"),
            tagging: [["::historia"], ["economía::"], ["economía :: Argentina"], ["economía::mundial"]], at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(
            try engine.allTags().map(\.name) == [
                "::historia", "economía", "economía::mundial", "economía :: Argentina", "economía::",
            ])
        #expect(try engine.cards().filter { $0.hasTag(within: "economía") }.map(\.front) == ["economía::mundial"])
    }

    // A card's type column kept the four's raw values; a user type's ID goes
    // in it beside them, so nothing rewrites it.
    @Test(
        "a database from before card types of the user's own migrates with every card's type as it was, and a user type then made syncs"
    )
    func aDatabaseFromBeforeUserTypesKeepsEveryCardsType() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeUserTypes(at: folder.appending(path: "Ficha.sqlite"), at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(try engine.cards().map(\.type) == [.word, .concept, .quote, .question, nil])
        #expect(try engine.userTypes().isEmpty)
        let formula = try engine.makeUserType(named: "Fórmula")
        try engine.edit(1, with: card(.user(formula), front: "word", back: "Un tipo."))
        #expect(try engine.cards().map(\.type) == [.user(formula), .concept, .quote, .question, nil])
        #expect(try engine.changesToSend().map(\.row).contains(.userType(formula.id)))
    }

    // The migration makes the tag table again, as no column can join its
    // check, and copies every row, which sends nothing.
    @Test(
        "a database from before pinned tags migrates with every tag row as it was and nothing pinned, and a pin then made syncs"
    )
    func aDatabaseFromBeforePinnedTagsKeepsEveryTagRow() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforePinnedTags(at: folder.appending(path: "Ficha.sqlite"), at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(
            try engine.allTags() == [
                CardTag(name: "ciencia", switchedOn: .setAside, color: .blue),
                CardTag(name: "historia", switchedOn: .priority, emoji: "📜", chosenToSync: true),
                CardTag(name: "historia::Roma", inheritedEmoji: "📜"),
                CardTag(name: "lenguaje", chosenToSync: true),
            ])
        #expect(try engine.pinnedTags().isEmpty)
        #expect(try engine.changesToSend().isEmpty)
        try engine.pin("lenguaje")
        #expect(try engine.pinnedTags().map(\.name) == ["lenguaje"])
        #expect(try engine.changesToSend().map(\.row) == [.tag("lenguaje")])
    }

    // Adding the card's deck keeps the card table, with its triggers, so
    // nothing waits to be sent; the tag table keeps its switches and its
    // choice to sync for the conversion that carries them to decks.
    @Test(
        "a database from before decks migrates with every card in Default and every tag row as it was, and a deck then made syncs"
    )
    func aDatabaseFromBeforeDecksPutsEveryCardInDefault() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeDecks(at: folder.appending(path: "Ficha.sqlite"), at: time.now)

        let engine = try Engine(location: .folder(folder), time: time)

        #expect(try engine.cards().map(\.deck) == [Deck.defaultName, Deck.defaultName])
        #expect(try engine.cards().map(\.tags) == [["historia::Roma", "lenguaje"], ["ciencia"]])
        #expect(try engine.decks() == [Deck(name: Deck.defaultName)])
        #expect(
            try engine.allTags() == [
                CardTag(name: "ciencia", switchedOn: .setAside, color: .blue),
                CardTag(name: "historia", switchedOn: .priority, emoji: "📜", chosenToSync: true),
                CardTag(name: "historia::Roma", inheritedEmoji: "📜"),
                CardTag(name: "lenguaje", chosenToSync: true),
            ])
        #expect(try engine.changesToSend().isEmpty)
        try engine.changeDeck(of: [1], to: "Historia")
        #expect(try engine.changesToSend().map(\.row.recordType) == [.deck, .card])
    }

    // The settings' table gains a column for each scheduling setting, and
    // the review log's is made again, as no column can join its checks:
    // both keep their triggers, so what changes after syncs, and their
    // migration sends nothing. Then the scheduler replaces the ladder
    // (#407): the placement holds the interval of its step on the ladder
    // the settings held, and each review the interval the scheduler gives
    // it.
    @Test(
        "a database from before the scheduling settings migrates with its settings, but its ladder, and its review log as they were, Ficha's scheduling settings, and each review's interval"
    )
    func aDatabaseFromBeforeTheSchedulingSettingsKeepsItsSettingsAndLog() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let before = time.now - days(1)
        try saveDatabaseBeforeSchedulingSettings(at: folder.appending(path: "Ficha.sqlite"), at: before)

        let engine = try Engine(location: .folder(folder), time: time)

        let settings = ProgressSettings(
            scheduler: .standard, newCardsPerDay: 12, dayStartsAtHour: 4, forgottenOftenAfter: 4)
        #expect(try engine.progressSettings() == settings)
        #expect(
            try engine.reviewLog().map(\.withoutIDs) == [
                ReviewLogEntry(
                    cardID: 1, kind: .review(.again), answeredAt: before, responseTime: .milliseconds(8_250),
                    trigger: .reviewNow, interval: .seconds(hours(1))),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.good), answeredAt: before + minutes(10), responseTime: .seconds(3),
                    trigger: .appearance, interval: .seconds(hours(4))),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.hard), answeredAt: before + hours(1), responseTime: nil,
                    trigger: .appearance, isAhead: true, interval: .seconds(hours(4))),
                ReviewLogEntry(
                    placing: 2, way: .backFirst,
                    on: Placement(interval: .seconds(days(3)), due: before + days(4), ease: 2.5), at: before),
            ])
        #expect(try engine.changesToSend().isEmpty)

        var withRetention = settings
        withRetention.scheduler = try #require(settings.scheduler.replacing(desiredRetention: 0.95))
        try engine.saveProgressSettings(withRetention, changedFrom: settings)
        var reviewSettings = ReviewSettings.defaults
        reviewSettings.progress = withRetention
        try engine.record(
            .review(.easy), of: 1, responseTime: .seconds(2), trigger: .reviewNow, settings: reviewSettings)
        let easy = try #require(try engine.reviewLog().last)
        #expect(easy.kind == .review(.easy))
        #expect(try #require(easy.interval) >= .seconds(days(1)))
        let waiting = try engine.changesToSend()
        #expect(waiting.map(\.row) == [.progressSettings, .reviewLogEntry(try #require(easy.uuid))])
        #expect(waiting.first?.fieldTimes == [.desiredRetention: time.now])
    }

    // FSRS spaces every review (#407): each way's log is replayed with
    // Ficha's scheduling settings, whatever the database held, so every
    // review keeps the interval it gets, answering the entry before it, as on
    // any other device. The ladder, and when it changed, go; a copy from
    // before the update comes in carried over alike.
    @Test(
        "a database from before the scheduler replaced the ladder migrates with each entry carried over: first views as agains, placements with their step's interval, each review with its interval and the entry it answered"
    )
    func aDatabaseFromBeforeTheSchedulerCarriesItsLogOver() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let before = time.now - days(5)
        try saveDatabaseBeforeTheSchedulerReplacedTheLadder(at: folder.appending(path: "Ficha.sqlite"), at: before)

        let engine = try Engine(location: .folder(folder), time: time)

        let stored = try #require(
            Scheduler(
                learningSteps: [.seconds(minutes(10)), .seconds(hours(1))], relearningSteps: [.seconds(minutes(30))],
                desiredRetention: 0.9, longestIntervalInDays: 36_500, parameters: []))
        #expect(
            try engine.progressSettings()
                == ProgressSettings(scheduler: stored, newCardsPerDay: 12, dayStartsAtHour: 4, forgottenOftenAfter: 4))
        let log = try engine.reviewLog()
        let serendipia = log.filter { $0.cardID == 1 }
        let ubuntu = log.filter { $0.cardID == 2 }
        // serendipia: its first view, now again on Ficha's first learning
        // step, of an hour, and not the 10 minutes of the settings the
        // database held; then good, on the second, of 4 hours, which the
        // review keeps under those settings too.
        #expect(
            serendipia.map(\.withoutIDs) == [
                ReviewLogEntry(
                    cardID: 1, kind: .review(.again), answeredAt: before, responseTime: .milliseconds(8_250),
                    trigger: .reviewNow, interval: .seconds(hours(1))),
                ReviewLogEntry(
                    cardID: 1, kind: .review(.good), answeredAt: before + minutes(10), responseTime: .seconds(3),
                    trigger: .appearance, interval: .seconds(hours(4))),
            ])
        #expect(serendipia.map(\.answeredEntry) == [nil, serendipia.first?.uuid])
        // ubuntu, back first: placed on the ladder's third step, of 3 days,
        // with Anki's starting ease, then good once due, which keeps it
        // graduated.
        #expect(
            ubuntu.first?.withoutIDs
                == ReviewLogEntry(
                    placing: 2, way: .backFirst,
                    on: Placement(interval: .seconds(days(3)), due: before + days(4), ease: 2.5), at: before))
        #expect(ubuntu.map(\.answeredEntry) == [nil, ubuntu.first?.uuid])
        #expect(try #require(ubuntu.last?.interval) >= .seconds(days(1)))
        #expect(
            try engine.standing(of: 1, with: stored).stageAndDue
                == learning(step: 1, due: before + minutes(10) + hours(4)))
        #expect(try engine.standing(of: 2, way: .backFirst, with: stored).stage == .graduated)
        #expect(try engine.changesToSend().isEmpty)
        var readOnly = Configuration()
        readOnly.readonly = true
        let (settingsColumns, ladderTimes) = try DatabaseQueue(
            path: path(of: "Ficha.sqlite"), configuration: readOnly
        ).read { db in
            (
                try db.columns(in: "progressSettings").map(\.name),
                try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM syncFieldTime WHERE field = 'ladder'")
            )
        }
        #expect(!settingsColumns.contains("ladder"))
        #expect(ladderTimes == 0)

        let beforeUpdate = try #require(try engine.copies().first { $0.kind == .beforeUpdate })
        try engine.restore(beforeUpdate.name)

        #expect(try engine.reviewLog() == log)
    }

    // Two devices answered serendipia at the same moment, again on one and
    // good on the other, and the again was written first: the migration
    // carries them over in the order the scheduler replays them, good before
    // again, so the again has the last word, as the replay gives it.
    @Test(
        "a database from before the scheduler replaced the ladder carries two reviews of one moment over in the scheduler's order, again last"
    )
    func twoReviewsOfOneMomentAreCarriedOverInTheSchedulersOrder() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let before = time.now - days(1)
        try saveDatabaseWithTwoReviewsOfOneMoment(at: folder.appending(path: "Ficha.sqlite"), at: before)

        let engine = try Engine(location: .folder(folder), time: time)

        let log = try engine.reviewLog()
        #expect(log.map(\.kind) == [.review(.again), .review(.again), .review(.good)])
        #expect(log.map(\.interval) == [.seconds(hours(1)), .seconds(hours(1)), .seconds(hours(4))])
        #expect(log.map(\.answeredEntry) == [nil, log[2].uuid, log[0].uuid])
        #expect(
            try engine.standing(of: 1, with: .standard).stageAndDue == learning(step: 0, due: before + hours(2)))
    }

    // The review log's table, made again, has its trigger as an entry is
    // deleted made again too: serendipia's review ahead, which the old
    // table's sent, leaves the other devices' logs as it leaves this one's.
    @Test("an answer taken back after a database from before the scheduling settings migrates waits as a deletion")
    func anAnswerTakenBackAfterTheSchedulingSettingsWaitsAsADeletion() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeSchedulingSettings(at: folder.appending(path: "Ficha.sqlite"), at: time.now - days(1))
        let engine = try Engine(location: .folder(folder), time: time)
        let reviewAhead = try #require(try engine.reviewLog().last { $0.cardID == 1 }?.uuid)

        try engine.takeBackAnswer(of: 1, way: .frontFirst)

        #expect(try engine.waiting() == [Waiting(row: .reviewLogEntry(reviewAhead), kind: .deleted)])
    }

    // Ficha Dev's sample cards, and an agent's scratch run, load into a new
    // database, which then syncs them.
    @Test("a new database starts with sync on and every card syncing, the sample cards loaded into it too")
    func aNewDatabaseStartsWithSyncOn() throws {
        let engine = try Engine(location: .folder(folder), time: time)
        try SampleCards.load(into: engine)
        let reopened = try Engine(location: .folder(folder), time: time)

        #expect(try reopened.syncStatus().isOn)
        #expect(try !reopened.syncsOnlyChosenDecks())
        #expect(try reopened.changesToSend().count(where: { $0.row.recordType == .card }) == 50)
    }

    // Ficha opens its database every time it starts, and the CLI on every
    // command: copying it each time would fill the data folder.
    @Test("a new database, or one already up to date, isn't copied")
    func newOrUpToDateDatabaseIsNotCopied() throws {
        _ = try Engine(location: .folder(folder), time: time)
        let engine = try Engine(location: .folder(folder), time: time)

        #expect(try engine.copies().isEmpty)
    }

    @Test("two engines on the same database, as the app and the CLI are, each see what the other writes")
    func twoEnginesSeeEachOthersWrites() throws {
        let app = try Engine(location: .folder(folder), time: time)
        let cli = try Engine(location: .folder(folder), time: time)

        let serendipia = try newCard("serendipia", in: app)
        #expect(try cli.cards() == [serendipia])

        try cli.flag(serendipia.id, note: note("Falta un ejemplo"))
        #expect(try app.flaggedCards().map(\.id) == [serendipia.id])
    }

    // The menu counts the cards again whenever the CLI changes them.
    @Test(
        "an engine hears when another engine on the same database changes it",
        .timeLimit(.minutes(1))
    )
    func anEngineHearsTheOthersChanges() async throws {
        let app = try Engine(location: .folder(folder), time: time)
        let cli = try Engine(location: .folder(folder), time: time)
        var changes = app.changes().makeAsyncIterator()

        try newCard("serendipia", in: cli)

        #expect(await changes.next() != nil)
        #expect(try app.cards().map(\.front) == ["serendipia"])
    }

    // Ficha started with 5 new cards a day and a desired retention of 90%
    // (ADR 0025) before the pace (ADR 0034): a database that stored its
    // settings keeps them, as a Mac whose user changed them, while one that
    // stored none holds Ficha's, which are now Steady and 85%.
    @Test(
        "a database from before the pace keeps the settings it stored, and one that stored none takes Ficha's new ones, Steady and 85%",
        .bug(id: 490), arguments: [false, true])
    func aDatabaseFromBeforeThePaceKeepsItsStoredSettings(storedSettings: Bool) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeTheQueue(
            at: folder.appending(path: "Ficha.sqlite"), storingSettings: storedSettings, at: time.now - days(1))

        let engine = try Engine(location: .folder(folder), time: time)

        let settings = try engine.progressSettings()
        #expect(settings.newCardsPerDay == (storedSettings ? 5 : Pace.steady.newCardsPerDay))
        #expect(settings.scheduler.desiredRetention == (storedSettings ? 0.9 : 0.85))
        #expect(try engine.changesToSend().isEmpty)
    }

    // A deck had no description before ADR 0044: the migration that gives
    // decks one makes their triggers again, which mustn't send every deck.
    @Test(
        "a database from before descriptions keeps its decks, each with none, sends nothing, and a deck then takes one that waits to be sent",
        .bug(id: 556))
    func aDatabaseFromBeforeDescriptionsKeepsItsDecks() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeDescriptions(at: folder.appending(path: "Ficha.sqlite"), at: time.now - days(1))

        let engine = try Engine(location: .folder(folder), time: time)
        let before = try engine.decks()
        let waitingBefore = try engine.changesToSend()
        try engine.setDescription("Lo que está en los museos.", ofDeck: "Arte")

        #expect(before == [Deck(name: "Arte", emoji: "🎨"), Deck(name: "Historia")])
        #expect(waitingBefore.isEmpty)
        #expect(
            try engine.decks() == [
                Deck(name: "Arte", emoji: "🎨", description: "Lo que está en los museos."), Deck(name: "Historia"),
            ])
        #expect(try engine.changesToSend().count == 1)
    }

    // A side had no formatting before #619: the migration that gives the
    // card table its HTML makes the card's trigger again, which mustn't send
    // every card.
    @Test(
        "a database from before a side's formatting keeps its cards, each with none, sends nothing, and a card then keeps its HTML",
        .bug(id: 619))
    func aDatabaseFromBeforeFormattingKeepsItsCards() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeFormatting(at: folder.appending(path: "Ficha.sqlite"), at: time.now - days(1))

        let engine = try Engine(location: .folder(folder), time: time)
        let before = try engine.cards()
        let waitingBefore = try engine.changesToSend()
        let columns = try engine.read { db in try db.columns(in: "card").map(\.name) }
        let html = "<b>Hola</b> mundo"
        let formatted = try engine.create(
            try #require(
                CardContent(
                    type: nil, front: "Hola mundo", back: "Un saludo.", tags: [], source: nil, frontHTML: html)))

        #expect(before.map(\.front) == ["La Gioconda", "Coliseo"])
        #expect(before.map(\.frontHTML) == [nil, nil])
        #expect(before.map(\.backHTML) == [nil, nil])
        #expect(waitingBefore.isEmpty)
        #expect(columns.contains("frontHTML"))
        #expect(columns.contains("backHTML"))
        #expect(formatted.frontHTML == html)
        #expect(try engine.cards().last?.frontHTML == html)
    }

    // A card was in one deck alone before #622: the migration that gives the
    // card table its other decks makes the card's trigger again, which
    // mustn't send every card, and records a change to them in the deck's
    // field, beside the home, so the two never come apart.
    @Test(
        "a database from before a card's other decks keeps its cards, each in its home alone, sends nothing, and a card's other decks then change in its deck's field",
        .bug(id: 622))
    func aDatabaseFromBeforeOtherDecksKeepsItsCards() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeOtherDecks(at: folder.appending(path: "Ficha.sqlite"), at: time.now - days(1))

        let engine = try Engine(location: .folder(folder), time: time)
        let before = try engine.cards()
        let waitingBefore = try engine.changesToSend()
        let columns = try engine.read { db in try db.columns(in: "card").map(\.name) }
        let gioconda = try #require(before.first)
        let waiting = try engine.recorded { try engine.addToDeck([gioconda.id], deck: "Historia") }
        let cardsWaiting = waiting.filter { $0.row.recordType == .card }
        let changedFields = Set(cardsWaiting.flatMap { $0.fieldTimes.keys })

        #expect(before.map(\.decks) == [["Arte"], ["Historia"]])
        #expect(waitingBefore.isEmpty)
        #expect(columns.contains("alsoIn"))
        #expect(try engine.cards().map(\.decks) == [["Arte", "Historia"], ["Historia"]])
        #expect(cardsWaiting.count == 1)
        #expect(changedFields == [.deck])
    }

    // Before folders (ADR 0052), a deck took from the decks it sat inside:
    // Arte, set aside, red, 🎨 and chosen to sync, gave Arte::Pintura, with
    // an emoji of its own, its switch, color and choice; Arte::Escultura and
    // Arte::Pintura::Barroco, which have no row, theirs; and Historia::Roma
    // came with Historia in the queue, at its place. From then on each deck
    // stands alone, so the migration copies to each what it took.
    @Test(
        "a database from before folders leaves each deck that sat inside a deck set aside, colored, with its emoji, chosen to sync and at its place in the queue, as it took them, its own emoji kept, and sends each deck it changed",
        .bug(id: 620))
    func aDatabaseFromBeforeFoldersKeepsWhatDecksTook() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let place = time.now - days(2)
        try saveDatabaseBeforeFolders(at: folder.appending(path: "Ficha.sqlite"), at: time.now - days(1), place: place)

        let engine = try Engine(location: .folder(folder), time: time)
        let listed = try engine.decks()
        let decks = Dictionary(listed.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        let inArte = ["Arte::Pintura", "Arte::Escultura", "Arte::Pintura::Barroco"]
        let changes = try engine.changesToSend()
        let waiting = Set(changes.map(\.row))

        for name in inArte {
            #expect(decks[name]?.switchedOn == .setAside)
            #expect(decks[name]?.color == .red)
            #expect(decks[name]?.chosenToSync == true)
        }
        #expect(decks["Arte::Pintura"]?.emoji == "🖼️")
        #expect(decks["Arte::Pintura::Barroco"]?.emoji == "🖼️")
        #expect(decks["Arte::Escultura"]?.emoji == "🎨")
        #expect(decks["Historia::Roma"]?.queuePlace == place)
        #expect(decks["Arte"]?.switchedOn == .setAside)
        #expect(decks["Historia"]?.switchedOn == nil)
        #expect(try engine.queue(.defaults).map(\.deck) == ["Historia", "Historia::Roma"])
        #expect(waiting == Set((inArte + ["Historia::Roma"]).map { SyncedRow.deck($0) }))
    }

    // Before folders, the queue held each deck at the top, with the decks
    // inside it, at the top's place: a place of a deck inside another
    // counted for nothing. Each case is a database made at random from its
    // seed, so a failure names the seed that reproduces it. Every time and
    // place differs, so no two decks at the top tie.
    @Test(
        "after the migration to folders, the queue lists the decks in the order their decks at the top had, each top's decks together at its place",
        .bug(id: 620), arguments: 0..<40)
    func theMigrationKeepsTheQueuesOrder(seed: Int) throws {
        var random = SeededGenerator(seed: seed)
        let caseFolder = folder.appending(path: "seed-\(seed)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: caseFolder, withIntermediateDirectories: true)
        // Every time a card comes in or a place is, a minute apart, each
        // taken once.
        var minutesAgo = Array(1...600).shuffled(using: &random)
        func nextTime() -> Date {
            time.now - TimeInterval(minutesAgo.removeLast() * 60)
        }
        var cards: [(deck: String, createdAt: Date)] = []
        var places: [String: Date] = [:]
        let tops = ["Arte", "Historia", "Idiomas", "Música"].filter { _ in Bool.random(using: &random) }
        for top in [Deck.defaultName] + tops {
            let inside = top.isEmpty ? [] : ["Uno", "Dos", "Uno::Tres"].map { top + "::" + $0 }
            for deck in [top] + inside {
                guard Bool.random(using: &random) else { continue }
                for _ in 0..<Int.random(in: 0...3, using: &random) {
                    cards.append((deck, nextTime()))
                }
                if !deck.isEmpty, Int.random(in: 0..<3, using: &random) == 0 {
                    places[deck] = nextTime()
                }
            }
        }
        try saveDatabaseBeforeFolders(at: caseFolder.appending(path: "Ficha.sqlite"), cards: cards, places: places)
        /// The deck at the top `deck` sat inside, or itself at the top.
        func topDeck(of deck: String) -> String {
            deck.components(separatedBy: TagPath.separator).first ?? deck
        }
        // Each top's place before folders: its own, or when its first card,
        // or the first of a deck inside it, came in.
        var topPlaces: [String: Date] = [:]
        for card in cards {
            let top = topDeck(of: card.deck)
            topPlaces[top] = min(topPlaces[top] ?? card.createdAt, card.createdAt)
        }
        for (deck, own) in places where topDeck(of: deck) == deck && topPlaces[deck] != nil {
            topPlaces[deck] = own
        }
        let topsInOldOrder = topPlaces.sorted { ($0.value, $0.key) < ($1.value, $1.key) }.map(\.key)

        let engine = try Engine(location: .folder(caseFolder), time: time)
        let queue = try engine.queue(.defaults).map(\.deck)
        let rows = try Dictionary(engine.decks().map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })

        var topsInQueue: [String] = []
        for deck in queue where topsInQueue.last != topDeck(of: deck) {
            topsInQueue.append(topDeck(of: deck))
        }
        #expect(topsInQueue == topsInOldOrder, "seed \(seed)")
        #expect(Set(queue) == Set(cards.map(\.deck)), "seed \(seed)")
        for deck in queue {
            let firstCameIn = cards.filter { $0.deck == deck }.map(\.createdAt).min()
            let place = rows[deck]?.queuePlace ?? firstCameIn
            #expect(place == topPlaces[topDeck(of: deck)], "seed \(seed), \(deck)")
        }
    }

    // Field times say which change wins in sync, so the copies keep those of
    // the deck they came from. With sync off, nothing waits to be sent. A
    // deck at the top with no place of its own takes the time its decks'
    // first card came in, and a deck inside it already there takes no row.
    @Test(
        "the migration to folders keeps when each field it copies last changed, sends nothing while sync is off, and gives a deck at the top with no place of its own the place its first card inside gave it",
        .bug(id: 620))
    func theMigrationKeepsFieldTimesAndPlaces() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "Ficha.sqlite")
        let place = time.now - days(2)
        try saveDatabaseBeforeFolders(at: file, at: time.now - days(1), place: place)
        let colored = time.now - days(3)
        let tango = time.now - days(5)
        let musica = time.now - days(4)
        let database = try DatabasePool(path: file.path(percentEncoded: false))
        try database.write { db in
            try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
            try db.execute(sql: "UPDATE syncDevice SET isOn = 0")
            try db.execute(
                sql: """
                    INSERT INTO syncFieldTime (recordType, recordName, field, changedAt)
                    VALUES ('deck', 'Arte', 'color', ?);
                    INSERT INTO card (id, type, front, back, tags, createdAt, deck)
                    VALUES (6, 'concept', 'Libertango', 'De Piazzolla.', '[]', ?, 'Música::Tango'),
                           (7, 'concept', 'Bolero', 'De Ravel.', '[]', ?, 'Música');
                    """,
                arguments: [colored, tango, musica])
            try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
        }
        try database.close()

        let engine = try Engine(location: .folder(folder), time: time)
        var readOnly = Configuration()
        readOnly.readonly = true
        let (colorTimes, waiting, rows) = try DatabaseQueue(
            path: path(of: "Ficha.sqlite"), configuration: readOnly
        ).read { db in
            (
                try Date.fetchAll(
                    db,
                    sql: """
                        SELECT changedAt FROM syncFieldTime
                        WHERE recordType = 'deck' AND field = 'color' AND recordName LIKE 'Arte::%' ORDER BY recordName
                        """),
                try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM syncPending") ?? -1,
                try String.fetchAll(db, sql: "SELECT name FROM deck WHERE name LIKE 'Música%' ORDER BY name")
            )
        }
        let decks = try Dictionary(engine.decks().map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })

        #expect(colorTimes == [colored, colored, colored])
        #expect(waiting == 0)
        #expect(try engine.changesToSend().isEmpty)
        #expect(rows == ["Música"])
        #expect(decks["Música"]?.queuePlace == tango)
        #expect(try engine.queue(.defaults).map(\.deck).prefix(2) == ["Música", "Música::Tango"])
    }

    // Arte::Escultura took Arte's choice to sync; once only chosen decks
    // sync, the deletion triggers the migration made again read it from
    // Arte::Escultura alone. It's put back so La Piedad can be met.
    @Test(
        "after the migration to folders, deleting a card of a deck that took its choice to sync from the deck it sat inside sends its deletion and its review log's",
        .bug(id: 620))
    func aCardOfADeckThatTookItsChoiceSendsItsDeletion() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try saveDatabaseBeforeFolders(
            at: folder.appending(path: "Ficha.sqlite"), at: time.now - days(1), place: time.now - days(2))
        let engine = try Engine(location: .folder(folder), time: time)
        try engine.syncOnlyChosenDecks(true)
        try engine.stopSettingAside(deck: "Arte::Escultura")
        let piedad = try #require(try engine.cards().first { $0.front == "La Piedad" })
        try engine.meet(piedad)

        let waiting = try engine.recorded { _ = try engine.delete([piedad.id]) }

        #expect(Set(waiting.map(\.row.recordType)) == [.card, .reviewLogEntry])
        #expect(waiting.map(\.kind) == [.deleted, .deleted])
    }

    /// The path of a file in the data folder.
    private func path(of file: String) -> String {
        folder.appending(path: file).path(percentEncoded: false)
    }

    /// Saves a database as the first version of Ficha left it, with one
    /// capture, in the data folder.
    private func saveFirstVersionDatabase(capturing text: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FichaDataTests.saveFirstVersionDatabase(
            at: folder.appending(path: "Ficha.sqlite"), capturing: text, at: time.now)
    }

    /// Saves a database as Ficha left it before card notifications, through
    /// the schema's migrations up to the one before them, with a card that
    /// has a first view, a review from an appearance and a review ahead.
    private func saveDatabaseBeforeCardNotifications() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let database = try DatabasePool(path: path(of: "Ficha.sqlite"))
        try Schema.migrator.migrate(database, upTo: "v8 held-back appearances")
        let now = time.now
        try database.write { db in
            try db.execute(
                sql: "INSERT INTO capture (id, text, createdAt, refinedAt) VALUES (1, 'serendipia', ?, ?)",
                arguments: [now, now])
            try db.execute(
                sql: """
                    INSERT INTO card (id, type, front, back, tags, createdAt, captureId)
                    VALUES (1, 'word', 'serendipia', 'Un hallazgo valioso por casualidad.', '[]', ?, 1)
                    """,
                arguments: [now])
            try db.execute(
                sql: """
                    INSERT INTO reviewLog (cardId, kind, rating, answeredAt, responseTime, trigger, isAhead)
                    VALUES (1, 'firstView', NULL, ?, 8.25, 'reviewNow', 0),
                        (1, 'review', 'hard', ?, 2.5, 'appearance', 0),
                        (1, 'review', 'good', ?, 4, 'reviewNow', 1)
                    """,
                arguments: [now, now + hours(1), now + hours(2)])
        }
        try database.close()
    }
}

/// Saves a database at `file` as Ficha left it before it kept how sync
/// stands, through the schema's migrations up to the last one before it,
/// main's last as #298's first stage began: with sync on or off, as
/// `syncIsOn` says, and with a state CKSyncEngine saved, as on a device that
/// synced, when `synced` says so.
func saveDatabaseBeforeHowSyncStands(at file: URL, syncIsOn: Bool, synced: Bool) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v23 the settings that decide progress")
    try database.write { db in
        try db.execute(
            sql: "UPDATE syncDevice SET isOn = ?, engineState = ?",
            arguments: [syncIsOn, synced ? Data("a state CKSyncEngine saved".utf8) : nil])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before selective sync,
/// through the schema's migrations up to the one before it, with sync on, as
/// "v24 how sync stands" left it: with a card made at `time`, written as a
/// change not to send, when `holdsCards` says so, and with a state
/// CKSyncEngine saved, as on a device that synced, when `synced` says so.
func saveDatabaseBeforeSelectiveSync(at file: URL, holdsCards: Bool, synced: Bool, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v25 the cards' zone in iCloud")
    try database.write { db in
        if holdsCards {
            try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
            try db.execute(
                sql: """
                    INSERT INTO card (type, front, back, tags, createdAt)
                    VALUES ('word', 'serendipia', 'Un hallazgo por casualidad.', '[]', ?)
                    """,
                arguments: [time])
            try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
        }
        try db.execute(
            sql: "UPDATE syncDevice SET isOn = 1, engineState = ?",
            arguments: [synced ? Data("a state CKSyncEngine saved".utf8) : nil])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before tags sat inside tags,
/// through the schema's migrations up to the one before them, with a card
/// for each list of tags in `tags`, made at `time`, each tag as it's written
/// there, and each card's front its tags, joined by commas.
func saveDatabaseBeforeTagsInsideTags(at file: URL, tagging tags: [[String]], at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v26 selective sync")
    try database.write { db in
        for cardTags in tags {
            try db.execute(
                sql: "INSERT INTO card (type, front, back, tags, createdAt) VALUES ('word', ?, 'Un tema.', ?, ?)",
                arguments: [
                    cardTags.joined(separator: ", "),
                    String(decoding: try JSONEncoder().encode(cardTags), as: UTF8.self),
                    time,
                ])
        }
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before card types of the
/// user's own, through the schema's migrations up to the one before them,
/// with sync on, and a card of each of the four types and one with none,
/// made at `time`, each card's front its type, or "none".
func saveDatabaseBeforeUserTypes(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v27 tags inside tags")
    try database.write { db in
        for type in ["word", "concept", "quote", "question", nil] {
            try db.execute(
                sql: "INSERT INTO card (type, front, back, tags, createdAt) VALUES (?, ?, 'Un tipo.', '[]', ?)",
                arguments: [type, type ?? "none", time])
        }
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before pinned tags, through
/// the schema's migrations up to the one before them, with sync on and
/// nothing waiting to be sent: a card tagged historia::Roma and lenguaje,
/// made at `time`, and a row of the `tag` table for each kind of thing a tag
/// had of its own, ciencia's for a tag no card carries.
func saveDatabaseBeforePinnedTags(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v28 card types of the user's own")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (type, front, back, tags, createdAt)
                VALUES ('word', 'Coliseo', 'Un anfiteatro.', '["historia::Roma","lenguaje"]', ?);
                INSERT INTO tag (name, switchedOn, color, emoji, chosenToSync) VALUES
                    ('ciencia', 'setAside', 'blue', NULL, 0),
                    ('historia', 'priority', NULL, '📜', 1),
                    ('lenguaje', NULL, NULL, NULL, 1);
                """,
            arguments: [time])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before decks, through the
/// schema's migrations up to the one before them, with sync on and nothing
/// waiting to be sent: two cards made at `time`, Coliseo tagged
/// historia::Roma and lenguaje, and ADN tagged ciencia, and a row of the
/// `tag` table for each kind of thing a tag had of its own.
func saveDatabaseBeforeDecks(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v30 changes to tags")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (type, front, back, tags, createdAt) VALUES
                    ('word', 'Coliseo', 'Un anfiteatro.', '["historia::Roma","lenguaje"]', ?),
                    ('concept', 'ADN', 'La molécula de la herencia.', '["ciencia"]', ?);
                INSERT INTO tag (name, switchedOn, color, emoji, chosenToSync) VALUES
                    ('ciencia', 'setAside', 'blue', NULL, 0),
                    ('historia', 'priority', NULL, '📜', 1),
                    ('lenguaje', NULL, NULL, NULL, 1);
                """,
            arguments: [time, time])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before the scheduling
/// settings, through the schema's migrations up to the one before them, with
/// sync on and nothing waiting to be sent: the settings that decide progress
/// the app moved in, a ladder of 10 minutes, 6 hours and 3 days, 12 new cards
/// a day and the offer to flag a card after 4 agains; serendipia, met at
/// `time`, rated good 10 minutes later from an appearance, and hard ahead an
/// hour after that from a card notification; and ubuntu, going both ways,
/// placed back first by an import on the third step, due 4 days later.
func saveDatabaseBeforeSchedulingSettings(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v31 decks")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO progressSettings (id, ladder, newCardsPerDay, forgottenOftenAfter)
                VALUES (1, '[600,21600,259200]', 12, 4);
                INSERT INTO card (id, type, front, back, tags, createdAt, bothWays)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '[]', ?, 0),
                    (2, 'concept', 'ubuntu', 'Soy porque somos.', '[]', ?, 1);
                INSERT INTO reviewLog
                    (cardId, kind, rating, step, due, answeredAt, responseTime, trigger, isAhead, way)
                VALUES (1, 'firstView', NULL, NULL, NULL, ?, 8.25, 'reviewNow', 0, 'frontFirst'),
                    (1, 'review', 'good', NULL, NULL, ?, 3, 'appearance', 0, 'frontFirst'),
                    (1, 'review', 'hard', NULL, NULL, ?, NULL, 'appearance', 1, 'frontFirst'),
                    (2, 'placement', NULL, 2, ?, ?, NULL, NULL, 0, 'backFirst');
                """,
            arguments: [time, time, time, time + minutes(10), time + hours(1), time + days(4), time])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before the scheduler replaced
/// the ladder, through the schema's migrations up to the one before it, with
/// sync on and nothing waiting to be sent: settings with a ladder of 10
/// minutes, 6 hours and 3 days, changed at `time`, learning steps of 10
/// minutes and an hour, a relearning step of 30 minutes, 12 new cards a day
/// and the offer to flag a card after 4 agains; serendipia, met at `time`,
/// and rated good 10 minutes later from an appearance, which kept the
/// ladder's 4 hours as its interval; and ubuntu, going both ways, placed back
/// first by an import on the third step, due 4 days later, and rated good
/// then.
func saveDatabaseBeforeTheSchedulerReplacedTheLadder(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v32 the scheduler's settings and each review's interval")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO progressSettings
                    (id, ladder, newCardsPerDay, forgottenOftenAfter, learningSteps, relearningSteps)
                VALUES (1, '[600,21600,259200]', 12, 4, '[600,3600]', '[1800]');
                INSERT INTO syncFieldTime (recordType, recordName, field, changedAt)
                VALUES ('progressSettings', 'progressSettings', 'ladder', ?);
                INSERT INTO card (id, type, front, back, tags, createdAt, bothWays)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '[]', ?, 0),
                    (2, 'concept', 'ubuntu', 'Soy porque somos.', '[]', ?, 1);
                INSERT INTO reviewLog
                    (cardId, kind, rating, step, due, answeredAt, responseTime, trigger, isAhead, way, interval)
                VALUES (1, 'firstView', NULL, NULL, NULL, ?, 8.25, 'reviewNow', 0, 'frontFirst', NULL),
                    (1, 'review', 'good', NULL, NULL, ?, 3, 'appearance', 0, 'frontFirst', 14400),
                    (2, 'placement', NULL, 2, ?, ?, NULL, NULL, 0, 'backFirst', NULL),
                    (2, 'review', 'good', NULL, NULL, ?, 2, 'reviewNow', 0, 'backFirst', 1036800);
                """,
            arguments: [
                time, time, time, time, time + minutes(10), time + days(4), time, time + days(4),
            ])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before the scheduler replaced
/// the ladder, through the schema's migrations up to the one before it, with
/// sync on and nothing waiting to be sent: serendipia, met at `time`, and an
/// hour later rated again on another device and good on this one at the
/// same moment, the again written first.
func saveDatabaseWithTwoReviewsOfOneMoment(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v32 the scheduler's settings and each review's interval")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '[]', ?);
                INSERT INTO reviewLog (cardId, kind, rating, answeredAt, responseTime, trigger, isFromAnotherDevice)
                VALUES (1, 'firstView', NULL, ?, 8, 'reviewNow', 0),
                    (1, 'review', 'again', ?, 3, 'reviewNow', 1),
                    (1, 'review', 'good', ?, 2, 'appearance', 0);
                """,
            arguments: [time, time, time + hours(1), time + hours(1)])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before tags had anything of
/// their own, through the schema's migrations up to the one before them,
/// with three cards tagged "filosofía" and "lenguaje", approved at `time`:
/// one in Lucas's reviews, met then, one flagged then, and one buried then.
func saveDatabaseBeforeTags(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v10 planned appearances")
    try database.write { db in
        try db.execute(
            sql: "INSERT INTO capture (id, text, createdAt, refinedAt) VALUES (1, 'ubuntu', ?, ?)",
            arguments: [time, time])
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt, captureId, flagNote, flaggedAt, buriedAt)
                VALUES (1, 'word', 'ubuntu', 'Humanidad.', '["filosofía"]', ?, 1, NULL, NULL, NULL),
                    (2, 'word', 'eudaimonía', 'Vida plena.', '["filosofía", "lenguaje"]', ?, 1,
                        'Falta un ejemplo', ?, NULL),
                    (3, 'word', 'ataraxia', 'Serenidad.', '["filosofía"]', ?, 1, NULL, NULL, ?)
                """,
            arguments: [time, time, time, time, time])
        try db.execute(
            sql: """
                INSERT INTO reviewLog (cardId, kind, rating, answeredAt, responseTime, trigger, isAhead)
                VALUES (1, 'firstView', NULL, ?, 8.25, 'reviewNow', 0)
                """,
            arguments: [time])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before cards without a type
/// or a capture, through the schema's migrations up to the one before them,
/// with everything made at `time`: two cards approved from "serendipia", one
/// on the second step and one flagged, an expansion of the first, a buried
/// card approved from "ubuntu", and a fourth card, deleted.
func saveDatabaseBeforeOptionalTypes(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v11 tags")
    try database.write { db in
        try db.execute(
            sql: """
                INSERT INTO capture (id, text, createdAt, refinedAt) VALUES (1, 'serendipia', ?, ?),
                    (2, 'ubuntu', ?, ?)
                """,
            arguments: [time, time, time, time])
        try db.execute(
            sql: """
                INSERT INTO card
                    (id, type, front, back, tags, source, createdAt, captureId, flagNote, flaggedAt, buriedAt)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '["lenguaje"]',
                        'Un ensayo de Borges', ?, 1, NULL, NULL, NULL),
                    (2, 'question', '¿De dónde viene «serendipia»?', 'De un cuento persa.',
                        '["lenguaje", "historia"]', NULL, ?, 1, 'Falta un ejemplo', ?, NULL),
                    (3, 'concept', 'ubuntu', 'Soy porque somos.', '["filosofía"]', NULL, ?, 2, NULL, NULL, ?),
                    (4, 'quote', 'Caminante, no hay camino', 'Antonio Machado.', '[]', NULL, ?, 2, NULL, NULL, NULL)
                """,
            arguments: [time, time, time, time, time, time])
        try db.execute(sql: "DELETE FROM card WHERE id = 4")
        try db.execute(
            sql: "INSERT INTO capture (id, text, createdAt, expandsCardId) VALUES (3, 'Serendipia', ?, 1)",
            arguments: [time])
        try db.execute(
            sql: """
                INSERT INTO reviewLog (cardId, kind, rating, answeredAt, responseTime, trigger, isAhead)
                VALUES (1, 'firstView', NULL, ?, 8.25, 'reviewNow', 0),
                    (1, 'review', 'good', ?, NULL, 'appearance', 0),
                    (3, 'firstView', NULL, ?, 6, 'appearance', 0)
                """,
            arguments: [time, time + hours(1), time])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before placements, through
/// the schema's migrations up to the one before them, with three cards made
/// at `time`: serendipia, met then, good an hour later and good again ahead
/// of time two hours after that; ubuntu, met then from a card notification,
/// and again two hours later; and petricor, new.
func saveDatabaseBeforePlacements(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v13 images on cards")
    try database.write { db in
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '[]', ?),
                    (2, NULL, 'ubuntu', 'Soy porque somos.', '[]', ?),
                    (3, 'word', 'petricor', 'El olor de la lluvia.', '[]', ?)
                """,
            arguments: [time, time, time])
        try db.execute(
            sql: """
                INSERT INTO reviewLog (cardId, kind, rating, answeredAt, responseTime, trigger, isAhead)
                VALUES (1, 'firstView', NULL, ?, 8.25, 'reviewNow', 0),
                    (2, 'firstView', NULL, ?, NULL, 'appearance', 0),
                    (1, 'review', 'good', ?, 3, 'appearance', 0),
                    (2, 'review', 'again', ?, 5, 'reviewNow', 0),
                    (1, 'review', 'good', ?, 2, 'reviewNow', 1)
                """,
            arguments: [time, time, time + hours(1), time + hours(2), time + hours(3)])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before it kept when a card's
/// front or back last changed, through the schema's migrations up to the one
/// before it, with two cards approved at `time`: serendipia and ubuntu.
func saveDatabaseBeforeEditedTimes(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v14 placements in the review log")
    try database.write { db in
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo.', '[]', ?),
                    (2, 'concept', 'ubuntu', 'Soy porque somos.', '[]', ?)
                """,
            arguments: [time, time])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before sounds on cards,
/// through the schema's migrations up to the one before them, with two cards
/// approved at `time`: hornero, with `image` on its front, and ubuntu.
func saveDatabaseBeforeSounds(at file: URL, at time: Date, image: ImageName) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v16 follow-ups")
    try database.write { db in
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, frontImage, tags, createdAt)
                VALUES (1, 'word', 'hornero', 'Un pájaro.', ?, '[]', ?),
                    (2, 'concept', 'ubuntu', 'Soy porque somos.', NULL, '[]', ?)
                """,
            arguments: [image.rawValue, time, time])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before a card could go both
/// ways, through the schema's migrations up to the one before it, with two
/// cards approved at `time`: serendipia, met then and good an hour later,
/// and ubuntu, new.
func saveDatabaseBeforeBothWays(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v17 sounds on cards")
    try database.write { db in
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '[]', ?),
                    (2, 'concept', 'ubuntu', 'Soy porque somos.', '[]', ?)
                """,
            arguments: [time, time])
        try db.execute(
            sql: """
                INSERT INTO reviewLog (cardId, kind, rating, answeredAt, responseTime, trigger, isAhead)
                VALUES (1, 'firstView', NULL, ?, 8.25, 'reviewNow', 0),
                    (1, 'review', 'good', ?, 3, 'appearance', 0)
                """,
            arguments: [time, time + hours(1)])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before the review log said
/// which way each answer went, through the schema's migrations up to the one
/// before it, with a card approved at `time` that goes both ways:
/// serendipia, met then and good an hour later.
func saveDatabaseBeforeWays(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v18 cards that go both ways")
    try database.write { db in
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt, bothWays)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '[]', ?, 1)
                """,
            arguments: [time])
        try db.execute(
            sql: """
                INSERT INTO reviewLog (cardId, kind, rating, answeredAt, responseTime, trigger, isAhead)
                VALUES (1, 'firstView', NULL, ?, 8.25, 'reviewNow', 0),
                    (1, 'review', 'good', ?, 3, 'appearance', 0)
                """,
            arguments: [time, time + hours(1)])
    }
    try database.close()
}

/// The names of the images and sounds on ubuntu, in `saveDatabaseBeforeIDs`,
/// which only its row holds.
private let ubuntuFiles = (
    frontImage: String(repeating: "a", count: 64) + ".png", backImage: String(repeating: "b", count: 64) + ".jpg",
    frontSound: String(repeating: "c", count: 64) + ".m4a", backSound: String(repeating: "d", count: 64) + ".m4a"
)

/// Saves a database at `file` as Ficha left it before rows had IDs unique
/// across devices, through the schema's migrations up to the one before them,
/// with everything made at `time`, and every column the migration copies
/// filled on some row: serendipia, approved from its capture, tagged
/// "lenguaje", which is blue, met then, good an hour later and hard ahead an
/// hour after that; ubuntu, tagged "filosofía", with a source, images and
/// sounds, edited, flagged and buried, going both ways and placed back first
/// by an import;
/// ojalá, a capture in the inbox that follows serendipia up, and another,
/// with a note and a source, that expands ubuntu; and petricor, with its
/// capture, the last one, and its first view, deleted.
func saveDatabaseBeforeIDs(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v19 the way each answer went")
    try database.write { db in
        try db.execute(
            sql: """
                INSERT INTO capture (id, text, createdAt, refinedAt)
                VALUES (1, 'serendipia', ?, ?), (4, 'petricor', ?, ?)
                """,
            arguments: [time, time, time, time])
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt, captureId)
                VALUES (1, 'word', 'serendipia', 'Un hallazgo por casualidad.', '["lenguaje"]', ?, 1),
                    (3, 'word', 'petricor', 'El olor de la lluvia.', '[]', ?, 4)
                """,
            arguments: [time, time])
        try db.execute(
            sql: """
                INSERT INTO card (
                    id, type, front, back, tags, source, createdAt, flagNote, flaggedAt, buriedAt, frontImage,
                    backImage, editedAt, frontSound, backSound, bothWays)
                VALUES (
                    2, 'concept', 'ubuntu', 'Soy porque somos.', '["filosofía"]', 'Desmond Tutu', ?,
                    'Falta un ejemplo', ?, ?, ?, ?, ?, ?, ?, 1)
                """,
            arguments: [
                time, time + hours(4), time + hours(5), ubuntuFiles.frontImage, ubuntuFiles.backImage,
                time + hours(3), ubuntuFiles.frontSound, ubuntuFiles.backSound,
            ])
        try db.execute(
            sql: """
                INSERT INTO capture (id, text, note, source, createdAt, expandsCardId, followsUpCardId)
                VALUES (2, 'ojalá', NULL, NULL, ?, NULL, 1),
                    (3, 'ubuntu, en zulú', 'Del proverbio', 'Una charla', ?, 2, NULL)
                """,
            arguments: [time, time])
        try db.execute(
            sql: """
                INSERT INTO reviewLog
                    (cardId, kind, rating, step, due, answeredAt, responseTime, trigger, isAhead, way)
                VALUES (1, 'firstView', NULL, NULL, NULL, ?, 8.25, 'reviewNow', 0, 'frontFirst'),
                    (1, 'review', 'good', NULL, NULL, ?, 3, 'appearance', 0, 'frontFirst'),
                    (1, 'review', 'hard', NULL, NULL, ?, NULL, 'appearance', 1, 'frontFirst'),
                    (2, 'placement', NULL, 2, ?, ?, NULL, NULL, 0, 'backFirst'),
                    (3, 'firstView', NULL, NULL, NULL, ?, 6, 'reviewNow', 0, 'frontFirst')
                """,
            arguments: [time, time + hours(1), time + hours(2), time + days(4), time, time])
        try db.execute(sql: "INSERT INTO tag (name, color) VALUES ('lenguaje', 'blue')")
        try db.execute(sql: "DELETE FROM reviewLog WHERE cardId = 3")
        try db.execute(sql: "DELETE FROM card WHERE id = 3")
        try db.execute(sql: "DELETE FROM capture WHERE id = 4")
    }
    try database.close()
}

/// Checks that `engine` has every row of `saveDatabaseBeforeIDs`, saved at
/// `time`, as it was, each entry of the review log with an ID of its own and
/// answering none, and gives a new card or capture an id after the deleted
/// one's. A review log entry's id is never seen, so a deleted one's doesn't
/// matter.
func expectEveryRowWithAnIDAsBeforeIDs(in engine: Engine, at time: Date) throws {
    #expect(
        try engine.cards() == [
            Card(
                id: 1, type: .word, front: "serendipia", back: "Un hallazgo por casualidad.", frontHTML: nil,
                backHTML: nil, frontImage: nil, backImage: nil, frontSound: nil, backSound: nil, deck: Deck.defaultName,
                alsoIn: [], tags: ["lenguaje"], source: nil,
                createdAt: time,
                editedAt: nil, flag: nil, buriedAt: nil, setAsideBy: nil, bothWays: false),
            Card(
                id: 2, type: .concept, front: "ubuntu", back: "Soy porque somos.", frontHTML: nil, backHTML: nil,
                frontImage: ImageName(rawValue: ubuntuFiles.frontImage),
                backImage: ImageName(rawValue: ubuntuFiles.backImage),
                frontSound: SoundName(rawValue: ubuntuFiles.frontSound),
                backSound: SoundName(rawValue: ubuntuFiles.backSound), deck: Deck.defaultName, alsoIn: [],
                tags: ["filosofía"], source: "Desmond Tutu",
                createdAt: time, editedAt: time + hours(3),
                flag: Flag(note: "Falta un ejemplo", flaggedAt: time + hours(4)), buriedAt: time + hours(5),
                setAsideBy: nil, bothWays: true),
        ])
    #expect(try engine.allTags() == [CardTag(name: "filosofía"), CardTag(name: "lenguaje", color: .blue)])
    // The database keeps the captures, unread (#540).
    #expect(try engine.capturesCardsCameFrom() == [1, nil])
    let captures = try engine.olderCaptures()
    #expect(
        captures.map(\.capture) == [
            Capture(
                id: 1, text: "serendipia", note: nil, source: nil, createdAt: time, expandsCardID: nil,
                followsUpCardID: nil),
            Capture(
                id: 2, text: "ojalá", note: nil, source: nil, createdAt: time, expandsCardID: nil,
                followsUpCardID: 1),
            Capture(
                id: 3, text: "ubuntu, en zulú", note: "Del proverbio", source: "Una charla", createdAt: time,
                expandsCardID: 2, followsUpCardID: nil),
        ])
    #expect(captures.map(\.isRefined) == [true, false, false])
    // The placement holds the interval of its step on the ladder Ficha
    // shipped, as the database held no other (#407).
    #expect(
        try engine.reviewLog().map(\.withoutIDs) == [
            ReviewLogEntry(
                cardID: 1, kind: .review(.again), answeredAt: time, responseTime: .milliseconds(8_250),
                trigger: .reviewNow, interval: .seconds(hours(1))),
            ReviewLogEntry(
                cardID: 1, kind: .review(.good), answeredAt: time + hours(1), responseTime: .seconds(3),
                trigger: .appearance, interval: .seconds(hours(4))),
            ReviewLogEntry(
                cardID: 1, kind: .review(.hard), answeredAt: time + hours(2), responseTime: nil,
                trigger: .appearance, isAhead: true, interval: .seconds(hours(4))),
            ReviewLogEntry(
                placing: 2, way: .backFirst, on: Placement(interval: .seconds(days(2)), due: time + days(4), ease: 2.5),
                at: time),
        ])
    // Each entry has an ID of its own, and each review answers the entry
    // before it, as the scheduler carried them over (#407).
    let log = try engine.reviewLog()
    #expect(Set(log.compactMap(\.uuid)).count == 4)
    #expect(log.map(\.answeredEntry) == [nil, log[0].uuid, log[1].uuid, nil])
    // The ids of the card and the capture deleted before aren't given again.
    #expect(try engine.create(card(nil, front: "ataraxia", back: "Serenidad.")).id == 4)
    #expect(try engine.olderCapture("eudaimonía").id == 5)
}

/// Checks that `engine` has every card of `saveDatabaseBeforeOptionalTypes`
/// as it was saved at `time`: its type, standing, step and review log, and,
/// in the database, unread, its capture, and the expansion still attached
/// to its card, which follows none up.
func expectEveryCardAsItWasBeforeOptionalTypes(in engine: Engine, at time: Date) throws {
    let cards = try engine.cards()
    #expect(cards.map(\.id) == [1, 2, 3])
    #expect(cards.map(\.type) == [.word, .question, .concept])
    #expect(try engine.capturesCardsCameFrom() == [1, 1, 2])
    #expect(cards.map(\.front) == ["serendipia", "¿De dónde viene «serendipia»?", "ubuntu"])
    #expect(cards.map(\.back) == ["Un hallazgo por casualidad.", "De un cuento persa.", "Soy porque somos."])
    #expect(cards.map(\.tags) == [["lenguaje"], ["lenguaje", "historia"], ["filosofía"]])
    #expect(cards.map(\.source) == ["Un ensayo de Borges", nil, nil])
    #expect(cards.map(\.createdAt) == [time, time, time])
    #expect(
        cards.map(\.standing) == [
            .inReviews, .flagged(Flag(note: "Falta un ejemplo", flaggedAt: time)), .buried(at: time, flag: nil),
        ])
    let scheduler = ReviewSettings.defaults.scheduler
    // Its first view, then good an hour later: the second learning step,
    // which waits four hours.
    #expect(try engine.standing(of: 1, with: scheduler).stageAndDue == learning(step: 1, due: time + hours(5)))
    #expect(try engine.standing(of: 2, with: scheduler) == .new)
    #expect(try engine.standing(of: 3, with: scheduler).stageAndDue == learning(step: 0, due: time + hours(1)))
    #expect(
        try engine.reviewLog().map(\.withoutIDs) == [
            ReviewLogEntry(
                cardID: 1, kind: .review(.again), answeredAt: time, responseTime: .milliseconds(8_250),
                trigger: .reviewNow, interval: .seconds(hours(1))),
            ReviewLogEntry(
                cardID: 1, kind: .review(.good), answeredAt: time + hours(1), responseTime: nil,
                trigger: .appearance, interval: .seconds(hours(4))),
            ReviewLogEntry(
                cardID: 3, kind: .review(.again), answeredAt: time, responseTime: .seconds(6), trigger: .appearance,
                interval: .seconds(hours(1))),
        ])
    let expansion = try #require(try engine.olderCaptures().first { $0.capture.id == 3 })
    #expect(expansion.capture.expandsCardID == 1)
    #expect(expansion.capture.followsUpCardID == nil)
}

/// Saves a database at `file` as the first version of Ficha left it, written
/// by hand with that version's only migration and one capture, captured at
/// `time`.
func saveFirstVersionDatabase(at file: URL, capturing text: String, at time: Date) throws {
    var firstVersion = DatabaseMigrator()
    firstVersion.registerMigration("v1 captures") { db in
        try db.create(table: "capture") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("text", .text).notNull()
            table.column("note", .text)
            table.column("source", .text)
            table.column("createdAt", .datetime).notNull()
        }
    }
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try firstVersion.migrate(database)
    try database.write { db in
        try db.execute(sql: "INSERT INTO capture (text, createdAt) VALUES (?, ?)", arguments: [text, time])
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before the queue of decks,
/// through the schema's migrations up to the one before it, with sync on and
/// nothing waiting to be sent: ubuntu, approved at `time`, and, when
/// `storingSettings`, the settings that decide progress stored as Ficha
/// started with them then, 5 new cards a day and a desired retention of 90%.
func saveDatabaseBeforeTheQueue(at file: URL, storingSettings: Bool, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v33 the scheduler replaces the ladder")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt)
                VALUES (1, 'concept', 'ubuntu', 'Soy porque somos.', '[]', ?)
                """,
            arguments: [time])
        if storingSettings {
            try db.execute(
                sql: """
                    INSERT INTO progressSettings (id, newCardsPerDay, forgottenOftenAfter, desiredRetention)
                    VALUES (1, 5, 8, 0.9)
                    """)
        }
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before a deck had a
/// description (ADR 0044), through the schema's migrations up to the one
/// before it, with sync on and nothing waiting to be sent: La Gioconda in
/// Arte, whose row holds its emoji, 🎨, and Coliseo in Historia, which has
/// no row, both approved at `time`.
func saveDatabaseBeforeDescriptions(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v34 a deck's place in the queue")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt, deck)
                VALUES (1, 'concept', 'La Gioconda', 'De Leonardo.', '[]', ?, 'Arte'),
                       (2, 'concept', 'Coliseo', 'Un anfiteatro.', '[]', ?, 'Historia')
                """,
            arguments: [time, time])
        try db.execute(sql: "INSERT INTO deck (name, emoji, madeHere) VALUES ('Arte', '🎨', 1)")
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before a side had its
/// formatting (#619), through the schema's migrations up to the one before
/// it, with sync on and nothing waiting to be sent: La Gioconda and
/// Coliseo, made at `time`.
func saveDatabaseBeforeFormatting(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v36 Ficha's day")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt, deck)
                VALUES (1, 'concept', 'La Gioconda', 'De Leonardo.', '[]', ?, 'Arte'),
                       (2, 'concept', 'Coliseo', 'Un anfiteatro.', '[]', ?, 'Historia')
                """,
            arguments: [time, time])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before a card could be in
/// several decks (#622), through the schema's migrations up to the one
/// before it, with sync on and nothing waiting to be sent: La Gioconda in
/// Arte and Coliseo in Historia, made at `time`.
func saveDatabaseBeforeOtherDecks(at file: URL, at time: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v38 folders")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt, deck)
                VALUES (1, 'concept', 'La Gioconda', 'De Leonardo.', '[]', ?, 'Arte'),
                       (2, 'concept', 'Coliseo', 'Un anfiteatro.', '[]', ?, 'Historia')
                """,
            arguments: [time, time])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before folders (ADR 0052),
/// through the schema's migrations up to the last one before them, with sync
/// on and nothing waiting to be sent, its cards approved at `time`, all new:
/// Arte, set aside, red, 🎨 and chosen to sync, with no card of its own;
/// Arte::Pintura, with La Gioconda, whose row holds its own emoji, 🖼️;
/// Arte::Escultura, with La Piedad, and Arte::Pintura::Barroco, with Las
/// Meninas, which have no row; Historia, with Partenón, at `place` in the
/// queue; and Historia::Roma, with Coliseo, which has no row.
func saveDatabaseBeforeFolders(at file: URL, at time: Date, place: Date) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v37 a side's formatting")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        try db.execute(
            sql: """
                INSERT INTO card (id, type, front, back, tags, createdAt, deck)
                VALUES (1, 'concept', 'La Gioconda', 'De Leonardo.', '[]', ?, 'Arte::Pintura'),
                       (2, 'concept', 'La Piedad', 'De Miguel Ángel.', '[]', ?, 'Arte::Escultura'),
                       (3, 'concept', 'Las Meninas', 'De Velázquez.', '[]', ?, 'Arte::Pintura::Barroco'),
                       (4, 'concept', 'Partenón', 'Un templo.', '[]', ?, 'Historia'),
                       (5, 'concept', 'Coliseo', 'Un anfiteatro.', '[]', ?, 'Historia::Roma')
                """,
            arguments: [time, time, time, time, time])
        try db.execute(
            sql: """
                INSERT INTO deck (name, switchedOn, color, emoji, chosenToSync, madeHere)
                VALUES ('Arte', 'setAside', 'red', '🎨', 1, 1)
                """)
        try db.execute(sql: "INSERT INTO deck (name, emoji, madeHere) VALUES ('Arte::Pintura', '🖼️', 1)")
        try db.execute(
            sql: "INSERT INTO deck (name, queuePlace, madeHere) VALUES ('Historia', ?, 1)", arguments: [place])
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
        try db.execute(sql: "DELETE FROM syncPending")
    }
    try database.close()
}

/// Saves a database at `file` as Ficha left it before folders (ADR 0052),
/// through the schema's migrations up to the last one before them, with sync
/// on and nothing waiting to be sent: one card in its deck, by its whole
/// name, that came in at its time, for each of `cards`, and each deck of
/// `places` at its place in the queue.
func saveDatabaseBeforeFolders(
    at file: URL, cards: [(deck: String, createdAt: Date)], places: [String: Date]
) throws {
    let database = try DatabasePool(path: file.path(percentEncoded: false))
    try Schema.migrator.migrate(database, upTo: "v37 a side's formatting")
    try database.write { db in
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 0")
        for (index, card) in cards.enumerated() {
            try db.execute(
                sql: """
                    INSERT INTO card (id, type, front, back, tags, createdAt, deck)
                    VALUES (?, 'concept', ?, 'Una tarjeta.', '[]', ?, ?)
                    """,
                arguments: [index + 1, "Tarjeta \(index + 1)", card.createdAt, card.deck])
        }
        for (deck, place) in places {
            try db.execute(
                sql: "INSERT INTO deck (name, queuePlace, madeHere) VALUES (?, ?, 1)", arguments: [deck, place])
        }
        try db.execute(sql: "UPDATE syncWrite SET recordsChanges = 1")
        try db.execute(sql: "DELETE FROM syncPending")
    }
    try database.close()
}

/// SplitMix64: numbers that look random, the same for the same seed in
/// every run.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}
