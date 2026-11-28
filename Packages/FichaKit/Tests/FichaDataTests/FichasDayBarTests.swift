import FichaCore
import FichaData
import Testing

/// Tests on Settings' active hours across midnight and the bar of Ficha's
/// day under their menus (ADR 0045, #565): what the menus offer, where the
/// bar shows the hours and which hours mark it, when it warns that they
/// pass the start of Ficha's day, and the button that starts the day where
/// they end.
struct FichasDayBarTests {
    /// The default settings, with active hours from `start` to `end` and
    /// Ficha's day starting at `day`.
    func settings(from start: Int, to end: Int, dayAt day: Int = 4) throws -> ReviewSettings {
        var settings = ReviewSettings.defaults
        settings.activeHours = try #require(ActiveHours(from: start, to: end))
        settings.dayStartsAtHour = day
        return settings
    }

    @Test("the bar holds active hours from 20 to 3 whole, in Ficha's day from 4 to 4, with no warning", .bug(id: 565))
    func hoursFrom20To3FitInTheDay() throws {
        let bar = FichasDayBar(try settings(from: 20, to: 3))

        #expect(bar.dayStartsAtHour == 4)
        #expect(bar.spans == [FichasDayBar.Span(from: 16, to: 23)])
        #expect(
            bar.stretches == [
                FichasDayBar.Stretch(hours: 16, filled: false), FichasDayBar.Stretch(hours: 7, filled: true),
                FichasDayBar.Stretch(hours: 1, filled: false),
            ])
        #expect(bar.marks == [4, 10, 16, 22, 4])
        #expect(bar.offeredDayStart == nil)
    }

    @Test(
        "the bar shows active hours from 22 to 6 split at its ends, and offers to start the day at 6",
        .bug(id: 565))
    func hoursFrom22To6PassTheDaysStart() throws {
        let bar = FichasDayBar(try settings(from: 22, to: 6))

        #expect(bar.spans == [FichasDayBar.Span(from: 0, to: 2), FichasDayBar.Span(from: 18, to: 24)])
        #expect(
            bar.stretches == [
                FichasDayBar.Stretch(hours: 2, filled: true), FichasDayBar.Stretch(hours: 16, filled: false),
                FichasDayBar.Stretch(hours: 6, filled: true),
            ])
        #expect(bar.marks == [4, 10, 16, 22, 4])
        #expect(bar.offeredDayStart == 6)
    }

    @Test("the bar's button starts Ficha's day at 6, where active hours from 22 to 6 end", .bug(id: 565))
    func theButtonStartsTheDayWhereTheHoursEnd() throws {
        let started = FichasDayBar(try settings(from: 22, to: 6)).startingTheDay(try settings(from: 22, to: 6))
        let bar = FichasDayBar(started)

        #expect(started.dayStartsAtHour == 6)
        #expect(started.activeHours == ActiveHours(from: 22, to: 6))
        #expect(bar.spans == [FichasDayBar.Span(from: 16, to: 24)])
        #expect(bar.offeredDayStart == nil)
    }

    // Every pair of hours, with the day at every hour: the bar fills as many
    // hours as the active hours hold, at the hours they are, and warns just
    // when the day would start inside them.
    @Test(
        "for any active hours and start of the day, the bar fills their hours, warning when the day starts inside them",
        .bug(id: 565))
    func theBarFillsTheActiveHoursForEveryCase() throws {
        for start in 0...23 {
            for end in 1...24 where end != start {
                for day in 0...23 {
                    let settings = try settings(from: start, to: end, dayAt: day)
                    let bar = FichasDayBar(settings)
                    let filled = bar.spans.flatMap { Array($0.from..<$0.to) }.map { ($0 + day) % 24 }
                    let inside = settings.activeHours.contains(day) && start != day

                    #expect(Set(filled) == Set((0...23).filter(settings.activeHours.contains)))
                    #expect(filled.count == Set(filled).count)
                    #expect(bar.stretches.map(\.hours).reduce(0, +) == 24)
                    #expect(bar.stretches.filter(\.filled).map(\.hours).reduce(0, +) == filled.count)
                    #expect(bar.spans.count == (inside ? 2 : 1))
                    #expect(bar.offeredDayStart == (inside ? end % 24 : nil))
                    #expect(FichasDayBar(bar.startingTheDay(settings)).offeredDayStart == nil)
                }
            }
        }
    }

    @Test("End at offers every hour but Start at's, and says the next day for those before it", .bug(id: 565))
    func endAtSaysTheNextDay() throws {
        let menus = ActiveHoursMenus(try #require(ActiveHours(from: 20, to: 3)))

        #expect(menus.starts == Array(0...23).filter { $0 != 3 })
        #expect(menus.ends.map(\.hour) == Array(1...24).filter { $0 != 20 })
        #expect(menus.ends.filter(\.nextDay).map(\.hour) == Array(1...19))
    }

    @Test("active hours stored as 20 and 3 read back across midnight, and 9 and 22 read as before", .bug(id: 565))
    func storedHoursReadBack() throws {
        #expect(ActiveHours(stored: [20, 3]) == ActiveHours(from: 20, to: 3))
        #expect(ActiveHours(stored: [9, 22]) == ActiveHours(from: 9, to: 22))
        #expect(try #require(ActiveHours(from: 20, to: 3)).stored == [20, 3])
        for unreadable in [[5, 5], [9], [24, 3], [9, 0], [9, 22, 1]] {
            #expect(ActiveHours(stored: unreadable) == nil, "\(unreadable)")
        }
    }
}
