import FichaCore
import Foundation
import Testing

/// Tests on the appearances the planner plans ahead (`plannedAppearances`):
/// the iPhone's, out of the front-first ways, which its card notifications
/// show (ADR 0010), and the Mac's next card's, out of every way (#601). They
/// run with active hours all day, in Buenos Aires, from the scheduler's
/// tests' start.
struct PlannedAppearancesTests {
    let calendar: Calendar
    let settings: ReviewSettings

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
        var settings = ReviewSettings.defaults
        settings.activeHours = try #require(ActiveHours(from: 0, to: 24))
        self.settings = settings
    }

    // Card 1 goes both ways, each placed graduated by an import: its
    // front-first way due in 3 hours, its back-first way in 1.
    @Test(
        "planned out of every way, the first appearance brings a back-first way due before any front-first one, which the front-first plan leaves for later",
        .bug(id: 601))
    func everyWayPlansABackFirstWayDueFirst() throws {
        let placedAt = start - 10 * day
        let card: (id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date) = (
            id: 1, standing: .inReviews, decks: ["Palabras lindas"], bothWays: true, createdAt: placedAt
        )
        let log = [
            ReviewLogEntry(
                placing: 1, way: .frontFirst, on: Placement(interval: .days(10), due: start + 3 * hour, ease: 2.5),
                at: placedAt, uuid: fixedID(at: placedAt, kind: 4)),
            ReviewLogEntry(
                placing: 1, way: .backFirst, on: Placement(interval: .days(10), due: start + hour, ease: 2.5),
                at: placedAt, uuid: fixedID(at: placedAt, kind: 5)),
        ]
        let cards = CardsInReviews([card], log: log)

        let everyWay = try settings.plannedAppearances(
            cards: cards, lastClosing: nil, from: start, calendar: calendar, upTo: 1, frontFirstOnly: false)
        let frontFirst = try settings.plannedAppearances(
            cards: cards, lastClosing: nil, from: start, calendar: calendar, upTo: 1)

        let first = try #require(everyWay.first)
        let firstFrontFirst = try #require(frontFirst.first)
        #expect(first.time == start + hour)
        #expect(first.cardIDs.reviews == [CardWay(cardID: 1, way: .backFirst)])
        #expect(firstFrontFirst.time == start + 3 * hour)
        #expect(firstFrontFirst.cardIDs.reviews == [CardWay(cardID: 1, way: .frontFirst)])
    }
}
