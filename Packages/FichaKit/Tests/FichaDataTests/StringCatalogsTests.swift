import Foundation
import Testing

/// Tests that the String Catalogs hold English alone, since Ficha comes only
/// in English (ADR 0036): a text in another language is one that Xcode, or a
/// hand, brought in by mistake. And that they hold no text the code no longer
/// has, which `make strings` keeps, marked stale, when it holds a value of
/// its own, such as plural variations, and `make check`'s strings-check then
/// lets through. It reads the catalogs from the repo this file is in.
struct StringCatalogsTests {
    @Test("every String Catalog holds English alone", .bug(id: 488), arguments: StringCatalog.paths)
    func everyCatalogHoldsEnglishAlone(catalogPath: String) throws {
        let catalog = try StringCatalog.read(at: catalogPath)
        #expect(
            catalog.sourceLanguage == "en",
            """
            \(catalogPath)'s source language is \(catalog.sourceLanguage), and Ficha's texts are in English \
            (ADR 0036): make it en, and run the test again.
            """)
        let others = Set(catalog.strings.values.flatMap { $0.localizations?.keys.map { $0 } ?? [] })
            .subtracting(["en"])
        #expect(
            others.isEmpty,
            """
            \(catalogPath) has texts in \(others.sorted().joined(separator: ", ")), and Ficha comes only in \
            English (ADR 0036): delete them, and run the test again.
            """)
    }

    @Test("no String Catalog holds a text the code no longer has", .bug(id: 488), arguments: StringCatalog.paths)
    func noCatalogHoldsAStaleText(catalogPath: String) throws {
        let catalog = try StringCatalog.read(at: catalogPath)
        let stale = catalog.strings.filter { $0.value.extractionState == "stale" }.keys.sorted()
        #expect(
            stale.isEmpty,
            """
            \(catalogPath) holds texts the code no longer has, which make strings marked stale: \
            \(stale.map { "“\($0)”" }.joined(separator: ", ")). Delete each, after moving its plural variations to \
            the text that replaced it, if one did, and run the test again.
            """)
    }

    @Test("the app's String Catalog no longer holds the line under the panel's buttons on keys 2 and 4", .bug(id: 517))
    func theLineOnKeys2And4IsGone() throws {
        let catalog = try StringCatalog.read(at: "App/Localizable.xcstrings")
        #expect(
            catalog.strings["Also %@ Hard and %@ Easy, as in Anki"] == nil,
            """
            App/Localizable.xcstrings still holds the line under the review panel's buttons on keys 2 and 4, which \
            ADR 0039 takes out: delete it, and run the test again.
            """)
    }

    // A card's review log names the panel's three answers, and nothing on
    // the Mac says Anki's four names for its ratings (ADR 0059).
    @Test("the app's String Catalog holds none of Anki's four names for its ratings", .bug(id: 687))
    func theCatalogHoldsNoneOfAnkisRatingNames() throws {
        let catalog = try StringCatalog.read(at: "App/Localizable.xcstrings")
        let ankis = ["Again", "Hard", "Good", "Easy"].filter { catalog.strings[$0] != nil }
        #expect(
            ankis.isEmpty,
            """
            App/Localizable.xcstrings still holds \(ankis.map { "“\($0)”" }.joined(separator: ", ")), Anki's names \
            for its ratings, which the review log no longer shows (ADR 0059): name each review by the panel's \
            answer, delete them, and run the test again.
            """)
    }

    // The texts the app writes a card's detail with from FichaData's
    // `CardRow.Wording`: "Back on" a later day, as the system's date format
    // writes the day; "Seen" a count of times, with plural variations, one
    // and other at least; and a new card's words, as the desktop mock's card
    // pane says them (`mockups/desktop/index.html`). Each key is the text as
    // Xcode extracts it from the code, its value written in.
    @Test(
        "the app's String Catalog holds a card's Back on a day, its Seen N times with plural variations, and a new card's words",
        .bug(id: 537))
    func theCatalogHoldsACardsWords() throws {
        let catalog = try StringCatalog.read(at: "App/Localizable.xcstrings")
        let seen = catalog.strings["Seen %lld times"]?.localizations?["en"]?.variations?.plural ?? [:]

        #expect(
            catalog.strings["Back on %@"] != nil,
            """
            App/Localizable.xcstrings has no “Back on %@”, which a card's detail says of a card due on a later day \
            (#537): write it in the detail from CardRow.Wording, run make strings, and run the test again.
            """)
        #expect(
            Set(seen.keys).isSuperset(of: ["one", "other"]),
            """
            App/Localizable.xcstrings has no “Seen %lld times” with plural variations one and other, which a card's \
            detail says of a card seen that many times (#537): write it in the detail, run make strings, give it its \
            variations, and run the test again.
            """)
        #expect(
            catalog.strings["New: it waits its turn in the queue."] != nil,
            """
            App/Localizable.xcstrings has no “New: it waits its turn in the queue.”, which a card's detail says of a \
            new card, as the desktop mock does (#537): write it in the detail, run make strings, and run the test \
            again.
            """)
    }

    // The words the review panel says of the cards waiting past today's
    // reviews a day (#580): its end's "That's today's 20. 58 more are
    // waiting.", whose count of waiting cards varies through a substitution,
    // and a review now's "Today's 20 are done." and "58 more are waiting.".
    // Each key is the text as Xcode extracts it from the code, its plural
    // variations written in.
    @Test(
        "the app's String Catalog holds the review panel's words for the cards waiting past today's reviews a day, with plural variations",
        .bug(id: 580))
    func theCatalogHoldsTheWaitingWords() throws {
        let catalog = try StringCatalog.read(at: "App/Localizable.xcstrings")
        let english = { (key: String) in catalog.strings[key]?.localizations?["en"] }
        let end = english("That's today's %lld. %lld more are waiting.")?.substitutions?["waiting"]?.variations?.plural
        let plurals = [
            "That's today's %lld. %lld more are waiting.": end,
            "Today's %lld are done.": english("Today's %lld are done.")?.variations?.plural,
            "%lld more are waiting.": english("%lld more are waiting.")?.variations?.plural,
        ]

        for (key, plural) in plurals.sorted(by: { $0.key < $1.key }) {
            let cases = Set(plural?.keys.map { $0 } ?? [])
            #expect(
                cases.isSuperset(of: ["one", "other"]),
                """
                App/Localizable.xcstrings has no “\(key)” with plural variations one and other, which the review \
                panel says of the cards waiting past today's reviews a day (#580): write it in the panel, run make \
                strings, give it its variations, and run the test again.
                """)
        }
    }

    // Take the keyboard's line in Settings' Panel tab, one for each of its
    // options, which says what the option chosen does (ADR 0056), as
    // `SettingsRow.line(with:)` picks it: each key is the text as Xcode
    // extracts it from the code.
    @Test("the app's String Catalog holds Take the keyboard's line for each of its three options", .bug(id: 663))
    func theCatalogHoldsTakeTheKeyboardsLines() throws {
        let catalog = try StringCatalog.read(at: "App/Localizable.xcstrings")
        let lines = [
            "The keys stay with what you were doing until you click the panel",
            "The panel waits until you stop typing. Then the keys answer the card, with no click",
            "The keys answer the card the moment it shows up, even mid-sentence",
        ]

        for line in lines {
            #expect(
                catalog.strings[line] != nil,
                """
                App/Localizable.xcstrings has no “\(line)”, a line Settings' Panel tab shows under Take the keyboard \
                (#663): write it in the app's words for SettingsLine.takeTheKeyboard, add it to the catalog, and run \
                the test again.
                """)
        }
    }

    // The words: "bury", "buries", "buried", "burying", "unbury" and its
    // forms, and "burial", in any case, as a whole word, in a text's key and
    // in its English values, its plural variations and its substitutions'
    // too, since Set aside and Put back say it now, for a deck and a card
    // alike (#539). Every catalog, the App Shortcuts', the widget's and the
    // iPhone's too, since an error the engine words, such as a buried card's,
    // shows up in each.
    @Test(
        "no String Catalog says Bury, which Set aside and Put back say now", .bug(id: 539),
        arguments: StringCatalog.paths)
    func noCatalogSaysBury(catalogPath: String) throws {
        let catalog = try StringCatalog.read(at: catalogPath)
        let bury = try NSRegularExpression(
            pattern: #"\b(un)?bur(y|ies|ied|ying)\b|\bburials?\b"#, options: .caseInsensitive)
        let saying = catalog.strings
            .filter { key, entry in ([key] + entry.englishTexts).contains { bury.matches($0) } }
            .keys.sorted()
        #expect(
            saying.isEmpty,
            """
            \(catalogPath) still says Bury, which Set aside and Put back say now, for a deck and a card alike (#539): \
            \(saying.map { "“\($0)”" }.joined(separator: ", ")). Say it as Set aside or Put back, run make strings, \
            and run the test again.
            """)
    }

    // Statistics' calendar shows the days the user answered,
    // and keeps nothing that would press them to answer every day (ADR
    // 0058): no streak, current or best, no days in a row, and no goal.
    @Test("no String Catalog names a streak, days in a row or a goal", .bug(id: 682), arguments: StringCatalog.paths)
    func noCatalogNamesAStreak(catalogPath: String) throws {
        let catalog = try StringCatalog.read(at: catalogPath)
        let streak = try NSRegularExpression(
            pattern: #"\bstreaks?\b|\bin a row\b|\bgoals?\b"#, options: .caseInsensitive)
        let naming = catalog.strings
            .filter { key, entry in ([key] + entry.englishTexts).contains { streak.matches($0) } }
            .keys.sorted()
        #expect(
            naming.isEmpty,
            """
            \(catalogPath) names a streak, days in a row or a goal, which Ficha never keeps, so that a day with no \
            answer is no failure (ADR 0058): \(naming.map { "“\($0)”" }.joined(separator: ", ")). Say it another \
            way, run make strings, and run the test again.
            """)
    }

    // Show All's list says when a card is back in a short form, as Finder's
    // Date Modified column does, so its five columns fit beside a chosen
    // card at the window's first width: a time later today as "Today" and
    // the time, a later day as its date alone, with no weekday, and neither
    // with "Back on", which the column's header says (#705). The card's
    // detail keeps its longer words.
    @Test("Show All's Back says Today and a time, or a date alone, and not the detail's Back on", .bug(id: 705))
    func showAllsBackIsShort() throws {
        let catalog = try StringCatalog.read(at: "App/Localizable.xcstrings")
        let app = try SourceFile.swift(in: ["App"])
        let listFile = app.first { $0.path == "App/Statistics/StatisticsList.swift" }
        let list = try #require(listFile, "App/Statistics/StatisticsList.swift, Show All's list, is gone.")
        let saysTheDetailsWords = list.lines.filter { $0.contains("back.words") || $0.contains("$0.words") }

        #expect(
            catalog.strings["Today %@"] != nil,
            """
            App/Localizable.xcstrings has no “Today %@”, which Show All's Back says of a card back later today \
            (#705): write it in StatisticsList.swift, run make strings, and run the test again.
            """)
        #expect(
            saysTheDetailsWords.isEmpty,
            """
            Show All's list still says a card's detail's words under Back, “Back on Wed, Sep 27, 2028”, which cut \
            the list at the window's first width (#705): say the short ones, and run the test again.
            """)
    }
}

