import FichaCore
import Foundation
import Testing

/// Tests on the widget's timeline as the planner works it out (#171): what it
/// shows from a time on, as if Lucas rated nothing in between, and where it
/// stops.
struct NextWayTimelineTests {
    let calendar: Calendar
    let now: Date

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
        now = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 9)))
    }

    @Test("a new card the widget shows stays as days go by, so the timeline ends, rather than asking again days ahead")
    func aNewCardStaysAsDaysGoBy() throws {
        let cards = CardsInReviews([card(1)], log: [])

        let timeline = try ReviewSettings.defaults.nextWayTimeline(cards: cards, from: now, calendar: calendar)

        #expect(timeline.entries.map(\.date) == [now])
        #expect(timeline.entries.map(\.nextWay) == [.waiting(CardWay(cardID: 1, way: .frontFirst), isNew: true)])
        #expect(timeline.refreshAt == nil)
    }

    @Test("with ways that come due more than 200 times, the timeline stops at the 200th, and is worked out again then")
    func stopsAfter200Looks() throws {
        // Each due a minute after the one before, graduated with the same
        // interval, so the first stays first.
        let placed = (1...250).map { id in
            placement(of: Int64(id), interval: .days(3), dueAt: now + TimeInterval(id * 60))
        }
        let cards = CardsInReviews((1...250).map { card(Int64($0)) }, log: placed)

        let timeline = try ReviewSettings.defaults.nextWayTimeline(cards: cards, from: now, calendar: calendar)

        #expect(timeline.entries.map(\.date) == [now, now + 60])
        #expect(
            timeline.entries.map(\.nextWay) == [
                .comesAt(now + 60), .waiting(CardWay(cardID: 1, way: .frontFirst), isNew: false),
            ])
        #expect(timeline.refreshAt == now + 200 * 60)
    }

    @Test("a timeline whose widget changes more than 30 times stops at its 30th entry, and is worked out again then")
    func stopsAt30Entries() throws {
        // 40 cards graduated with intervals from 40 days down to one, each
        // due an hour after the one before, with an interval a day shorter,
        // so it comes first once it's due.
        let settings = ReviewSettings.defaults
        let placed = (1...40).map { (id: Int) -> ReviewLogEntry in
            let interval = Duration.days(Int64(41 - id))
            let due = now + TimeInterval(id * 60 * 60)
            return placement(of: Int64(id), interval: interval, dueAt: due)
        }
        let cards = CardsInReviews((1...40).map { card(Int64($0)) }, log: placed)

        let timeline = try settings.nextWayTimeline(cards: cards, from: now, calendar: calendar)

        #expect(timeline.entries.count == 30)
        #expect(timeline.entries.last?.date == now + 29 * 60 * 60)
        #expect(timeline.entries.last?.nextWay == .waiting(CardWay(cardID: 29, way: .frontFirst), isNew: false))
        #expect(timeline.refreshAt == now + 29 * 60 * 60)
    }

    // Cards 1 and 2 were reviewed an hour ago, graduated, which meets
    // today's 2. Card 3 was due two hours ago, and card 4 comes due at noon:
    // both wait for Ficha's next day, from 4:00, so the widget shows nothing
    // at noon, and card 3 at 4:00, as the longest overdue of the two, with
    // the same interval.
    @Test(
        "with the reviews a day met, the widget shows the next card at the start of Ficha's next day, and none as cards past them come due",
        .bug(id: 460))
    func theNextCardWaitsPastTheReviewsADayForTheNextDay() throws {
        var settings = ReviewSettings.defaults
        settings.reviewsADay = 2
        let placed = (1...3).map { placement(of: Int64($0), interval: .days(10), dueAt: now - 2 * 60 * 60) }
        let reviewed = placed.prefix(2).map { entry in
            ReviewLogEntry(
                cardID: entry.cardID, kind: .review(.good), answeredAt: now - 60 * 60, responseTime: .seconds(3),
                trigger: .reviewNow, uuid: UUID(), answeredEntry: entry.uuid)
        }
        let atNoon = placement(of: 4, interval: .days(10), dueAt: now + 3 * 60 * 60)
        let cards = CardsInReviews((1...4).map { card(Int64($0)) }, log: placed + reviewed + [atNoon])

        let timeline = try settings.nextWayTimeline(cards: cards, from: now, calendar: calendar)

        let fourOClock = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 29, hour: 4)))
        #expect(timeline.entries.map(\.date) == [now, fourOClock])
        #expect(
            timeline.entries.map(\.nextWay) == [
                .comesAt(fourOClock), .waiting(CardWay(cardID: 3, way: .frontFirst), isNew: false),
            ])
    }

    /// The placement an import gave the card with the id `id`, a day before
    /// the test's time, graduated with `interval` and Anki's starting ease,
    /// due at `due`.
    private func placement(of id: Int64, interval: Duration, dueAt due: Date) -> ReviewLogEntry {
        ReviewLogEntry(
            placing: id, on: Placement(interval: interval, due: due, ease: 2.5), at: now - 24 * 60 * 60, uuid: UUID())
    }
}

/// The card with the id `id`, in Lucas's reviews, one way, in Default,
/// made as 1970 began.
private func card(_ id: Int64) -> TimelineCard {
    (id, .inReviews, [""], false, Date(timeIntervalSince1970: 0))
}

/// A card as `CardsInReviews` takes it.
private typealias TimelineCard = (
    id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date
)
