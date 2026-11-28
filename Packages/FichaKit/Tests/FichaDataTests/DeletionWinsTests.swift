import FichaCore
import Foundation
import GRDB
import Testing

// For the interface to iCloud's engine, which the fake implements.
@testable import FichaData

/// Tests on a deletion that syncs (ADR 0017): a row deleted on one device is
/// deleted on the others, and wins over what they changed of it meanwhile.
/// Two devices, a Mac and an iPhone, each an engine in memory in Buenos Aires
/// on one clock, syncing through a fake iCloud.
final class DeletionWinsTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let iCloud = FakeICloud()
    let mac: Device
    let iPhone: Device
    /// A data folder of the test's own, for a device whose backups matter.
    let folder = URL.temporaryDirectory.appending(
        path: "FichaDeletionWinsTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
    )

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 21, in: calendar))
        mac = try Device(
            Engine(location: .inMemory, time: time, ids: CountingIDSource(device: 1), calendar: calendar),
            syncingThrough: iCloud)
        iPhone = try Device(
            Engine(location: .inMemory, time: time, ids: CountingIDSource(device: 2), calendar: calendar),
            syncingThrough: iCloud)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    // ubuntu's deletion reaches iCloud before the iPhone's edit, which iCloud
    // refuses; petricor's edit reaches iCloud before the iPhone's deletion.
    // Once iCloud takes a deletion, it no longer waits, before the device
    // fetches anything.
    @Test("a card deleted on one device and edited on the other is gone from both, whichever sends first")
    func aCardDeletedAndEditedIsGone() async throws {
        let ubuntu = try mac.engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos."))
        let petricor = try mac.engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try await mac.syncNow()
        try await iPhone.syncNow()

        time.advance(by: minutes(1))
        try mac.engine.delete([ubuntu.id])
        try mac.engine.edit(petricor.id, with: card(.word, front: "petricor", back: "Huele a lluvia."))
        try iPhone.engine.edit(
            iPhone.engine.card(fronted: "ubuntu").id, with: card(.concept, front: "ubuntu", back: "Somos."))
        try iPhone.engine.flag(iPhone.engine.card(fronted: "ubuntu").id, note: note("Falta un ejemplo"))
        try iPhone.engine.delete([iPhone.engine.card(fronted: "petricor").id])
        try await mac.sendNow()
        #expect(try mac.engine.changesToSend().isEmpty)
        try await mac.syncNow()
        try await iPhone.syncNow()
        try await mac.syncNow()

        for device in [mac, iPhone] {
            #expect(try device.engine.cards().isEmpty)
            #expect(try device.engine.changesToSend().isEmpty)
        }
        #expect(iCloud.records.isEmpty)
    }

    // iCloud's engine may fetch before it sends, as it does at launch.
    @Test("a card deleted on one device stays deleted when the other's edit comes before the deletion leaves")
    func anEditThatComesBeforeTheDeletionLeavesLoses() async throws {
        let ubuntu = try mac.engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos."))
        try await mac.syncNow()
        try await iPhone.syncNow()

        time.advance(by: minutes(1))
        try mac.engine.delete([ubuntu.id])
        time.advance(by: minutes(1))
        try iPhone.engine.edit(
            iPhone.engine.card(fronted: "ubuntu").id, with: card(.concept, front: "ubuntu", back: "Somos."))
        try await iPhone.syncNow()
        try await mac.iCloud.fetchChanges()

        #expect(try mac.engine.cards().isEmpty)
        try await mac.syncNow()
        try await iPhone.syncNow()
        #expect(try mac.engine.cards().isEmpty)
        #expect(try iPhone.engine.cards().isEmpty)
    }

    // The iPhone's first good reaches iCloud before the Mac's deletion, which
    // the Mac makes without having fetched it; its again, made offline,
    // reaches iCloud after. Each device sends what it changes as it takes the
    // other's changes once the database changes, as the app does.
    @Test(
        "a card deleted on one device and reviewed on the other is gone from both, with every review, and from iCloud")
    func aCardDeletedAndReviewedIsGoneWithEveryReview() async throws {
        let ubuntu = try mac.engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos."))
        try mac.engine.meet(ubuntu)
        try await mac.syncNow()
        try await iPhone.syncNow()
        let ubuntuOnIPhone = try iPhone.engine.card(fronted: "ubuntu")

        try iPhone.engine.reviewWhenDue(ubuntuOnIPhone, .good, movingForward: time)
        try await iPhone.syncNow()
        try mac.engine.delete([ubuntu.id])
        iPhone.iCloud.isOffline = true
        try iPhone.engine.reviewWhenDue(ubuntuOnIPhone, .again, movingForward: time)
        try await mac.syncNow()
        iPhone.iCloud.isOffline = false
        try await iPhone.syncNow()
        try await iPhone.syncNow()
        try await mac.syncNow()

        for device in [mac, iPhone] {
            #expect(try device.engine.cards().isEmpty)
            #expect(try device.engine.reviewLog().isEmpty)
        }
        #expect(iCloud.records.isEmpty)
    }

    // An older version on the iPhone expands the card and follows it up
    // offline, while the Mac deletes it: the iPhone's reach iCloud tied to a
    // card that's gone. The database keeps the captures, unread (#540).
    @Test(
        "a deleted card's expansions and follow-ups, as an older version wrote them, stay on both devices as plain captures, those written meanwhile too",
        .bug(id: 540))
    func aDeletedCardsExpansionsAndFollowUpsStayAsCaptures() async throws {
        let ubuntu = try newCard(card(.concept, front: "ubuntu", back: "Soy porque somos."), in: mac.engine)
        try mac.engine.olderCapture("ubuntu", note: "En zulú", expanding: ubuntu.id)
        try mac.engine.olderCapture("¿Quién lo dijo primero?", followingUp: ubuntu.id)
        try await mac.syncNow()
        try await iPhone.syncNow()

        iPhone.iCloud.isOffline = true
        time.advance(by: minutes(1))
        let ubuntuOnIPhone = try iPhone.engine.card(fronted: "ubuntu").id
        try iPhone.engine.olderCapture("Ubuntu", note: "Lo decía Mandela", expanding: ubuntuOnIPhone)
        try iPhone.engine.olderCapture("¿De qué idioma viene?", followingUp: ubuntuOnIPhone)
        try mac.engine.delete([ubuntu.id])
        try await mac.syncNow()
        iPhone.iCloud.isOffline = false
        try await iPhone.syncNow()
        try await iPhone.syncNow()
        try await mac.syncNow()

        for device in [mac, iPhone] {
            let captures = try device.engine.olderCaptures().map(\.capture)
            #expect(captures.allSatisfy { $0.expandsCardID == nil && $0.followsUpCardID == nil })
            #expect(
                captures.map(\.text).sorted()
                    == ["ubuntu", "Ubuntu", "¿Quién lo dijo primero?", "¿De qué idioma viene?"].sorted())
            #expect(captures.compactMap(\.note).sorted() == ["En zulú", "Lo decía Mandela"])
        }
    }

    // An older version on each device: petricor is discarded first and
    // approved later, saudade the other way.
    @Test(
        "a capture an older version discarded on one device and approved on the other is out of its inbox on both, and its cards stay on both",
        .bug(id: 540))
    func aCaptureDiscardedAndApprovedLeavesTheInbox() async throws {
        let petricor = try mac.engine.olderCapture("petricor")
        let saudade = try mac.engine.olderCapture("saudade")
        try await mac.syncNow()
        try await iPhone.syncNow()
        let onIPhone = try iPhone.engine.olderCaptures().map(\.capture)

        time.advance(by: minutes(1))
        try mac.engine.refineOlderCapture(petricor.id)
        try iPhone.engine.approveOlderCapture(
            try #require(onIPhone.first { $0.text == "saudade" }).id,
            into: [
                card(.word, front: "saudade", back: "Nostalgia de lo que no volverá."),
                card(.question, front: "¿De qué idioma viene «saudade»?", back: "Del portugués."),
            ])
        time.advance(by: minutes(1))
        try iPhone.engine.approveOlderCapture(
            try #require(onIPhone.first { $0.text == "petricor" }).id,
            into: [card(.word, front: "petricor", back: "El olor de la lluvia.")])
        try mac.engine.refineOlderCapture(saudade.id)
        try await mac.syncNow()
        try await iPhone.syncNow()
        try await mac.syncNow()

        for device in [mac, iPhone] {
            #expect(
                try device.engine.capturesAsSeen() == CapturesAsSeen(waiting: [], refined: ["petricor", "saudade"]))
            #expect(
                try device.engine.cards().map(\.front).sorted()
                    == ["petricor", "saudade", "¿De qué idioma viene «saudade»?"])
        }
        #expect(try iPhone.cardsAsSeen() == mac.cardsAsSeen())
    }

    // An older version's review panel's ⌘Z deleted a follow-up outright, as
    // one undone never was: the iPhone's older version approves the second
    // meanwhile. The deletion wins, so the card approved from it is from no
    // capture.
    @Test(
        "a follow-up an older version took back on one device is gone from the other, and one approved there meanwhile leaves its cards on both",
        .bug(id: 540))
    func aFollowUpTakenBackLeavesTheOtherInbox() async throws {
        let ubuntu = try mac.engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos."))
        let first = try mac.engine.olderCapture("¿De qué idioma viene?", followingUp: ubuntu.id)
        let second = try mac.engine.olderCapture("¿Quién lo dijo primero?", followingUp: ubuntu.id)
        try await mac.syncNow()
        try await iPhone.syncNow()

        try mac.engine.takeBackOlderCapture(second.id)
        try mac.engine.takeBackOlderCapture(first.id)
        time.advance(by: minutes(1))
        try iPhone.engine.approveOlderCapture(
            try #require(try iPhone.engine.olderCaptures().first { $0.capture.text == second.text }).capture.id,
            into: [card(.question, front: "¿Quién dijo «ubuntu» primero?", back: "Nadie: es un proverbio zulú.")])
        try await mac.syncNow()
        try await iPhone.syncNow()
        try await iPhone.syncNow()
        try await mac.syncNow()

        for device in [mac, iPhone] {
            #expect(try device.engine.olderCaptures().isEmpty)
            #expect(try device.engine.cards().map(\.front).sorted() == ["ubuntu", "¿Quién dijo «ubuntu» primero?"])
            #expect(try device.engine.capturesCardsCameFrom() == [nil, nil])
        }
        #expect(try iPhone.cardsAsSeen() == mac.cardsAsSeen())
    }

    @Test(
        "an answer taken back on one device after it synced leaves the other's review log, and the card's progress with it"
    )
    func anAnswerTakenBackLeavesTheOtherLog() async throws {
        let scheduler = ReviewSettings.defaults.scheduler
        let ubuntu = try mac.engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos."))
        try mac.engine.meet(ubuntu)
        let afterTheFirstReview = try mac.engine.standing(of: ubuntu.id, with: scheduler)
        try mac.engine.reviewWhenDue(ubuntu, .good, movingForward: time)
        try await mac.syncNow()
        try await iPhone.syncNow()

        try mac.engine.takeBackAnswer(of: ubuntu.id, way: .frontFirst)
        try await mac.syncNow()
        try await iPhone.syncNow()

        #expect(try iPhone.logAsSeen().map(\.kind) == [.review(.again)])
        #expect(
            try iPhone.engine.standing(of: iPhone.engine.card(fronted: "ubuntu").id, with: scheduler)
                == afterTheFirstReview)
    }

    // What the Mac heard of its records from the first account means nothing
    // in the other, which lacks them: sent with it, they'd come back as
    // deleted there.
    @Test("a device signed into another account that already holds Ficha's zone keeps its cards")
    func anAccountChangeKeepsTheCards() async throws {
        _ = try mac.engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos."))
        try await mac.syncNow()
        let otherAccount = FakeICloud()
        let iPhoneThere = try Device(
            Engine(location: .inMemory, time: time, calendar: calendar), syncingThrough: otherAccount)
        _ = try iPhoneThere.engine.create(card(.word, front: "saudade", back: "Nostalgia de lo que se fue."))
        try await iPhoneThere.syncNow()

        try mac.signIn(to: otherAccount)
        try await mac.syncNow()
        try await iPhoneThere.syncNow()

        for device in [mac, iPhoneThere] {
            #expect(try device.engine.cards().map(\.front).sorted() == ["saudade", "ubuntu"])
        }
    }

    // The Mac keeps its cards in a data folder, with its backups.
    @Test("a card deleted on another device leaves this one with its image, and a backup made before still holds both")
    func aBackupKeepsACardDeletedElsewhere() async throws {
        let macOnDisk = try Device(
            Engine(location: .folder(folder), time: time, calendar: calendar), syncingThrough: iCloud)
        let bird = try macOnDisk.engine.addImage(picture(width: 800, height: 600, red: 0.8))
        let hornero = try macOnDisk.engine.create(
            card(nil, front: "¿Qué pájaro es?", back: "Un hornero.", frontImage: bird))
        try macOnDisk.engine.meet(hornero)
        try await macOnDisk.syncNow()
        try await iPhone.syncNow()
        let backup = try macOnDisk.engine.backUpNow(.defaults)

        time.advance(by: hours(1))
        try iPhone.engine.delete([iPhone.engine.card(fronted: "¿Qué pájaro es?").id])
        try await iPhone.syncNow()
        try await macOnDisk.syncNow()
        // The image leaves the Mac once it leaves iCloud, which the iPhone,
        // in sync, deletes at its next send (#314).
        try await iPhone.syncNow()
        try await macOnDisk.syncNow()

        #expect(try macOnDisk.engine.cards().isEmpty)
        #expect(try macOnDisk.engine.keptImages().isEmpty)
        try macOnDisk.engine.restore(backup.name)
        #expect(try macOnDisk.engine.cards() == [hornero])
        #expect(try macOnDisk.engine.reviewLog().map(\.kind) == [.review(.again)])
        #expect(try macOnDisk.engine.keptImages() == [bird])
    }
}

extension Device {
    /// Sends what changed, without fetching what the other devices changed,
    /// as iCloud's engine may.
    fileprivate func sendNow() async throws {
        try sync.sendWhatChanged(to: iCloud)
        try await iCloud.sendChanges()
    }
}
