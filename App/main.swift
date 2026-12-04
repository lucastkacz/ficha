import AppKit
import FichaData
import FichaICloud
import Foundation

// Ficha's entry point: the app, or, run with `--delete-scratch-zones`, the
// deletion of the zones an agent's scratch run of Ficha Dev synced in, which
// shows no window and takes neither the pointer nor the keyboard
// (docs/development.md, "Agents' runs of Ficha Dev's `ficha`"). Opened with
// `--start-over`, as `make try` opens it, Ficha Dev starts its scratch run
// over before the app opens (docs/development.md, "Try a build in Ficha Dev").
if CommandLine.arguments.dropFirst().first == ScratchZonesDeletion.argument {
    ScratchZonesDeletion.run()
} else {
    if StartingOver.isAsked(by: CommandLine.arguments) {
        ScratchStartOver.run()
    }
    FichaApp.main()
}

/// Starts the scratch run `FICHA_DEV_SCRATCH` names over, as `StartingOver`
/// says, before the app opens, so the app then opens it as someone new finds
/// the real Ficha, with the Welcome page. It refuses in the real Ficha and
/// without a scratch run's name, so Ficha Dev's own cards are never reached,
/// and quits saying why before anything opens. Its messages are an agent's,
/// in English and verbatim, as `ScratchZonesDeletion`'s are.
enum ScratchStartOver {
    /// Whether this launch started the scratch run over, which the app's
    /// opening reads to show the Welcome page.
    private(set) static var happened = false

    static func run() {
        let scratchName: ScratchName?
        do {
            scratchName = try AppVariant.current.scratchName
        } catch {
            stop(error.localizedDescription)
        }
        guard let name = scratchName else {
            stop(
                """
                Only a scratch run of Ficha Dev starts over, the one FICHA_DEV_SCRATCH names: run make try, which \
                opens Ficha Dev with FICHA_DEV_SCRATCH=try and \(StartingOver.argument).
                """)
        }
        do {
            try StartingOver.startOver(
                name, dataFolder: try AppVariant.current.dataFolder, appDomain: AppVariant.current.bundleIdentifier)
        } catch {
            stop(error.localizedDescription)
        }
        happened = true
    }

    /// Says why it can't, on standard error and in an alert, since `make try`
    /// opens the app through `open`, which shows neither its output nor its
    /// exit, and exits.
    private static func stop(_ message: String) -> Never {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        let alert = NSAlert()
        alert.messageText = "Ficha Dev couldn't start the scratch run over"
        alert.informativeText = message
        alert.alertStyle = .critical
        NSApplication.shared.activate()
        alert.runModal()
        exit(1)
    }
}

/// Deletes from iCloud the zones of the scratch run `FICHA_DEV_SCRATCH` names,
/// without starting the app, prints their names and exits: from Ficha Dev's
/// own process, which holds iCloud's entitlements, where the CLI's doesn't.
/// It refuses in the real Ficha, without a scratch run's name, and in a build
/// not signed for iCloud, which CloudKit would stop. Its messages are an
/// agent's, in English and verbatim, as Ficha Dev's debug tools' are (ADR
/// 0009).
enum ScratchZonesDeletion {
    /// The argument that asks for it.
    static let argument = "--delete-scratch-zones"

    static func run() -> Never {
        let scratchName: ScratchName?
        do {
            scratchName = try AppVariant.current.scratchName
        } catch {
            stop(error.localizedDescription)
        }
        guard let name = scratchName else {
            stop(
                """
                Only Ficha Dev deletes a scratch run's zones, those FICHA_DEV_SCRATCH names: run \
                FICHA_DEV_SCRATCH=<name> "<Ficha Dev.app>/Contents/MacOS/Ficha Dev" \(argument).
                """)
        }
        guard AppVariant.isSignedForICloud else {
            stop(
                """
                This Ficha Dev isn't signed for iCloud, so it can't reach the scratch run's zones: build it with \
                make build, with your team's ID in iPhone/Local.xcconfig, as docs/development.md says.
                """)
        }
        Task {
            do {
                let deleted = try await ScratchZones.delete(ofScratch: name)
                print(
                    deleted.isEmpty
                        ? "iCloud holds no zone of the scratch run \(name.rawValue)."
                        : "Deleted from iCloud: \(deleted.joined(separator: ", ")).")
                exit(0)
            } catch {
                stop(error.localizedDescription)
            }
        }
        dispatchMain()
    }

    /// Says why it can't, and exits.
    private static func stop(_ message: String) -> Never {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        exit(1)
    }
}
