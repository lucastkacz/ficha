import FichaCore
import Foundation
import ImageIO
import Testing

// For a deck's file's cards and images, which only the tests read whole, and
// `Engine.edit(_:with:deck:bothWays:)`, an edit with a card's whole content.
@testable import FichaData

/// Tests on Ficha's decks' second edition (ADR 0054, #644): eight decks in
/// three folders, each a `.ficha` in the repo's `App/FichaDecks/`, a picture
/// card's question on its front and a back with formatting, every photo 4:3,
/// and a deck of the first edition the user added left as it is. They start
/// at 9 in the morning in Buenos Aires, with an engine in memory. Each fails
/// while a file it reads isn't in the repo.
final class FichaDecksSecondEditionTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler
    /// A folder of the test's own, for the files it writes.
    let folder = URL.temporaryDirectory.appending(
        path: "FichaDecksSecondEditionTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test(
        "App/FichaDecks holds the eight decks' files, each read with no line left out, with its emoji and its description, and FichaDeck lists them by folder: Flores, Arte argentino, Palabras",
        .bug(id: 644))
    func eightDecksByFolder() async throws {
        let decks = RepoText.repo.appending(path: "App/FichaDecks", directoryHint: .isDirectory)
        let names = try FileManager.default.contentsOfDirectory(atPath: decks.path(percentEncoded: false))
            .filter { $0.hasSuffix(".ficha") }.sorted()
        var leftOut: [String] = []
        var undescribed: [FichaDeck] = []
        for deck in FichaDeck.allCases {
            let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
            leftOut += file.file.leftOut.map { "\(deck.fileName): \($0)" }
            if file.emoji == nil || (file.description ?? "").isEmpty {
                undescribed.append(deck)
            }
        }

        #expect(names == FichaDeck.allCases.map { "\($0.fileName).ficha" }.sorted())
        #expect(leftOut == [])
        #expect(undescribed == [])
        #expect(
            FichaDeck.allCases.map { "\($0.folder) › \($0.shownName)" } == [
                "Flores › Flores de Argentina", "Flores › Flores de florería", "Flores › Flores del mundo",
                "Arte argentino › Pinturas", "Arte argentino › Esculturas",
                "Palabras › Palabras lindas", "Palabras › Lunfardo", "Palabras › Originarias",
            ])
    }

    // The user has no folder yet: a deck of their own, Lenguaje, with a card.
    @Test(
        "each of Ficha's decks' cards name its whole name with its folder, so adding it brings it into its folder, made when the user has none by that name, and its tile and its head show its name past the folder",
        .bug(id: 644), arguments: FichaDeck.allCases)
    func eachDeckComesIntoItsFolder(deck: FichaDeck) async throws {
        try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
        let foldersBefore = try engine.decks().compactMap(\.folder)
        let preview = FichaDeckPreview(file)

        try engine.addFichaDeck(file)
        let added = try #require(try engine.decks().first { $0.name == deck.name })

        #expect(deck.name == "\(deck.folder)::\(deck.shownName)")
        #expect(file.preview.cards.allSatisfy { $0.deck == deck.name })
        #expect(foldersBefore == [])
        #expect(added.folder == deck.folder)
        #expect(added.titleInFolder == deck.shownName)
        #expect(preview.title == [file.emoji, deck.shownName].compactMap(\.self).joined(separator: " "))
    }

    @Test("Flores de Argentina holds 30 cards, and its first is the ceibo, Erythrina crista-galli", .bug(id: 644))
    func theCeiboComesFirst() async throws {
        let file = try await engine.readFichaDeck(
            .floresDeArgentina, at: try fichaDeckFileInTheRepo(of: .floresDeArgentina))
        let first = try #require(file.preview.cards.first?.content)

        #expect(file.cardCount == 30)
        #expect(first.back.components(separatedBy: "\n").prefix(2) == ["Ceibo", "Erythrina crista-galli"])
    }

    // A picture card's back: its name, in bold at Title; a flower's scientific
    // name, in italics, in green; what goes with it at Body; and its credit,
    // in Small italics, gray. A word card's front: the word, in Serif at
    // Title; its back what it means, then where it comes from in italics.
    @Test(
        "every card with a picture has its deck's question as its front's text, in Small and gray, and a back in ADR 0054's order, with its formatting, and every word card its word in Serif at Title and where it comes from in italics",
        .bug(id: 644), arguments: FichaDeck.allCases)
    func everyCardHasItsQuestionAndItsFormattedBack(deck: FichaDeck) async throws {
        let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
        let cards = file.preview.cards.map(\.content)
        let isFlower = [FichaDeck.floresDeArgentina, .floresDeFloreria, .floresDelMundo].contains(deck)
        let question: String? =
            switch deck {
            case .floresDeArgentina, .floresDeFloreria, .floresDelMundo: "¿Qué flor es?"
            case .pinturas: "¿Qué cuadro es?"
            case .esculturas: "¿Qué escultura es?"
            case .palabrasLindas, .lunfardo, .originarias: nil
            }
        var wrong: [String] = []

        for card in cards {
            let front = lineMarks(card.frontHTML)
            let back = lineMarks(card.backHTML)
            let backReads = card.backHTML.map { Formatting(html: $0).plainText } == card.back
            if let question {
                let frontIsQuestion =
                    card.front == question && card.frontImage != nil && front.count == 1
                    && front.first.map { $0.size == .small && isGray($0.color) && !$0.isBold } == true
                let backIsInOrder =
                    back.count == 4 && back[0].isBold && back[0].size == .title
                    && (!isFlower || (back[1].isItalic && isGreen(back[1].color)))
                    && back[back.count - 1].isItalic && back[back.count - 1].size == .small
                    && isGray(back[back.count - 1].color)
                if !frontIsQuestion || !backIsInOrder || !backReads {
                    wrong.append(card.back.components(separatedBy: "\n").first ?? card.back)
                }
            } else {
                let frontIsWord =
                    front.count == 1 && front.first.map { $0.font == .serif && $0.size == .title } == true
                let backIsInOrder = back.count == 2 && !back[0].isItalic && back[1].isItalic
                if !frontIsWord || !backIsInOrder || !backReads {
                    wrong.append(card.front)
                }
            }
        }

        #expect(cards.count == fichaDeckSizes[deck])
        #expect(wrong == [])
    }

    @Test(
        "every image of the decks of flowers, Pinturas and Esculturas is 4:3, within a hundredth, at most 1200 px wide, with no location in its metadata",
        .bug(id: 644))
    func everyImageIsFourByThree() async throws {
        var wrong: [String] = []
        var count = 0
        for deck in FichaDeck.allCases where fichaDeckPictures[deck] != 0 {
            let file = try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck))
            for (name, image) in file.preview.images {
                count += 1
                let properties =
                    CGImageSourceCreateWithData(image.data as CFData, nil)
                    .flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) } as? [CFString: Any] ?? [:]
                let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
                let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
                let isFourByThree = height > 0 && abs(Double(width) / Double(height) - 4.0 / 3.0) <= 0.01
                if !isFourByThree || width > 1200 || properties[kCGImagePropertyGPSDictionary] != nil {
                    wrong.append("\(deck.fileName) \(name.rawValue): \(width)×\(height)")
                }
            }
        }

        #expect(count == fichaDeckPictures.values.reduce(0, +))
        #expect(wrong == [])
    }

    // The user added Arte argentino, the first edition of Pinturas, with its
    // paintings alone on their fronts and their backs as plain text, and
    // reviewed its first card.
    @Test(
        "a user who added a deck of the first edition keeps it as it is, and the second edition's deck is offered as not added, and comes in whole beside it",
        .bug(id: 644))
    func aFirstEditionDeckStaysAsItIs() async throws {
        let shipped = try fichaDeckFileInTheRepo(of: .pinturas)
        try await engine.addDeck(at: try await firstEditionOfPinturas(from: shipped))
        try engine.meet(try #require(try engine.cards().first))
        let before = try engine.cards()
        let file = try await engine.readFichaDeck(.pinturas, at: shipped)
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)

        window.offerFichaDecks([.pinturas: .success(file)])
        let offered = window.sidebarSections.compactMap { section -> [FichaDeck]? in
            guard case .fichaDecks(let files) = section else { return nil }
            return files.map(\.deck)
        }
        let isAdded = try engine.hasAdded(file)
        let added = try engine.addFichaDeck(file)

        #expect(before.count == 50)
        #expect(before.allSatisfy { $0.deck == "Arte argentino" && $0.front.isEmpty })
        #expect(offered == [[.pinturas]])
        #expect(!isAdded)
        #expect(added.added == 50)
        #expect(try engine.cards().filter { $0.deck == "Arte argentino" } == before)
        #expect(try engine.cards().count { $0.deck == FichaDeck.pinturas.name } == 50)
    }

    /// A first edition of Pinturas, as the app brought it before ADR 0054:
    /// the deck Arte argentino, out of any folder, its paintings alone on
    /// their fronts and their backs as plain text, made from `shipped`'s
    /// cards in a Ficha of its own and exported as Ficha exports a deck.
    private func firstEditionOfPinturas(from shipped: URL) async throws -> URL {
        let ficha = try Engine(location: .inMemory, time: time, calendar: calendar)
        try await ficha.addDeck(at: shipped)
        for old in try ficha.cards() {
            let content = try card(
                old.type, front: "", back: old.back, source: old.source, frontImage: old.frontImage)
            try ficha.edit(old.id, with: content, deck: "Arte argentino")
        }
        let file = folder.appending(path: "Arte argentino.ficha")
        try ficha.export(.deck("Arte argentino"), to: file)
        return file
    }
}

