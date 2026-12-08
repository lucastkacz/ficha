import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the day's scene and When Ficha shows up's seven scripts (ADR
/// 0062, #708): the appearances the planner brings in the scene's day, from
/// a setting's value given to it, where the line sweeping the day stands at
/// moments of the loop, and the still frame. At the defaults, active hours
/// are 9:00 to 22:00 and Ficha's day starts at 4:00, so 9:00 is 5/24 of it.
struct SettingsDaySceneTests {
    let calendar: Calendar

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
    }

    /// Whether `share`, of the day, is `hours` into it.
    private func isAt(_ share: Double?, hours: Double) -> Bool {
        guard let share else { return false }
        return abs(share * 24 - hours) < 1e-6
    }

    /// Whether `callout` is a span from `from` to `to` hours into the day,
    /// `length` long.
    private func isSpan(_ callout: SettingsDayScene.Callout, from: Double, to: Double, length: Duration) -> Bool {
        guard case .span(let start, let end, let spanLength) = callout else { return false }
        return isAt(start, hours: from) && isAt(end, hours: to) && spanLength == length
    }

    @Test("all the settings of When Ficha shows up name the day's animation, and the bar of Ficha's day none", .bug(id: 708))
    func theSevenNameTheDay() {
        let scripts: [SettingsRow: DayScript] = [
            .activeHoursStart: .startAt, .activeHoursEnd: .endAt, .separation: .apart,
            .cardsPerAppearance: .cardsPerAppearance, .reviewsADay: .reviewsADay, .lookAhead: .bringAlong,
            .waitAfterWaking: .afterWaking,
        ]

        for (row, script) in scripts {
            #expect(row.animation == .animation(.day(script)), "\(row)")
        }
        #expect(SettingsRow.fichasDay.animation == .holdsNoSetting)
    }

    @Test(
        "Start at's script brings no appearance before the hour: cards due earlier wait for it, and the line passes them in turn",
        .bug(id: 708))
    func startAt() throws {
        let scene = try SettingsDayScene(.startAt, settings: .defaults, calendar: calendar)

        #expect(scene.appearances.map(\.cards) == [3, 2])
        #expect(isAt(scene.appearances.first?.at, hours: 5))
        #expect(isAt(scene.appearances.last?.at, hours: 9))
        #expect(scene.callout == .hour(9, at: 5.0 / 24))
        #expect(scene.shows == 0...1)
        #expect(scene.frame(at: 0.3).shown == 0)
        #expect(scene.frame(at: 0.3).now == 0)
        let past9 = scene.frame(at: 0.3 + 6.5 * 6 / 24)
        #expect(past9.shown == 1)
        #expect(past9.reviews == 3)
        #expect(scene.frame(at: 8.3) == scene.frame(at: 0.3))
        #expect(scene.stillFrame == SettingsDayScene.Frame(now: 1, shown: 2, reviews: 5, showsWaiting: true))
    }

    @Test("End at's script stops at the hour, and a card due after it waits for the next day", .bug(id: 708))
    func endAt() throws {
        let scene = try SettingsDayScene(.endAt, settings: .defaults, calendar: calendar)

        #expect(scene.appearances.map(\.cards) == [2])
        #expect(isAt(scene.appearances.first?.at, hours: 16))
        #expect(scene.waitingForNextDay == 2)
        #expect(scene.callout == .hour(22, at: 18.0 / 24))
        #expect(!scene.frame(at: 3).showsWaiting)
        #expect(scene.stillFrame.showsWaiting)
    }

    @Test("End at's script draws active hours that cross midnight as they are, ending the next day", .bug(id: 708))
    func endAtAcrossMidnight() throws {
        var settings = ReviewSettings.defaults
        settings.activeHours = try #require(ActiveHours(from: 20, to: 3))

        let scene = try SettingsDayScene(.endAt, settings: settings, calendar: calendar)

        #expect(scene.bar.spans == [FichasDayBar.Span(from: 16, to: 23)])
        #expect(scene.callout == .hour(3, at: 23.0 / 24))
        #expect(isAt(scene.appearances.first?.at, hours: 21))
        #expect(scene.waitingForNextDay == 2)
    }

    @Test("At least this long apart's script brings a second appearance no sooner than that long after the first", .bug(id: 708))
    func apart() throws {
        var settings = ReviewSettings.defaults
        settings.separation = .seconds(45 * 60)

        let scene = try SettingsDayScene(.apart, settings: settings, calendar: calendar)

        #expect(scene.appearances.map(\.cards) == [5, 1])
        #expect(isAt(scene.appearances.first?.at, hours: 7))
        #expect(isAt(scene.appearances.last?.at, hours: 7.75))
        #expect(isSpan(scene.callout, from: 7, to: 7.75, length: .seconds(45 * 60)))
        #expect(scene.shows == 6.0 / 24...9.0 / 24)
    }

    @Test("Cards per appearance's script brings that many, and the next card waits for the next appearance", .bug(id: 708))
    func cardsPerAppearance() throws {
        var settings = ReviewSettings.defaults
        settings.cardsPerAppearance = 3

        let scene = try SettingsDayScene(.cardsPerAppearance, settings: settings, calendar: calendar)

        #expect(scene.appearances.map(\.cards) == [3, 2])
        #expect(scene.callout == .cards(3, at: 8.0 / 24))
    }

    @Test("Reviews a day's script counts reviews up to the limit, and those past it wait for the next day", .bug(id: 708))
    func reviewsADay() throws {
        let limited = try SettingsDayScene(.reviewsADay, settings: .defaults, calendar: calendar)
        var settings = ReviewSettings.defaults
        settings.reviewsADay = nil
        let unlimited = try SettingsDayScene(.reviewsADay, settings: settings, calendar: calendar)

        #expect(limited.appearances.map(\.cards) == [5, 5, 5, 5])
        #expect(limited.appearances.map(\.reviews) == [5, 10, 15, 20])
        #expect(limited.waitingForNextDay == 4)
        #expect(limited.callout == .reviews(limit: 20))
        #expect(limited.stillFrame.reviews == 20)
        #expect(unlimited.appearances.map(\.cards) == [5, 5, 5, 5, 4])
        #expect(unlimited.waitingForNextDay == 0)
        #expect(unlimited.callout == .reviews(limit: nil))
    }

    @Test("Bring along's script brings a card due that soon in the same appearance, and with none, in another", .bug(id: 708))
    func bringAlong() throws {
        let along = try SettingsDayScene(.bringAlong, settings: .defaults, calendar: calendar)
        var settings = ReviewSettings.defaults
        settings.lookAhead = .zero
        let none = try SettingsDayScene(.bringAlong, settings: settings, calendar: calendar)

        #expect(along.appearances.map(\.cards) == [2])
        #expect(isSpan(along.callout, from: 10, to: 10 + 20.0 / 60, length: .seconds(20 * 60)))
        #expect(none.appearances.map(\.cards) == [1, 1])
    }

    @Test("After the Mac wakes' script waits that long after the Mac wakes before the appearance", .bug(id: 708))
    func afterWaking() throws {
        var settings = ReviewSettings.defaults
        settings.waitAfterWaking = .seconds(5 * 60)

        let scene = try SettingsDayScene(.afterWaking, settings: settings, calendar: calendar)

        #expect(scene.asleep == 11.0 / 24...12.0 / 24)
        #expect(scene.appearances.map(\.cards) == [1])
        #expect(isAt(scene.appearances.first?.at, hours: 12 + 5.0 / 60))
        #expect(isSpan(scene.callout, from: 12, to: 12 + 5.0 / 60, length: .seconds(5 * 60)))
    }
}
