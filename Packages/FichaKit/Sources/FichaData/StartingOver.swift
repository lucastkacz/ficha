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
    /// folder, `Scratch/<name>/` in the app's group, then removes its
    /// preferences' domain, `preferencesDomain(of:in:)` of `appDomain`. It
    /// refuses without a scratch run, as in the real Ficha or a plain Ficha
    /// Dev, and a folder that isn't that run's, so it never reaches the
    /// app's own cards; an item it can't remove stops it, the preferences
    /// left as they were.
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
        let items: [URL]
        do {
            items = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        } catch CocoaError.fileReadNoSuchFile {
            // A run that never ran has no folder yet, which its engine makes.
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
        UserDefaults.standard.removePersistentDomain(forName: preferencesDomain(of: scratch, in: appDomain))
    }
}

/// Why a scratch run couldn't start over.
public enum StartingOverError: Error, LocalizedError {
    /// No scratch run is named, so there's nothing to start over.
    case noScratchRun
    /// The data folder given isn't the scratch run's, `Scratch/<name>/`.
    case notTheScratchFolder(URL, ScratchName)
    /// An item in the scratch run's folder couldn't be removed, for this
    /// reason.
    case couldNotRemove(URL, String)

    public var errorDescription: String? {
        switch self {
        case .noScratchRun:
            "Only a scratch run of Ficha Dev starts over, the one FICHA_DEV_SCRATCH names: run make try, which opens "
                + "Ficha Dev with FICHA_DEV_SCRATCH=try and \(StartingOver.argument)."
        case .notTheScratchFolder(let folder, let scratch):
            "\(folder.path) isn't the folder of the scratch run \(scratch.rawValue), Scratch/\(scratch.rawValue)/ in "
                + "Ficha Dev's App Group's folder, so nothing was removed: start over only with FICHA_DEV_SCRATCH set."
        case .couldNotRemove(let item, let reason):
            "Couldn't remove \(item.path) to start the scratch run over: \(reason). Quit Ficha Dev and its ficha, "
                + "and run make try again."
        }
    }
}
