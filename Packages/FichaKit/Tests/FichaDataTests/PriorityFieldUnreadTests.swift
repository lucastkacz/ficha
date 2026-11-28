import FichaCore
import FichaData
import Foundation
import GRDB
import Testing

/// Tests on the priority field the database keeps, unread (ADR 0041, #541):
/// a deck whose `switchedOn` holds `'priority'`, as a version of Ficha before
/// #541 or another device may have left it, reads as a deck with no switch
/// on, so the cards that show up are the same with it as without it. They
/// start at 9 in the morning in Buenos Aires, when active hours start, with
/// the default settings, 5 cards per appearance and Steady's 2 new cards a
/// day, on a database in a folder of the test's own, which the test writes
/// the field into, as nothing in the app or the CLI writes it any more.
struct PriorityFieldUnreadTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let settings = ReviewSettings.defaults
    /// A folder of the test's own, for the database.
    let folder = URL.temporaryDirectory.appending(
        path: "PriorityFieldUnreadTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
    }

    // Lenguaje's five cards are met on the 14th, a minute apart, so on the
    // 15th all five are due; ataraxia comes into Default, and then eudaimonía
    // into Filosofía, both new, so the queue is Default and then Filosofía.
    // Before #541, Filosofía stored as a priority deck brought eudaimonía into
    // the appearance and review now, ahead of a due card, and listed
    // Filosofía first in the queue.
    @Test(
        "the cards that show up never read the priority field: a deck stored as a priority deck changes nothing in review now, the appearance planner or the queue, against the same deck with no switch, and it can still be set aside",
        .bug(id: 541))
    func theCardsThatShowUpNeverReadThePriorityField() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = try Engine(location: .folder(folder), time: time, ids: CountingIDSource(), calendar: calendar)
        for front in ["uno", "dos", "tres", "cuatro", "cinco"] {
            try engine.meet(try newCardInDeck(front, deck: "Lenguaje", in: engine))
            time.advance(by: minutes(1))
        }
        try newCardInDeck("ataraxia", in: engine)
        time.advance(by: minutes(1))
        try newCardInDeck("eudaimonía", deck: "Filosofía", in: engine)
        time.move(to: try morning(of: 15, in: calendar))
        let reviewNow = try engine.reviewNow(settings)
        let appearance = try engine.checkAppearance(settings, mac: FakeMac())
        let queue = try engine.queue(settings)

        try storeAsAPriorityDeck("Filosofía")

        #expect(try engine.reviewNow(settings) == reviewNow)
        #expect(try engine.checkAppearance(settings, mac: FakeMac()) == appearance)
        #expect(try engine.queue(settings) == queue)
        try engine.setAside(deck: "Filosofía")
        #expect(try engine.decks().first { $0.name == "Filosofía" }?.isSetAside == true)
        #expect(try engine.queue(settings).map(\.deck) == [""])
    }

    /// Writes `'priority'` into the switch of the deck `deck`, by its whole
    /// name, straight into the database in the test's folder, as a version
    /// of Ficha before #541 left it.
    private func storeAsAPriorityDeck(_ deck: String) throws {
        let database = try DatabaseQueue(path: folder.appending(path: "Ficha.sqlite").path(percentEncoded: false))
        let changed = try database.write { db -> Int in
            try db.execute(sql: "UPDATE deck SET switchedOn = 'priority' WHERE name = ?", arguments: [deck])
            return db.changesCount
        }
        try database.close()
        try #require(changed == 1, "The database has no deck named \(deck) to store as a priority deck.")
    }
}
