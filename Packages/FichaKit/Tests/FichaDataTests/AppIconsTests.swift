import Foundation
import Testing

/// Tests that the app icons' Icon Composer documents, Ficha's and Ficha
/// Dev's, hold the drawings ADR 0051 chose (#596): each layer a PNG of
/// 1024 × 1024 that `scripts/icons/build.js` renders from its SVG source in
/// `scripts/icons/layers/`, with its own light and no glass, and Ficha Dev's
/// with the DEV band on top. Each `icon.json` is the one list of the layers
/// its document holds, so the tests read it, and read each PNG's size from
/// its header, from the repo this file is in.
struct AppIconsTests {
    @Test(
        "every layer an app icon document names is a 1024 × 1024 PNG in its Assets, with its source in scripts/icons/layers and no glass, and its Assets hold nothing else",
        .bug(id: 596), arguments: AppIconDocument.paths)
    func everyLayerIsAPNGWithItsSource(documentPath: String) throws {
        let document = try AppIconDocument.read(at: documentPath)
        let assets = StringCatalog.repo.appending(path: "\(documentPath)/Assets")
        #expect(
            !document.layers.isEmpty,
            """
            \(documentPath)/icon.json names no layers: give it the layers #596 lists, run \
            node scripts/icons/build.js, and run the test again.
            """)

        for layer in document.layers {
            let name = layer.imageName
            let source = "scripts/icons/layers/\((name as NSString).deletingPathExtension).svg"
            #expect(
                name.hasSuffix(".png"),
                """
                \(documentPath)/icon.json names \(name), and each layer is a PNG that scripts/icons/build.js renders \
                from its SVG source (#596): name it <name>.png, run node scripts/icons/build.js, and run the test again.
                """)
            let sourceFile = StringCatalog.repo.appending(path: source)
            #expect(
                FileManager.default.fileExists(atPath: sourceFile.path(percentEncoded: false)),
                """
                \(documentPath)'s layer \(name) has no source at \(source) (#596): add the SVG it is drawn from there, \
                run node scripts/icons/build.js, and run the test again.
                """)
            #expect(
                layer.glass == false,
                """
                \(documentPath)'s layer \(name) is glass, and the icons' layers have their own light, with no glass \
                (ADR 0051): set its "glass" to false in icon.json, and run the test again.
                """)

            let file = assets.appending(path: name)
            guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else {
                Issue.record(
                    """
                    \(documentPath)/Assets has no \(name), which its icon.json names: run \
                    node scripts/icons/build.js, and run the test again.
                    """)
                continue
            }
            let bytes = try AppIconDocument.bytes(at: file)
            guard let header = PNGHeader(bytes) else {
                Issue.record(
                    """
                    \(documentPath)/Assets/\(name) is not a PNG, and each layer is one that scripts/icons/build.js \
                    renders from its SVG source (#596): run node scripts/icons/build.js, and run the test again.
                    """)
                continue
            }
            #expect(
                header.width == 1024 && header.height == 1024,
                """
                \(documentPath)/Assets/\(name) is \(header.width) × \(header.height), and each layer is 1024 × 1024 \
                (#596): run node scripts/icons/build.js, and run the test again.
                """)
        }

        let held = try AppIconDocument.fileNames(in: assets)
        let others = Set(held).subtracting(document.layers.map { $0.imageName }).sorted()
        #expect(
            others.isEmpty,
            """
            \(documentPath)/Assets holds \(others.joined(separator: ", ")), which its icon.json doesn't name (#596): \
            delete them, and run the test again.
            """)
    }

    @Test("Ficha Dev's app icon has the DEV band as its top layer, and Ficha's has none", .bug(id: 596))
    func onlyFichaDevHasTheBand() throws {
        let dev = try AppIconDocument.read(at: "App/AppIcon-Dev.icon")
        let ficha = try AppIconDocument.read(at: "App/AppIcon.icon")
        let top = try #require(
            dev.layers.first,
            """
            App/AppIcon-Dev.icon/icon.json names no layers, and Ficha Dev's icon is Ficha's in amber with the DEV band \
            on top (#596): give it the layers #596 lists, run node scripts/icons/build.js, and run the test again.
            """
        ).imageName
        let fichaNames = ficha.layers.map { $0.imageName }
        let fichaBand = StringCatalog.repo.appending(path: "App/AppIcon.icon/Assets/dev-band.png")

        #expect(
            top == "dev-band.png",
            """
            App/AppIcon-Dev.icon's top layer, the first its icon.json lists, is \(top), and Ficha Dev's icon is \
            Ficha's in amber with the DEV band on top (#596): list dev-band.png first, run \
            node scripts/icons/build.js, and run the test again.
            """)
        #expect(
            !fichaNames.contains("dev-band.png"),
            """
            App/AppIcon.icon's icon.json names dev-band.png, and only Ficha Dev's icon has the DEV band (#596): take \
            it out, and run the test again.
            """)
        #expect(
            !FileManager.default.fileExists(atPath: fichaBand.path(percentEncoded: false)),
            """
            App/AppIcon.icon/Assets holds dev-band.png, and only Ficha Dev's icon has the DEV band (#596): delete it, \
            and run the test again.
            """)
    }
}

