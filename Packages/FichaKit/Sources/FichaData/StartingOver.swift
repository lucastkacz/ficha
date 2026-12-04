import Foundation

/// Ficha Dev's scratch run started over, as `make try` asks it, so a build is
/// tried as someone new finds the real Ficha (ADR 0053, #646): no cards,
/// since the run's data folder is emptied, and a new install's settings,
/// since its preferences, a domain of its own apart from Ficha Dev's, are
/// removed. Its zones in iCloud are deleted apart, by Ficha Dev's
/// `--delete-scratch-zones`, before it opens. Ficha Dev's own cards and
/// preferences, and every other scratch run's, stay as they were.
public enum StartingOver {
    /// The launch argument that asks Ficha Dev to start its scratch run over
    /// as it opens.
    public static let argument = "--start-over"

    /// Whether `arguments`, the process's, with its path first, ask for it.
    public static func isAsked(by arguments: [String]) -> Bool {
        arguments.dropFirst().contains(argument)
    }

    /// The preferences' domain of the scratch run `scratch` of the app whose
    /// own domain is `appDomain`, its bundle ID: a domain of its own, so the
    /// run starts at a new install's settings and leaves the app's alone.
    public static func preferencesDomain(of scratch: ScratchName, in appDomain: String) -> String {
        "\(appDomain).scratch.\(scratch.rawValue)"
    }

    /// The preferences' domain a launch keeps its settings in: the scratch
    /// run's own when `scratch` names one, or nil for the app's own, its
    /// standard defaults.
    public static func preferencesDomain(for scratch: ScratchName?, in appDomain: String) -> String? {
        scratch.map { preferencesDomain(of: $0, in: appDomain) }
    }

    /// Starts the scratch run `scratch` over: empties `dataFolder`, its data
    /// folder, `Scratch/<name>/` in the app's group, and its second device's,
    /// `Scratch/<name>-second-device/`, then removes its preferences' domain,
    /// `preferencesDomain(of:in:)` of `appDomain`. It refuses without a
    /// scratch run, as in the real Ficha or a plain Ficha Dev, a folder that
    /// isn't that run's, and either folder as a link, so it never reaches the
    /// app's own cards; a folder it can't list or an item it can't remove
    /// stops it, the preferences left as they were.
    public static func startOver(
        _ scratch: ScratchName?, dataFolder: URL, appDomain: String
    ) throws(StartingOverError) {
        guard let scratch else {
            throw .noScratchRun
        }
        let folder = dataFolder.standardizedFileURL
        guard folder.lastPathComponent == scratch.rawValue,
            folder.deletingLastPathComponent().lastPathComponent == "Scratch"
        else {
            throw .notTheScratchFolder(dataFolder, scratch)
        }
        let folders = [folder, SecondDeviceFolder.beside(folder)]
        // A link would take the emptying into the folder it points at, such
        // as Ficha Dev's own, so both are checked before either is emptied.
        for runFolder in folders where isSymbolicLink(runFolder) {
            throw .linkedFolder(runFolder)
        }
        for runFolder in folders {
            try empty(runFolder)
        }
        UserDefaults.standard.removePersistentDomain(forName: preferencesDomain(of: scratch, in: appDomain))
    }

    /// Whether `item` is a symbolic link itself, which `attributesOfItem`
    /// reads without following it; false when there's nothing there.
    private static func isSymbolicLink(_ item: URL) -> Bool {
        let type = try? FileManager.default.attributesOfItem(atPath: item.path)[.type] as? FileAttributeType
        return type == .typeSymbolicLink
    }

    /// Removes everything in `folder`, which stays, or nothing when there's
    /// no folder yet, as for a run that never ran, whose engine makes it.
    private static func empty(_ folder: URL) throws(StartingOverError) {
        let items: [URL]
        do {
            items = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        } catch CocoaError.fileReadNoSuchFile {
            items = []
        } catch {
            throw .couldNotRemove(folder, error.localizedDescription)
        }
        for item in items {
            do {
                try FileManager.default.removeItem(at: item)
            } catch {
                throw .couldNotRemove(item, error.localizedDescription)
            }
        }
    }
}

/// Why a scratch run couldn't start over.
public enum StartingOverError: Error, LocalizedError {
    /// No scratch run is named, so there's nothing to start over.
    case noScratchRun
    /// The data folder given isn't the scratch run's, `Scratch/<name>/`:
    /// the app's data folder and `FICHA_DEV_SCRATCH` disagree.
    case notTheScratchFolder(URL, ScratchName)
    /// The run's folder, or its second device's, is a link to another
    /// folder, whose content emptying it would remove.
    case linkedFolder(URL)
    /// The run's folder, or its second device's, couldn't be listed, or an
    /// item in it couldn't be removed, for this reason.
    case couldNotRemove(URL, String)

    public var errorDescription: String? {
        switch self {
        case .noScratchRun:
            "Only a scratch run of Ficha Dev starts over, the one FICHA_DEV_SCRATCH names: run make try, which opens "
                + "Ficha Dev with FICHA_DEV_SCRATCH=try and \(StartingOver.argument)."
        case .notTheScratchFolder(let folder, let scratch):
            "\(folder.path) isn't the folder of the scratch run \(scratch.rawValue), Scratch/\(scratch.rawValue)/ in "
                + "Ficha Dev's App Group's folder, so nothing was removed: Ficha Dev's data folder and "
                + "FICHA_DEV_SCRATCH disagree, a bug. Report it with this message."
        case .linkedFolder(let link):
            "\(link.path) is a link to another folder, so nothing was removed: move the link itself to the Trash, "
                + "not what it points at, and run make try again."
        case .couldNotRemove(let item, let reason):
            "Starting the scratch run over stopped at \(item.path): \(reason). In Finder's Get Info for it and for "
                + "the folder it's in, give yourself Read & Write under Sharing & Permissions and uncheck Locked, and "
                + "run make try again."
        }
    }
}