/// The marks of each line of the side `html` holds, a line's runs all with
/// the same marks, as Ficha's decks write them, which the line's first run
/// with text gives: none for a side with no HTML.
private func lineMarks(_ html: String?) -> [Formatting.Marks] {
    guard let html else { return [] }
    var lines: [Formatting.Marks?] = [nil]
    for block in Formatting(html: html).blocks {
        guard case .paragraph(let runs) = block else { continue }
        for run in runs {
            for (index, piece) in run.text.components(separatedBy: "\n").enumerated() {
                if index > 0 {
                    lines.append(nil)
                }
                if !piece.isEmpty, lines[lines.count - 1] == nil {
                    lines[lines.count - 1] = run.marks
                }
            }
        }
    }
    return lines.map { $0 ?? Formatting.Marks() }
}

/// Whether `color` is a gray: its three channels within 8 of one another.
private func isGray(_ color: Formatting.Color?) -> Bool {
    guard let color else { return false }
    let channels = [Int(color.red), Int(color.green), Int(color.blue)]
    return (channels.max() ?? 0) - (channels.min() ?? 0) <= 8
}

/// Whether `color` is a green: its green channel above its red and its blue.
private func isGreen(_ color: Formatting.Color?) -> Bool {
    guard let color else { return false }
    return color.green > color.red && color.green > color.blue
}
