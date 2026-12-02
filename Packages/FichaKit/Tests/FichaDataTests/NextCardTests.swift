import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on when the next card comes, as the review panel's end and the menu
/// say it (ADR 0052, #601): from the first appearance the Mac's plan brings,
/// out of every way, given the last closing, today's when it falls before
/// Ficha's day ends, at 4:00 (ADR 0045). They run with the default
/// settings, active hours from 9 to 22, unless a test gives hours that cross
/// midnight, and Steady's two new cards a day, in Buenos Aires, from 9 in
/// the morning of Wednesday the 14th, with engines in memory.
/// `mockups/tools/check-engine.js` copies these cases into the web mocks'
/// toy engine: run it after changing one (`mockups/README.md`).
struct NextCardTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let settings = ReviewSettings.defaults

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Serendipia, met at 9:00, is due at 10:00, and no other card waits.
    @Test(
        "with the next appearance before Ficha's day ends, the next card comes around its time",
        .bug(id: 601))
    func theNextCardComesAroundTheNextAppearance() throws {
        let serendipia = try newCard("serendipia", in: engine)
        try engine.meet(serendipia)

        #expect(try engine.nextCardComing(settings) == .around(try at(10, 0)))
    }

    // Ubuntu and petricor, the day's two new cards, were met at 21:00, easy,
    // so nothing is due for days, and serendipia waits for Ficha's next day,
    // from 4:00, and then for its active hours, from 9:00.
    @Test(
        "with the next appearance in Ficha's next day, it's all for today, with more tomorrow from the start of its active hours",
        .bug(id: 601))
    func aNextAppearanceTomorrowIsAllForToday() throws {
        try meetTheDaysTwo(at: try at(21, 0), leavingANewCard: true)

        #expect(try engine.nextCardComing(settings) == .tomorrow(from: try at(9, 0, day: 15)))
    }

    // At 3:30 on Thursday the 15th, Ficha's day is still Wednesday's, which
    // ends at 4:00: 9:00 that morning is in Ficha's next day, not today's,
    // though the clock's day is the same.
    @Test("at 3:30, an appearance at 9:00 is the next day's", .bug(id: 601))
    func atHalfPastThreeAnAppearanceAtNineIsTheNextDays() throws {
        try meetTheDaysTwo(at: try at(21, 0), leavingANewCard: true)

        time.move(to: try at(3, 30, day: 15))

        #expect(try engine.nextCardComing(settings) == .tomorrow(from: try at(9, 0, day: 15)))
    }

    // With active hours from 22 to 6, ubuntu and petricor, the day's two new
    // cards, were met at 23:00, easy, and serendipia waits for Ficha's next
    // day, which starts at 4:00, inside those hours, so it may come then.
    @Test(
        "with active hours from 22 to 6, once the day's two new cards were met at 23:00, it's all for today, with more tomorrow from 4:00, when Ficha's next day starts",
        .bug(id: 601))
    func hoursPastTheDaysStartBringMoreFromItsStart() throws {
        var pastTheDay = settings
        pastTheDay.activeHours = try #require(ActiveHours(from: 22, to: 6))
        try meetTheDaysTwo(at: try at(23, 0), leavingANewCard: true)

        #expect(try engine.nextCardComing(pastTheDay) == .tomorrow(from: try at(4, 0, day: 15)))
    }

    // With active hours from 20 to 3, ubuntu and petricor were met at 2:00
    // on Thursday the 15th, easy, still tonight by Ficha's day, which ends
    // at 4:00, so serendipia waits for the next night's active hours, from
    // 20:00 that Thursday, not for the night after.
    @Test(
        "with active hours from 20 to 3, once tonight's two new cards were met at 2:00, it's all for today, with more tomorrow from 20:00 that evening",
        .bug(id: 601))
    func hoursPastMidnightBringMoreTheNextNight() throws {
        var night = settings
        night.activeHours = try #require(ActiveHours(from: 20, to: 3))
        try meetTheDaysTwo(at: try at(2, 0, day: 15), leavingANewCard: true)

        #expect(try engine.nextCardComing(night) == .tomorrow(from: try at(20, 0, day: 15)))
    }

    // Ubuntu and petricor, met easy at 21:00, are due again days later, and
    // no new card is left.
    @Test(
        "with the next appearance in a day after Ficha's next one, it's all for today, and no more tomorrow",
        .bug(id: 601))
    func aNextAppearanceDaysLaterIsAllForTodayAlone() throws {
        try meetTheDaysTwo(at: try at(21, 0), leavingANewCard: false)

        #expect(try engine.nextCardComing(settings) == .notToday)
    }

    // A flagged card waits in its deck, to be fixed, and comes in no
    // appearance until Lucas fixes it.
    @Test("with no appearance planned, it's all for now", .bug(id: 601))
    func noAppearancePlannedIsAllForNow() throws {
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.flag(ubuntu.id, note: note("Falta decir de dónde viene"))

        #expect(try engine.nextCardComing(settings) == .allForNow)
    }

    // Serendipia's front-first way, met at 9:00 and good at 10:00, is due at
    // 14:00; its back-first way, met at 10:00, at 11:00. The iPhone's plan,
    // front first alone, would say 14:00.
    @Test(
        "the Mac's next card comes with a back-first way due before any front-first one",
        .bug(id: 601))
    func aBackFirstWayDueFirstIsTheNextCard() throws {
        let serendipia = try newCard("serendipia", in: engine)
        try engine.meet(serendipia)
        time.move(to: try at(10, 0))
        try engine.review(serendipia, .good)
        try engine.setBothWays(true, of: [serendipia.id])
        try engine.meet(serendipia, way: .backFirst)

        #expect(try engine.nextCardComing(settings) == .around(try at(11, 0)))
    }

    // Ubuntu and serendipia, met at 9:00, are due at 10:00; an appearance
    // brings ubuntu alone, which Lucas answers, and closes at 10:00, so
    // serendipia waits for the separation.
    @Test(
        "the menu's next card waits the separation after the last appearance that closed",
        .bug(id: 601))
    func theMenusNextCardWaitsAfterTheLastClosing() throws {
        let ubuntu = try newCard("ubuntu", in: engine)
        let serendipia = try newCard("serendipia", in: engine)
        try engine.meet(ubuntu)
        try engine.meet(serendipia)
        time.move(to: try at(10, 0))
        var panel = try engine.openPanel(.appearance, with: [.review(ubuntu)], settings: settings)
        try panel.answer(.review(.good), responseTime: .seconds(3))
        panel.close(.byLucas)

        #expect(try engine.nextCardComing(settings) == .around(try at(10, 30)))
    }

    // Serendipia, met at 9:00, is due at 10:00, which Review now's title
    // counts then.
    @Test(
        "the menu's line says when the next card comes while no card waits, and there's no line while Review now counts some",
        .bug(id: 601))
    func theMenuSaysNothingWhileCardsWait() throws {
        let serendipia = try newCard("serendipia", in: engine)
        try engine.meet(serendipia)
        let beforeItsDue = try engine.nextCardComing(settings).menuLine(due: engine.progress(settings).due)

        time.move(to: try at(10, 0))
        let dueNow = try engine.progress(settings).due
        let whileItWaits = try engine.nextCardComing(settings).menuLine(due: dueNow)

        #expect(beforeItsDue == .around(try at(10, 0)))
        #expect(dueNow == 1)
        #expect(whileItWaits == nil)
    }

    /// Makes ubuntu and petricor, and serendipia too when `leavingANewCard`,
    /// and meets the first two at `time`, answered easy, so they're the day's
    /// two new cards at Steady, due again days later.
    private func meetTheDaysTwo(at time: Date, leavingANewCard: Bool) throws {
        let met = try ["ubuntu", "petricor"].map { try newCard($0, in: engine) }
        if leavingANewCard {
            try newCard("serendipia", in: engine)
        }
        self.time.move(to: time)
        for card in met {
            try engine.record(
                .review(.easy), of: card.id, responseTime: .seconds(8), trigger: .reviewNow, settings: .defaults)
        }
    }

    /// A time of day on a day in October 2026 by the tests' calendar: the
    /// 14th, unless another day is given.
    private func at(_ hour: Int, _ minute: Int, day: Int = 14) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute)))
    }
}