/// The parts of an Icon Composer document's `icon.json` the tests read: its
/// groups' layers, top first, each by its image's file name in the
/// document's `Assets` and whether it is glass.
struct AppIconDocument: Decodable {
    /// The app icons' documents, from the repo's folder, as `project.yml`
    /// names them: Ficha's and Ficha Dev's.
    static let paths = ["App/AppIcon.icon", "App/AppIcon-Dev.icon"]

    let groups: [Group]

    /// Every layer in the document, top first, as `icon.json` lists them.
    var layers: [Layer] { groups.flatMap { $0.layers } }

    struct Group: Decodable {
        let layers: [Layer]
    }

    struct Layer: Decodable {
        let imageName: String
        let glass: Bool?

        enum CodingKeys: String, CodingKey {
            case imageName = "image-name"
            case glass
        }
    }

    /// The document at `path`, from the repo's folder.
    static func read(at path: String) throws -> AppIconDocument {
        let file = StringCatalog.repo.appending(path: "\(path)/icon.json")
        do {
            return try JSONDecoder().decode(AppIconDocument.self, from: bytes(at: file))
        } catch let error as UnreadableFile {
            throw error
        } catch {
            throw UnreadableFile(
                path: file.path(percentEncoded: false), reason: "its groups' layers don't decode: \(error)")
        }
    }

    /// The bytes of the file at `file`, or an error that names it.
    static func bytes(at file: URL) throws -> Data {
        do {
            return try Data(contentsOf: file)
        } catch {
            throw UnreadableFile(path: file.path(percentEncoded: false), reason: "\(error)")
        }
    }

    /// The names of the files in `folder`, but its hidden ones, such as
    /// Finder's `.DS_Store`, or an error that names it.
    static func fileNames(in folder: URL) throws -> [String] {
        do {
            return try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
            ).map { $0.lastPathComponent }
        } catch {
            throw UnreadableFile(path: folder.path(percentEncoded: false), reason: "\(error)")
        }
    }

    /// A file a test couldn't read, by its path.
    struct UnreadableFile: Error, CustomStringConvertible {
        let path: String
        let reason: String

        var description: String { "Couldn't read \(path): \(reason)" }
    }
}

/// A PNG's width and height, from its signature and its IHDR chunk, the first
/// a PNG holds, as the PNG specification lays them out.
struct PNGHeader {
    let width: Int
    let height: Int

    /// The header of `data`, or nil when it isn't a PNG's.
    init?(_ data: Data) {
        let bytes = [UInt8](data)
        let signature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        guard bytes.count >= 24, Array(bytes[0..<8]) == signature, Array(bytes[12..<16]) == Array("IHDR".utf8)
        else {
            return nil
        }
        width = bytes[16..<20].reduce(0) { ($0 << 8) | Int($1) }
        height = bytes[20..<24].reduce(0) { ($0 << 8) | Int($1) }
    }
}
