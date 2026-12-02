import FichaCore
import Foundation
import GRDB
import Testing

// For the records in iCloud, and the keys of when their fields changed.
@testable import FichaData

/// Tests on a side's formatting across devices (#619): its HTML travels in
/// the card's record beside its text, as the `frontHTML` and `backHTML`
/// keys, with the same changed time as the text, on two devices, a Mac and
/// an iPhone, and a third, an iPad, where a test signs one in later, each
/// an engine in memory in Buenos Aires on one clock, syncing through a fake
/// iCloud.
final class FormattingSyncTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let iCloud = FakeICloud()
    let mac: Device
    let iPhone: Device
    /// The front's formatting, as canonical HTML.
    let frontHTML = "<b>Hola</b> <span style=\"color: #336699\">mundo</span>"
    /// The back's formatting, as canonical HTML.
    let backHTML = "<ul><li>uno</li><li><i>dos</i></li></ul>"

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 21, in: calendar))
        mac = try Device(Engine(location: .inMemory, time: time, calendar: calendar), syncingThrough: iCloud)
        iPhone = try Device(Engine(location: .inMemory, time: time, calendar: calendar), syncingThrough: iCloud)
    }

    @Test(
        "a formatted card's record holds its sides' HTML, and the other device takes it with the text", .bug(id: 619))
    func aFormattedCardReachesTheOtherDevice() async throws {
        try makeFormattedCard()

        try await syncBoth()

        let record = try cardRecord()
        #expect(record.value(of: "front") == .string("Hola mundo"))
        #expect(record.value(of: "frontHTML") == .string(frontHTML))
        #expect(record.value(of: "backHTML") == .string(backHTML))
        let onTheIPhone = try iPhone.engine.card(fronted: "Hola mundo")
        #expect(onTheIPhone.frontHTML == frontHTML)
        #expect(onTheIPhone.back == "uno\ndos")
        #expect(onTheIPhone.backHTML == backHTML)
    }

    // The Mac gives the front italics instead of bold, the same text: the
    // front's field changes, as the trigger records it for its HTML alone.
    @Test("a change to a side's formatting alone reaches the other device", .bug(id: 619))
    func aChangeToTheFormattingAloneReachesTheOtherDevice() async throws {
        let saludo = try makeFormattedCard()
        try await syncBoth()
        try mac.engine.flag(saludo.id, note: note("En cursiva"))
        time.advance(by: minutes(1))
        let italics = "<i>Hola</i> <span style=\"color: #336699\">mundo</span>"
        try mac.engine.fix(
            saludo.id,
            with: try #require(
                CardContent(
                    type: nil, front: "Hola mundo", back: "uno\ndos", tags: [], source: nil, frontHTML: italics,
                    backHTML: backHTML)))

        try await syncBoth()

        #expect(try cardRecord().value(of: "frontHTML") == .string(italics))
        let onTheIPhone = try iPhone.engine.card(fronted: "Hola mundo")
        #expect(onTheIPhone.frontHTML == italics)
        #expect(onTheIPhone.backHTML == backHTML)
    }

    // An older Ficha, which knows no HTML, changes the front's text later:
    // it saves the front and when it changed, and iCloud keeps the HTML it
    // doesn't know beside it, whose text is no longer the front's. The Mac
    // and the iPhone take the front into the card they have, and an iPad
    // that signs in later makes the card from the record: each drops the
    // HTML in its database, not only as it reads the card.
    @Test(
        "a side's HTML left beside a newer text, by a Ficha that knows no HTML, is dropped, and the side keeps the new text",
        .bug(id: 619))
    func aStaleHTMLBesideANewerTextIsDropped() async throws {
        try makeFormattedCard()
        try await syncBoth()
        #expect(try iPhone.engine.card(fronted: "Hola mundo").frontHTML == frontHTML)
        let record = try cardRecord()
        time.advance(by: minutes(1))
        var fields = record.fields
        fields["front"] = .string("Adiós mundo")
        fields[SyncedField.front.timeKey] = .int(time.now.wholeMilliseconds)

        iCloud.saveFromAnotherVersionOfFicha(
            ICloudRecord(id: record.id, type: record.type, fields: fields, systemFields: record.systemFields))
        try await syncBoth()
        let iPad = try Device(Engine(location: .inMemory, time: time, calendar: calendar), syncingThrough: iCloud)
        for _ in 0..<3 {
            try await iPad.syncNow()
        }

        for device in [mac, iPhone, iPad] {
            let card = try device.engine.card(fronted: "Adiós mundo")
            #expect(card.frontHTML == nil)
            #expect(card.backHTML == backHTML)
            #expect(try storedHTML(ofCardFronted: "Adiós mundo", on: device) == [nil, backHTML])
        }
    }

    // The same for the back: an older Ficha changes the back's text later,
    // and leaves the back's HTML, whose text is no longer the back's.
    @Test(
        "a back's HTML left beside a newer back text, by a Ficha that knows no HTML, is dropped, and the front keeps its own",
        .bug(id: 619))
    func aStaleBackHTMLBesideANewerBackTextIsDropped() async throws {
        try makeFormattedCard()
        try await syncBoth()
        #expect(try iPhone.engine.card(fronted: "Hola mundo").backHTML == backHTML)
        let record = try cardRecord()
        time.advance(by: minutes(1))
        var fields = record.fields
        fields["back"] = .string("tres")
        fields[SyncedField.back.timeKey] = .int(time.now.wholeMilliseconds)

        iCloud.saveFromAnotherVersionOfFicha(
            ICloudRecord(id: record.id, type: record.type, fields: fields, systemFields: record.systemFields))
        try await syncBoth()
        let iPad = try Device(Engine(location: .inMemory, time: time, calendar: calendar), syncingThrough: iCloud)
        for _ in 0..<3 {
            try await iPad.syncNow()
        }

        for device in [mac, iPhone, iPad] {
            let card = try device.engine.card(fronted: "Hola mundo")
            #expect(card.back == "tres")
            #expect(card.backHTML == nil)
            #expect(card.frontHTML == frontHTML)
            #expect(try storedHTML(ofCardFronted: "Hola mundo", on: device) == [frontHTML, nil])
        }
    }

    /// Makes, on the Mac, a card whose front and back have formatting, and
    /// returns it.
    @discardableResult
    private func makeFormattedCard() throws -> Card {
        let content = try #require(
            CardContent(
                type: nil, front: "Hola mundo", back: "uno\ndos", tags: [], source: nil, frontHTML: frontHTML,
                backHTML: backHTML))
        return try mac.engine.create(content)
    }

    /// The HTML of the front and of the back of the card fronted `front` on
    /// `device`, each nil for none, as its database holds them, which
    /// reading the card would hide when it's stale.
    private func storedHTML(ofCardFronted front: String, on device: Device) throws -> [String?] {
        try ["frontHTML", "backHTML"].map { column -> String? in
            // A NULL reads as an empty text, which no side's HTML is.
            let values = try device.engine.read { db in
                try String.fetchAll(
                    db, sql: "SELECT COALESCE(\(column), '') FROM card WHERE front = ?", arguments: [front])
            }
            let value = try #require(values.only)
            return value.isEmpty ? nil : value
        }
    }

    /// The card's record in iCloud, the only one.
    private func cardRecord() throws -> ICloudRecord {
        try #require(iCloud.records.filter { $0.type == SyncedRow.RecordType.card.rawValue }.only)
    }

    private func syncBoth() async throws {
        for _ in 0..<3 {
            try await mac.syncNow()
            try await iPhone.syncNow()
        }
    }
}
