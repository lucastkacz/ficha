import FichaCore
import Foundation
import Testing

// For a deck's file's cards, which only the tests count.
@testable import FichaData

/// Tests on Photo credits… in Settings (ADR 0050, #610): every photo of
/// Ficha's eight decks (ADR 0054), read from their files in the repo's
/// `App/FichaDecks/`, with its author, its license, its page and its
/// license's deed. Each fails while a file it reads isn't in the repo.
struct PhotoCreditsTests {
    let engine: Engine

    init() throws {
        engine = try Engine(
            location: .inMemory, time: ManualTimeSource(now: Date(timeIntervalSince1970: 1_760_000_000)))
    }

    @Test(
        "every photo of Ficha's eight decks is in the list, with its author, its license and its page",
        .bug(id: 610), .bug(id: 644))
    func everyPhotoIsListed() async throws {
        let read = try await readFichaDecks()
        let credits = PhotoCredits(read)
        // Every card of the decks' files with a picture on a side.
        let photos = try FichaDeck.allCases.reduce(into: [FichaDeck: Int]()) { counts, deck in
            counts[deck] = try read[deck]?.get().preview.cards.count {
                $0.content.frontImage != nil || $0.content.backImage != nil
            }
        }

        #expect(credits.unreadable == [])
        #expect(
            credits.decks.map(\.deck) == [
                .floresDeArgentina, .floresDeFloreria, .floresDelMundo, .pinturas, .esculturas,
            ])
        #expect(photos == fichaDeckPictures)
        for deck in credits.decks {
            #expect(deck.credits.count == photos[deck.deck], "\(deck.deck.name)")
            for credit in deck.credits {
                #expect(!credit.card.isEmpty, "\(deck.deck.name)")
                #expect(!credit.author.isEmpty, "\(credit.card)")
                #expect(credit.page?.host() == "commons.wikimedia.org", "\(credit.card)")
            }
        }
        let rose = try #require(credits.decks.first { $0.deck == .floresDeFloreria }?.credits.first)
        #expect(rose.card == "Rosa")
        #expect(rose.author == "Petro Stelte (recortada)")
        #expect(rose.license == .creativeCommons("CC BY-SA 4.0"))
        #expect(rose.page == URL(string: "https://commons.wikimedia.org/wiki/File:Red-Rose-Sitia-Crete.jpg"))
    }

    @Test(
        "every CC BY and CC BY-SA license of Ficha's decks maps to its deed, and no photo has a license the list can't map",
        .bug(id: 610))
    func everyLicenseMapsToItsDeed() async throws {
        let credits = PhotoCredits(try await readFichaDecks())
        let licenses = credits.decks.flatMap { $0.credits.map(\.license) }

        for license in licenses {
            switch license {
            case .creativeCommons(let name):
                #expect(license.deed != nil, "\(name) has no deed: map it in PhotoLicense.")
            case .cc0, .publicDomain:
                break
            case .unknown(let name):
                Issue.record("A photo of Ficha's decks has a license the list can't map, \(name): map it.")
            }
        }
        #expect(licenses.contains(.publicDomain))
        #expect(licenses.contains(.cc0))
    }

    @Test("a license's name maps to its deed on Creative Commons' site, and the public domain to none", .bug(id: 610))
    func aLicenseNameMapsToItsDeed() {
        #expect(PhotoLicense("CC BY 2.0").deed == URL(string: "https://creativecommons.org/licenses/by/2.0/"))
        #expect(
            PhotoLicense("CC BY-SA 3.0").deed == URL(string: "https://creativecommons.org/licenses/by-sa/3.0/"))
        #expect(
            PhotoLicense("CC BY-SA 4.0").deed == URL(string: "https://creativecommons.org/licenses/by-sa/4.0/"))
        #expect(PhotoLicense("CC0") == .cc0)
        #expect(PhotoLicense("CC0").deed == URL(string: "https://creativecommons.org/publicdomain/zero/1.0/"))
        #expect(PhotoLicense("Dominio público") == .publicDomain)
        #expect(PhotoLicense("Dominio público").deed == nil)
        #expect(PhotoLicense("CC BY-NC 4.0") == .unknown("CC BY-NC 4.0"))
        #expect(PhotoLicense("CC BY-SA 9.9") == .unknown("CC BY-SA 9.9"))
    }

    /// Ficha's decks, each read from its file in the repo, as the app reads
    /// them from its bundle.
    private func readFichaDecks() async throws -> [FichaDeck: Result<FichaDeckFile, EngineError>] {
        var read: [FichaDeck: Result<FichaDeckFile, EngineError>] = [:]
        for deck in FichaDeck.allCases {
            read[deck] = .success(try await engine.readFichaDeck(deck, at: try fichaDeckFileInTheRepo(of: deck)))
        }
        return read
    }
}
