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

    /// Writes a file at `path` inside `folder`, with the folders it's in.
    func write(_ path: String, in folder: URL) throws {
        let file = folder.appending(path: path)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("cards".utf8).write(to: file)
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
    /// the run `try`'s, all of them in the test's group.
    func fillTheGroup() throws {
        for folder in [ownFolder, scratchFolder, otherScratchFolder] {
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
        starting a scratch run over empties its folder and its preferences, and leaves Ficha Dev's own and another \
        run's
        """,
        .bug(id: 646))
    func startingOverEmptiesTheScratchRunAlone() throws {
        try fillTheGroup()

        try StartingOver.startOver(scratch, dataFolder: scratchFolder, appDomain: appDomain)

        let left = (try? FileManager.default.contentsOfDirectory(atPath: scratchFolder.path)) ?? []
        #expect(left.isEmpty)
        #expect(try setting(in: scratchDomain) == nil)
        for folder in [ownFolder, otherScratchFolder] {
            for path in ["Ficha.sqlite", "Images/a.png", "Backups/2026-12-03.sqlite"] {
                #expect(FileManager.default.fileExists(atPath: folder.appending(path: path).path))
            }
        }
        #expect(try setting(in: appDomain) != nil)
        #expect(try setting(in: otherScratchDomain) != nil)
    }

    @Test("a scratch run's preferences are a domain of their own, apart from the app's", .bug(id: 646))
    func aScratchRunHasPreferencesOfItsOwn() {
        #expect(scratchDomain != appDomain)
        #expect(scratchDomain != otherScratchDomain)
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

        #expect(throws: StartingOverError.self) {
            try StartingOver.startOver(scratch, dataFolder: folder, appDomain: appDomain)
        }

        for folder in [ownFolder, scratchFolder, otherScratchFolder] {
            #expect(FileManager.default.fileExists(atPath: folder.appending(path: "Ficha.sqlite").path))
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

    @Test(
        """
        a scratch run started over shows the Welcome page as it opens, with the question, as the real Ficha's first \
        launch does, then the Cards window; a plain Ficha Dev doesn't
        """,
        .bug(id: 646))
    func aStartedOverRunShowsTheWelcomePage() {
        let startedOver = AppOpening(
            appMayStartAtLogin: false, isSetUp: false, startsAtLogin: false, launch: .byHand, startedOver: true)
        let plain = AppOpening(appMayStartAtLogin: false, isSetUp: false, startsAtLogin: false, launch: .byHand)

        #expect(startedOver.showsWelcomePage)
        #expect(startedOver.asks)
        #expect(startedOver.opensCardsWindow)
        #expect(!plain.showsWelcomePage)
        #expect(!plain.opensCardsWindow)
    }

    @Test("once a started-over run's Welcome page is answered, it shows no more", .bug(id: 646))
    func anAnswerEndsIt() {
        var opening = AppOpening(
            appMayStartAtLogin: false, isSetUp: false, startsAtLogin: false, launch: .byHand, startedOver: true)

        opening.answer(.openAtLogin)

        #expect(!opening.showsWelcomePage)
    }
}
