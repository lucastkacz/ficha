import FichaData
import Foundation
import Testing

/// Tests on Ficha Dev's scratch run started over, as `make try` asks it, so a
/// build is tried as someone new finds the real Ficha (ADR 0053), in an App
/// Group's folder and preferences' domains of the test's own.
final class StartingOverTests {
    /// An App Group's folder of the test's own, with Ficha Dev's own data
    /// folder and its scratch runs' in `Scratch/`.
    let group = URL.temporaryDirectory.appending(
        path: "FichaStartingOverTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    /// The app's own preferences' domain, as its bundle ID names it, one of
    /// the test's own.
    let appDomain = "com.lucastkacz.ficha.dev.tests-\(UUID().uuidString)"
    let scratch: ScratchName
    let otherScratch: ScratchName

    init() throws {
        scratch = try #require(ScratchName("try"))
        otherScratch = try #require(ScratchName("agent-304"))
    }

    deinit {
        try? FileManager.default.removeItem(at: group)
        for domain in [appDomain, scratchDomain, otherScratchDomain] {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
    }

    var scratchDomain: String { StartingOver.preferencesDomain(of: scratch, in: appDomain) }
    var otherScratchDomain: String { StartingOver.preferencesDomain(of: otherScratch, in: appDomain) }
    var ownFolder: URL { group.appending(path: "Ficha Dev", directoryHint: .isDirectory) }
    var scratchFolder: URL { group.appending(path: "Scratch/try", directoryHint: .isDirectory) }
    var otherScratchFolder: URL { group.appending(path: "Scratch/agent-304", directoryHint: .isDirectory) }
    /// Where Debug's second device keeps the run's cards, and the other
    /// run's.
    var secondDeviceFolder: URL { group.appending(path: "Scratch/try-second-device", directoryHint: .isDirectory) }
    var otherSecondDeviceFolder: URL {
        group.appending(path: "Scratch/agent-304-second-device", directoryHint: .isDirectory)
    }

    /// Writes a file at `path` inside `folder`, with the folders it's in.
    func write(_ path: String, in folder: URL) throws {
        let file = folder.appending(path: path)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("cards".utf8).write(to: file)
    }

    /// Whether `error` is the refusal of a folder that's a link.
    static func isLinkRefusal(_ error: StartingOverError) -> Bool {
        if case .linkedFolder = error { true } else { false }
    }

    /// Whether `error` is the refusal of a folder that isn't the run's.
    static func isNotTheRunsFolder(_ error: StartingOverError) -> Bool {
        if case .notTheScratchFolder = error { true } else { false }
    }

    /// Stores a setting in the preferences' domain `domain`.
    func storeSetting(in domain: String) throws {
        let defaults = try #require(UserDefaults(suiteName: domain))
        defaults.set(3, forKey: "CardsPerAppearance")
    }

    /// The setting stored in `domain`, if any.
    func setting(in domain: String) throws -> Any? {
        try #require(UserDefaults(suiteName: domain)).object(forKey: "CardsPerAppearance")
    }

    /// Ficha Dev's own cards and settings, and another scratch run's, with
    /// the run `try`'s, and each run's second device's cards, all of them in
    /// the test's group.
    func fillTheGroup() throws {
        for folder in [ownFolder, scratchFolder, otherScratchFolder, secondDeviceFolder, otherSecondDeviceFolder] {
            try write("Ficha.sqlite", in: folder)
            try write("Images/a.png", in: folder)
            try write("Backups/2026-12-03.sqlite", in: folder)
        }
        for domain in [appDomain, scratchDomain, otherScratchDomain] {
            try storeSetting(in: domain)
        }
    }

    @Test(
        """
        starting a scratch run over empties its folder, its second device's and its preferences, and leaves Ficha \
        Dev's own and another run's
        """,
        .bug(id: 646))
    func startingOverEmptiesTheScratchRunAlone() throws {
        try fillTheGroup()

        try StartingOver.startOver(scratch, dataFolder: scratchFolder, appDomain: appDomain)

        for folder in [scratchFolder, secondDeviceFolder] {
            let left = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            #expect(left.isEmpty)
        }
        #expect(try setting(in: scratchDomain) == nil)
        for folder in [ownFolder, otherScratchFolder, otherSecondDeviceFolder] {
            for path in ["Ficha.sqlite", "Images/a.png", "Backups/2026-12-03.sqlite"] {
                #expect(FileManager.default.fileExists(atPath: folder.appending(path: path).path))
            }
        }
        #expect(try setting(in: appDomain) != nil)
        #expect(try setting(in: otherScratchDomain) != nil)
    }

    @Test("a scratch run keeps its settings in its own preferences, and a plain launch in the app's", .bug(id: 646))
    func aScratchRunHasPreferencesOfItsOwn() {
        #expect(StartingOver.preferencesDomain(for: scratch, in: appDomain) == scratchDomain)
        #expect(StartingOver.preferencesDomain(for: nil, in: appDomain) == nil)
    }

    // A deletion path: the real Ficha and a plain Ficha Dev name no scratch
    // run, and their data folder is their own cards'.
    @Test("without a scratch run, starting over refuses, and removes nothing", .bug(id: 646))
    func startingOverRefusesWithoutAScratchRun() throws {
        try fillTheGroup()

        #expect(throws: StartingOverError.self) {
            try StartingOver.startOver(nil, dataFolder: ownFolder, appDomain: appDomain)
        }

        #expect(FileManager.default.fileExists(atPath: ownFolder.appending(path: "Ficha.sqlite").path))
        #expect(try setting(in: appDomain) != nil)
    }

    // The run's folder or an item in it that can't be removed, as when its
    // permissions refuse or it's locked: the start-over stops, saying so, and
    // leaves the run's preferences, so a new try starts the whole run over.
    // An open file, such as a database Ficha Dev holds, is removed all the
    // same on macOS.
    @Test(
        "starting over stops on what it can't remove, and leaves the run's preferences",
        .bug(id: 646),
        arguments: ["Images", ""])
    func startingOverStopsOnWhatItCantRemove(lockedPath: String) throws {
        try fillTheGroup()
        let locked = lockedPath.isEmpty ? scratchFolder : scratchFolder.appending(path: lockedPath)
        // The run's folder can't be listed, or the item's folder can't lose
        // what it holds.
        let permissions = lockedPath.isEmpty ? 0o000 : 0o555
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: locked.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
        }

        #expect(throws: StartingOverError.self) {
            try StartingOver.startOver(scratch, dataFolder: scratchFolder, appDomain: appDomain)
        }

