import Foundation

/// Where Ficha Dev's Debug second device keeps its cards: a folder of its own
/// beside the data folder, named after it, so a scratch run's second device
/// is a scratch folder too, which `FICHA_DEV_SCRATCH` reaches, and starts
/// over with its run (`StartingOver`).
public enum SecondDeviceFolder {
    /// The second device's folder beside `dataFolder`: `<name>-second-device`.
    public static func beside(_ dataFolder: URL) -> URL {
        dataFolder.deletingLastPathComponent()
            .appending(path: "\(dataFolder.lastPathComponent)-second-device", directoryHint: .isDirectory)
    }
}
