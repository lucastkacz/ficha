import FichaCore
import Foundation
import Testing

// For what waits to be sent (`changesToSend()`).
@testable import FichaData

/// Tests on decks across devices (ADR 0024, ADR 0017): a deck reaching the
/// other device with what it has of its own, whatever selective sync chooses
/// (ADR 0020), and a card's deck, whose latest change wins, on two devices, a
/// Mac and an iPhone, each an engine in memory in Buenos Aires on one clock,
/// syncing through a fake iCloud.
final class DecksSyncTests {
    let time: ManualTimeSource
    let iCloud = FakeICloud()
    let mac: Device
    let iPhone: Device

    init() throws {
        let calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 21, in: calendar))
        mac = try Device(Engine(location: .inMemory, time: time, calendar: calendar), syncingThrough: iCloud)
        iPhone = try Device(Engine(location: .inMemory, time: time, calendar: calendar), syncingThrough: iCloud)
    }

    // Arte and Arte::Pintura are chosen, each on its own (ADR 0052);
    // Arte::Escultura has no card and isn't chosen, and Historia's only card
    // stays on the Mac while only chosen decks sync: their rows reach the
    // iPhone all the same, but under selective sync the iPhone lists only the
    // decks that sync, so neither Arte::Escultura nor Historia, which it
    // neither made nor holds cards of.
    @Test(
        "a deck made on one device reaches the other with what it has of its own, one with no card too, while only chosen decks sync too",
        .bug(id: 620), arguments: [false, true])
    func aDeckReachesTheOtherDevice(onlyChosenDecks: Bool) async throws {
        let gioconda = try mac.engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo.", tags: ["arte"]))
        let coliseo = try mac.engine.create(card(.concept, front: "Coliseo", back: "Un anfiteatro."))
        if onlyChosenDecks {
            try mac.engine.syncOnlyChosenDecks(true)
        }
        try mac.engine.changeDeck(of: [gioconda.id], to: "Arte::Pintura")
        try mac.engine.changeDeck(of: [coliseo.id], to: "Historia")
        try mac.engine.makeDeck(named: "Arte::Escultura")
        try mac.engine.setAside(deck: "Arte")
        try mac.engine.setColor(.orange, ofDeck: "Arte")
        try mac.engine.setEmoji(Emoji("🎨"), ofDeck: "Arte")
        try mac.engine.setChosenToSync(true, ofDeck: "Arte")
        try mac.engine.setChosenToSync(true, ofDeck: "Arte::Pintura")
        try await syncBoth()

        let arte = Deck(name: "Arte", switchedOn: .setAside, color: .orange, emoji: "🎨", chosenToSync: true)
        let escultura = Deck(name: "Arte::Escultura")
        let pintura = Deck(name: "Arte::Pintura", chosenToSync: true)
        let historia = Deck(name: "Historia")
        #expect(try mac.engine.decks() == [arte, escultura, pintura, historia])
        #expect(
            try iPhone.engine.decks() == (onlyChosenDecks ? [arte, pintura] : [arte, escultura, pintura, historia]))
        #expect(
            try Set(iPhone.engine.cards().map(\.deck))
                == (onlyChosenDecks ? ["Arte::Pintura"] : ["Arte::Pintura", "Historia"]))
    }

    // The iPhone, offline, moves petricor first; the Mac moves it later, and
    // sends first, so the latest change is the one the iPhone hears of.
    @Test(
        "a card's deck changed on both devices ends with the latest change, and one back to Default reaches the other")
    func aCardsDeckKeepsTheLatestChange() async throws {
        let petricor = try mac.engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try await syncBoth()
        let onTheIPhone = try iPhone.engine.card(fronted: "petricor")

        iPhone.iCloud.isOffline = true
        time.advance(by: minutes(1))
        try iPhone.engine.changeDeck(of: [onTheIPhone.id], to: "Música")
        time.advance(by: minutes(1))
        try mac.engine.changeDeck(of: [petricor.id], to: "Lenguaje::Palabras")
        try await mac.syncNow()
        iPhone.iCloud.isOffline = false
        try await syncBoth()

        for device in [mac, iPhone] {
            #expect(try device.engine.cards().map(\.deck) == ["Lenguaje::Palabras"])
            #expect(try device.engine.decks().map(\.name) == ["Lenguaje::Palabras", "Música"])
        }

        time.advance(by: minutes(1))
        try iPhone.engine.changeDeck(of: [onTheIPhone.id], to: Deck.defaultName)
        try await syncBoth()

        for device in [mac, iPhone] {
            #expect(try device.engine.cards().map(\.deck) == [Deck.defaultName])
            #expect(try device.engine.changesToSend().isEmpty)
        }
    }

    // Historia::Roma is set aside on the Mac. Then the iPhone, offline, sets
    // Historia aside first; the Mac sets it aside and puts it back later, and
    // sends first, so the latest change is the one the iPhone hears of.
    @Test(
        "a deck's switch reaches the other device, which sets its cards aside there, and the latest change wins",
        .bug(id: 541))
    func aDecksSwitchReachesTheOtherDevice() async throws {
        let coliseo = try mac.engine.create(card(.concept, front: "Coliseo", back: "Un anfiteatro."))
        let petricor = try mac.engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try mac.engine.changeDeck(of: [coliseo.id], to: "Historia::Roma")
        try await syncBoth()

        try mac.engine.setAside(deck: "Historia::Roma")
        try await syncBoth()
        #expect(try iPhone.engine.card(fronted: "Coliseo").standing == .setAside(by: ["Historia::Roma"]))

        iPhone.iCloud.isOffline = true
        time.advance(by: minutes(1))
        try iPhone.engine.setAside(deck: "Historia")
        time.advance(by: minutes(1))
        try mac.engine.setAside(deck: "Historia")
        try mac.engine.stopSettingAside(deck: "Historia")
        try await mac.syncNow()
        iPhone.iCloud.isOffline = false
        try await syncBoth()

        for device in [mac, iPhone] {
            #expect(try device.engine.decks().map(\.switchedOn) == [nil, nil, .setAside])
            #expect(try device.engine.card(fronted: "Coliseo").standing == .setAside(by: ["Historia::Roma"]))
            #expect(try device.engine.card(fronted: "petricor").standing == .inReviews)
            #expect(try device.engine.changesToSend().isEmpty)
        }
        #expect(petricor.deck == Deck.defaultName)
    }

    // The iPhone, offline, colors Historia green first; the Mac colors it
    // blue later, and sends first, so the latest change is the one the iPhone
    // hears of, while the iPhone's emoji, which the Mac didn't change, stays.
    @Test(
        "a deck's color and emoji reach the other device, Default's too, the latest change to each wins, and taking one away reaches it"
    )
    func aDecksColorAndEmojiReachTheOtherDevice() async throws {
        let coliseo = try mac.engine.create(card(.concept, front: "Coliseo", back: "Un anfiteatro."))
        try mac.engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try mac.engine.changeDeck(of: [coliseo.id], to: "Historia::Roma")
        try mac.engine.setEmoji(Emoji("📥"), ofDeck: Deck.defaultName)
        try await syncBoth()

        iPhone.iCloud.isOffline = true
        time.advance(by: minutes(1))
        try iPhone.engine.setColor(.green, ofDeck: "Historia")
        try iPhone.engine.setEmoji(Emoji("🏛️"), ofDeck: "Historia")
        time.advance(by: minutes(1))
        try mac.engine.setColor(.blue, ofDeck: "Historia")
        try mac.engine.setEmoji(nil, ofDeck: Deck.defaultName)
        try await mac.syncNow()
        iPhone.iCloud.isOffline = false
        try await syncBoth()

        for device in [mac, iPhone] {
            #expect(
                try device.engine.decks() == [
                    Deck(name: Deck.defaultName), Deck(name: "Historia", color: .blue, emoji: "🏛️"),
                    Deck(name: "Historia::Roma"),
                ])
            #expect(try device.engine.changesToSend().isEmpty)
        }
    }

    // The iPhone, offline, writes Historia's description first, and gives it
    // an emoji; the Mac writes another description later, and sends first, so
    // the latest is the one the iPhone hears of, while the iPhone's emoji,
    // which the Mac didn't change, stays. The deck's record holds the
    // description as `deckDescription`, a field Production's schema gets
    // before an upload, which can never be deleted.
    @Test(
        "a deck's description reaches the other device as a field of the deck's record, the latest change wins beside an emoji the other device gave, and taking it away reaches it",
        .bug(id: 556))
    func aDecksDescriptionReachesTheOtherDevice() async throws {
        let coliseo = try mac.engine.create(card(.concept, front: "Coliseo", back: "Un anfiteatro."))
        try mac.engine.changeDeck(of: [coliseo.id], to: "Historia")
        try mac.engine.setDescription("Roma y Grecia.", ofDeck: "Historia")
        try await syncBoth()
        let first = try iPhone.engine.decks()

        iPhone.iCloud.isOffline = true
        time.advance(by: minutes(1))
        try iPhone.engine.setDescription("Lo que pasó.", ofDeck: "Historia")
        try iPhone.engine.setEmoji(Emoji("🏛️"), ofDeck: "Historia")
        time.advance(by: minutes(1))
        try mac.engine.setDescription("Roma, Grecia y Egipto.", ofDeck: "Historia")
        try await mac.syncNow()
        iPhone.iCloud.isOffline = false
        try await syncBoth()
        let latest = try iPhone.engine.decks()
        let record = try #require(
            iCloud.records.first {
                $0.type == SyncedRow.RecordType.deck.rawValue && $0.value(of: "name") == .string("Historia")
            })
        try mac.engine.setDescription(nil, ofDeck: "Historia")
        try await syncBoth()

        #expect(first == [Deck(name: "Historia", description: "Roma y Grecia.")])
        #expect(latest == [Deck(name: "Historia", emoji: "🏛️", description: "Roma, Grecia y Egipto.")])
        #expect(record.value(of: "deckDescription") == .string("Roma, Grecia y Egipto."))
        for device in [mac, iPhone] {
            #expect(try device.engine.decks() == [Deck(name: "Historia", emoji: "🏛️")])
            #expect(try device.engine.changesToSend().isEmpty)
        }
    }

    // Historia is a folder, through Historia::Roma, and no deck (ADR 0052):
    // None for a deck of its name mustn't make it one, on this device or the
    // other.
    @Test("no color or no emoji for a deck that has none sends nothing to the other device")
    func noColorForADeckWithNoneSendsNothing() async throws {
        let coliseo = try mac.engine.create(card(.concept, front: "Coliseo", back: "Un anfiteatro."))
        try mac.engine.changeDeck(of: [coliseo.id], to: "Historia::Roma")
        try await syncBoth()

        try mac.engine.setColor(nil, ofDeck: "Historia")
        try mac.engine.setEmoji(nil, ofDeck: "Historia")

        #expect(try mac.engine.changesToSend().isEmpty)
    }

    @Test("a deck made while sync is off reaches the other device once it's on")
    func aDeckMadeWhileSyncIsOff() async throws {
        try mac.turnSyncOff()
        try mac.engine.makeDeck(named: "Idiomas::Inglés")
        try mac.turnSyncOn()
        try await syncBoth()

        #expect(try iPhone.engine.decks().map(\.name) == ["Idiomas::Inglés"])
    }

    // petricor lives in Lenguaje and the Mac puts it in Palabras too; the
    // iPhone then takes it out of Lenguaje, so its home becomes Palabras.
    @Test(
        "a card's other decks reach the other device in its record's alsoIn, the card shows there in each, and its home and its other decks change together",
        .bug(id: 622))
    func aCardsOtherDecksReachTheOtherDevice() async throws {
        let scheduler = ReviewSettings.defaults.scheduler
        let petricor = try mac.engine.create(
            card(.word, front: "petricor", back: "El olor de la lluvia."), deck: "Lenguaje")
        try mac.engine.addToDeck([petricor.id], deck: "Palabras")
        try await syncBoth()

        let onTheIPhone = try iPhone.engine.card(fronted: "petricor")
        let listed = try iPhone.engine.cardRows(in: .deck("Palabras"), with: scheduler).map(\.card.front)
        let cardRecords = iCloud.records.filter { $0.type == SyncedRow.RecordType.card.rawValue }
        let sent = try cardRecords.map { try $0.optionalText("alsoIn") }
        time.advance(by: minutes(1))
        try iPhone.engine.removeFromDeck([onTheIPhone.id], deck: "Lenguaje")
        try await syncBoth()

        #expect(onTheIPhone.decks == ["Lenguaje", "Palabras"])
        #expect(listed == ["petricor"])
        #expect(sent == [#"["Palabras"]"#])
        #expect(try mac.engine.card(fronted: "petricor").decks == ["Palabras"])
    }

    // Only Palabras is chosen to sync: petricor, which lives in Lenguaje and
    // is in Palabras too, syncs, and Coliseo, in Historia, stays on the Mac.
    @Test(
        "under selective sync, a card syncs when any of its decks is chosen, its home or another",
        .bug(id: 622))
    func aCardSyncsWhenAnyOfItsDecksIsChosen() async throws {
        try mac.engine.syncOnlyChosenDecks(true)
        try mac.engine.setChosenToSync(true, ofDeck: "Palabras")
        let petricor = try mac.engine.create(
            card(.word, front: "petricor", back: "El olor de la lluvia."), deck: "Lenguaje")
        try mac.engine.create(card(.concept, front: "Coliseo", back: "Un anfiteatro."), deck: "Historia")
        try mac.engine.addToDeck([petricor.id], deck: "Palabras")
        try await syncBoth()

        #expect(try iPhone.engine.cards().map(\.front) == ["petricor"])
        #expect(try iPhone.engine.cards().map(\.decks) == [["Lenguaje", "Palabras"]])
    }

    /// Syncs the Mac, then the iPhone, three times, so that what one sends
    /// as it hears the other reaches it.
    private func syncBoth() async throws {
        for _ in 0..<3 {
            try await mac.syncNow()
            try await iPhone.syncNow()
        }
    }
}