/// The parts of a String Catalog FichaKit's tests read, from the repo.
struct StringCatalog: Decodable {
    /// The repo's folder, five folders up from this file.
    static let repo = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// Every String Catalog, from the repo's folder, as the `Makefile`'s
    /// `CATALOGS` lists them.
    static let paths = [
        "App/Localizable.xcstrings", "App/AppShortcuts.xcstrings", "Widget/Localizable.xcstrings",
        "iPhone/Localizable.xcstrings",
    ]

    let sourceLanguage: String
    let strings: [String: Entry]

    /// A text, by the languages it has a value in, and whether the code still
    /// has it: `stale` when it no longer does.
    struct Entry: Decodable {
        let extractionState: String?
        let localizations: [String: Localization]?

        /// Its values in English, its own and its plural variations', its
        /// substitutions' too, when it has any of its own.
        var englishTexts: [String] {
            guard let english = localizations?["en"] else {
                return []
            }
            let plural = english.variations?.plural?.values.compactMap { $0.stringUnit?.value } ?? []
            let substituted =
                english.substitutions?.values.flatMap {
                    $0.variations?.plural?.values.compactMap { $0.stringUnit?.value } ?? []
                } ?? []
            return [english.stringUnit?.value].compactMap { $0 } + plural + substituted
        }
    }

    /// A text's value in a language, when it has one of its own: one, or its
    /// plural variations, by their case, such as one and other, and the
    /// substitutions its value names, by their names, for a text whose
    /// plural variations follow one of its values.
    struct Localization: Decodable {
        let stringUnit: StringUnit?
        let variations: Variations?
        let substitutions: [String: Substitution]?
    }

    /// A value a text's value names, as `%#@name@`, with its own variations.
    struct Substitution: Decodable {
        let variations: Variations?
    }

    /// A text's variations in a language, of which the tests read the plural
    /// ones.
    struct Variations: Decodable {
        let plural: [String: Variation]?
    }

    /// One variation of a text.
    struct Variation: Decodable {
        let stringUnit: StringUnit?
    }

    /// A text's value.
    struct StringUnit: Decodable {
        let value: String
    }

    /// The catalog at `path`, from the repo's folder.
    static func read(at path: String) throws -> StringCatalog {
        try JSONDecoder().decode(StringCatalog.self, from: Data(contentsOf: repo.appending(path: path)))
    }
}
