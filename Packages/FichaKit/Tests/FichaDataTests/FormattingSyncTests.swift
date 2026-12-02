import FichaCore
import Foundation
import Testing

// For the records in iCloud, and the keys of when their fields changed.
@testable import FichaData

/// Tests on a side's formatting across devices (#619): its HTML travels in
/// the card's record beside its text, as the `frontHTML` and `backHTML`
/// keys, with the same changed time as the text, on two devices, a Mac and
/// an iPhone, each an engine in memory in Buenos Aires on one clock, syncing
/// through a fake iCloud.
final class FormattingSyncTests {
    let time: ManualTimeSource
    let iCloud = FakeICloud()
    let mac: Device
    let iPhone: Device
    /// The front's formatting, as canonical HTML.
    let frontHTML = "<b>Hola</b> <span style=\"color: #336699\">mundo</span>"
    /// The back's formatting, as canonical HTML.
    let backHTML = "<ul><li>uno</li><li><i>dos</i></li></ul>"

    init() throws {
        let calendar = try buenosAiresCalendar()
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

    // An older Ficha, which knows no HTML, changes the front's text later:
    // it saves the front and when it changed, and iCloud keeps the HTML it
    // doesn't know beside it, whose text is no longer the front's.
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

        iCloud.saveFromANewerFicha(
            ICloudRecord(id: record.id, type: record.type, fields: fields, systemFields: record.systemFields))
        try await syncBoth()

        for device in [mac, iPhone] {
            let card = try device.engine.card(fronted: "Adiós mundo")
            #expect(card.frontHTML == nil)
            #expect(card.backHTML == backHTML)
        }
    }

    /// Makes, on the Mac, a card whose front and back have formatting.
    private func makeFormattedCard() throws {
        let content = try #require(
            CardContent(
                type: nil, front: "Hola mundo", back: "uno\ndos", tags: [], source: nil, frontHTML: frontHTML,
                backHTML: backHTML))
        try mac.engine.create(content)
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
