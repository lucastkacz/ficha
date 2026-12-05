import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on how the Welcome page's step on what each answer does rounds a
/// span to a word (ADR 0056, #664): minutes under an hour, hours under a
/// day, days under a month, months under a year, then years, a month being
/// a twelfth of a year of 365 days, as Anki counts it.
struct RoundedSpanTests {
    @Test(
        "a span rounds to minutes, hours, days, months or years, whichever its rounded count reaches",
        .bug(id: 664),
        arguments: [
            (Duration.seconds(20), RoundedSpan.minutes(1)),
            (.seconds(10 * 60), .minutes(10)),
            (.seconds(59 * 60), .minutes(59)),
            (.seconds(60 * 60), .hours(1)),
            (.seconds(150 * 60), .hours(3)),
            (.seconds(4 * 60 * 60), .hours(4)),
            (.seconds(23 * 60 * 60 + 40 * 60), .days(1)),
            (.seconds(5 * 86_400), .days(5)),
            (.seconds(29 * 86_400), .days(29)),
            (.seconds(30 * 86_400), .months(1)),
            (.seconds(45 * 86_400), .months(1)),
            (.seconds(46 * 86_400), .months(2)),
            (.seconds(300 * 86_400), .months(10)),
            (.seconds(360 * 86_400), .years(1)),
            (.seconds(800 * 86_400), .years(2)),
        ])
    func roundsToItsWord(span: Duration, words: RoundedSpan) {
        #expect(RoundedSpan(span) == words)
    }
}
