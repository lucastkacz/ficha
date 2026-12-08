import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on How fast?'s and Up next's scripts (ADR 0062, #709): the days
/// new cards come in, on the line of the day's scene, as the queue's finish
/// dates say them, from the pace given to it.
struct SettingsNewCardsSceneTests {
    let calendar: Calendar

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
    }

    /// Ficha's defaults, at `pace`.
    func settings(_ pace: Pace) -> ReviewSettings {
        var settings = ReviewSettings.defaults
        settings.newCardsPerDay = pace.newCardsPerDay
        return settings
    }

    @Test("How fast?: new cards come each day by the pace, and the deck is met sooner or later", .bug(id: 709))
    func howFast() {
        let steady = SettingsNewCardsScene(.howFast, settings: settings(.steady), calendar: calendar)
        let chill = SettingsNewCardsScene(.howFast, settings: settings(.chill), calendar: calendar)
        let faster = SettingsNewCardsScene(.howFast, settings: settings(.faster), calendar: calendar)

        #expect(steady.newCardsPerDay == 2)
        #expect(steady.decks.map(\.newCards) == [8])
        #expect(steady.days.map(\.cards) == [[2], [2], [2], [2]])
        #expect(steady.decks.map(\.metOnDay) == [3])
        #expect(chill.days.count == 8)
        #expect(chill.decks.map(\.metOnDay) == [7])
        #expect(faster.days.map(\.cards) == [[4], [4]])
        #expect(faster.decks.map(\.metOnDay) == [1])
        // The line shows the days, and a day past the last.
        #expect(steady.shows == 5)
        #expect(faster.shows == 4)
    }

    @Test("Up next: new cards come from the first deck, and from the next once it's met", .bug(id: 709))
    func upNext() {
        let scene = SettingsNewCardsScene(.upNext, settings: settings(.steady), calendar: calendar)

        #expect(scene.decks.map(\.newCards) == [3, 5])
        #expect(scene.days.map(\.cards) == [[2, 0], [1, 1], [0, 2], [0, 2]])
        #expect(scene.decks.map(\.metOnDay) == [1, 3])
    }

    @Test("its line sweeps the days, bringing each day's cards and each deck met in turn", .bug(id: 709))
    func frames() {
        let scene = SettingsNewCardsScene(.upNext, settings: settings(.steady), calendar: calendar)

        #expect(scene.frame(at: 0.2).shown == 0)
        #expect(scene.frame(at: 0.2).met == 0)
        #expect(scene.stillFrame.shown == 4)
        #expect(scene.stillFrame.met == 2)
        #expect(scene.stillFrame == scene.frame(at: 7.5))
        // Past the second of five days' marks, before the third: the first
        // deck met on the second.
        let half = scene.frame(at: 0.3 + 6.5 * 0.45)
        #expect(half.shown == 2)
        #expect(half.met == 1)
        #expect(scene.frame(at: 8.2) == scene.frame(at: 0.2))
    }

    @Test("How fast?'s line sweeps its days, and holds still on the deck met", .bug(id: 709))
    func howFastFrames() {
        let scene = SettingsNewCardsScene(.howFast, settings: settings(.steady), calendar: calendar)

        #expect(scene.frame(at: 0.2).shown == 0)
        #expect(scene.frame(at: 0.2).met == 0)
        #expect(scene.stillFrame.shown == 4)
        #expect(scene.stillFrame.met == 1)
        #expect(scene.stillFrame == scene.frame(at: 7.5))
        let half = scene.frame(at: 0.3 + 6.5 * 0.45)
        #expect(half.shown == 2)
        #expect(half.met == 0)
    }
}
