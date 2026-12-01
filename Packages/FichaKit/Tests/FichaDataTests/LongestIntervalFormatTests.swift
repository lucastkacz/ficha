import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on how Advanced's Longest interval field writes and reads its days
/// (ADR 0050, #604): No limit at the scheduler's most, 36,500 days, and a
/// number below it, while the scheduler keeps its bound as it is.
struct LongestIntervalFormatTests {
    let format = LongestIntervalFormat(noLimit: "No limit", locale: Locale(identifier: "en_US"))

    @Test(
        "the longest interval's field shows 36,500 days as No limit and 3,650 as 3,650, and reads No limit back as 36,500",
        .bug(id: 604))
    func theMostReadsNoLimit() throws {
        #expect(Scheduler.longestIntervalsInDays.upperBound == 36_500)
        #expect(format.format(36_500) == "No limit")
        #expect(format.format(3_650) == "3,650")
        #expect(try format.parseStrategy.parse("No limit") == 36_500)
        #expect(try format.parseStrategy.parse(" no limit ") == 36_500)
        #expect(try format.parseStrategy.parse("3,650") == 3_650)
        #expect(throws: (any Error).self) { try format.parseStrategy.parse("forever") }
    }
}