        #expect(try setting(in: scratchDomain) != nil)
    }

    // Its deletion path: a data folder that isn't the run's, such as Ficha
    // Dev's own or another run's, is refused before anything goes.
    @Test(
        "starting over refuses a folder that isn't the scratch run's, and removes nothing",
        .bug(id: 646),
        arguments: ["Ficha Dev", "Scratch/agent-304", "Scratch", "Other/try"])
    func startingOverRefusesAnotherFolder(path: String) throws {
        try fillTheGroup()
        let folder = group.appending(path: path, directoryHint: .isDirectory)

        let error = try #require(throws: StartingOverError.self) {
            try StartingOver.startOver(scratch, dataFolder: folder, appDomain: appDomain)
        }

        #expect(Self.isNotTheRunsFolder(error))

        for folder in [ownFolder, scratchFolder, otherScratchFolder] {
            #expect(FileManager.default.fileExists(atPath: folder.appending(path: "Ficha.sqlite").path))
        }
        #expect(try setting(in: scratchDomain) != nil)
    }

    // A deletion path: the run's folder, or its second device's, as a link
    // to Ficha Dev's own folder, which the emptying would follow.
    @Test(
        "starting over refuses the run's folder or its second device's as a link, and removes nothing",
        .bug(id: 646),
        arguments: ["Scratch/try", "Scratch/try-second-device"])
    func startingOverRefusesALink(linkPath: String) throws {
        try fillTheGroup()
        let link = group.appending(path: linkPath, directoryHint: .isDirectory)
        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: ownFolder)

        let error = try #require(throws: StartingOverError.self) {
            try StartingOver.startOver(scratch, dataFolder: scratchFolder, appDomain: appDomain)
        }

        #expect(Self.isLinkRefusal(error))
        for path in ["Ficha.sqlite", "Images/a.png", "Backups/2026-12-03.sqlite"] {
            #expect(FileManager.default.fileExists(atPath: ownFolder.appending(path: path).path))
        }
        #expect(try setting(in: scratchDomain) != nil)
    }

    @Test("starting over a scratch run that never ran leaves an empty folder", .bug(id: 646))
    func startingOverANewRun() throws {
        try StartingOver.startOver(scratch, dataFolder: scratchFolder, appDomain: appDomain)

        let left = (try? FileManager.default.contentsOfDirectory(atPath: scratchFolder.path)) ?? []
        #expect(left.isEmpty)
    }

    @Test("only the launch argument --start-over asks to start over", .bug(id: 646))
    func theLaunchArgumentAsks() {
        #expect(StartingOver.isAsked(by: ["/Applications/Ficha Dev.app/Contents/MacOS/Ficha Dev", "--start-over"]))
        #expect(!StartingOver.isAsked(by: ["/Applications/Ficha Dev.app/Contents/MacOS/Ficha Dev"]))
        #expect(!StartingOver.isAsked(by: ["Ficha Dev", "--delete-scratch-zones"]))
    }
}
