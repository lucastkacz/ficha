import FichaCore
import Foundation
import Testing

/// Tests on the spans a new card waits after each answer, as the Welcome
/// page's step on what each answer does shows them (ADR 0056, #664): the
/// scheduler's, each answer coming the moment the card falls due, before the
/// fuzz.
struct NewCardSpansTests {
    /// What the Welcome page's step answers: Got it three times, then
    /// Forgot.
    let answered: [Rating] = [.good, .good, .good, .again]

    @Test(
        "a new card answered Got it three times and then Forgot waits the second learning step, two graduated intervals, each longer, and the relearning step",
        .bug(id: 664))
    func gotItThreeTimesThenForgot() throws {
        let spans = try Scheduler.newInstall.spans(ofANewCardAnswered: answered)

        #expect(spans.count == 4)
        guard spans.count == 4 else { return }
        #expect(spans[0] == .hours(4))
        #expect(spans[1].isWholeDaysForTest && spans[1] >= .days(1))
        #expect(spans[2].isWholeDaysForTest && spans[2] > spans[1])
        #expect(spans[3] == .hours(1))
    }

    @Test("the spans follow the scheduler's steps", .bug(id: 664))
    func theSpansFollowTheSteps() throws {
        let other = try scheduler(learningSteps: [.minutes(30), .hours(2)], relearningSteps: [.minutes(20)])

        let spans = try other.spans(ofANewCardAnswered: answered)

        #expect(spans.first == .hours(2))
        #expect(spans.last == .minutes(20))
    }

    @Test("the graduated spans stop at the longest interval", .bug(id: 664))
    func theSpansStopAtTheLongestInterval() throws {
        let short = try scheduler(desiredRetention: 0.85, longestIntervalInDays: 3)

        let spans = try short.spans(ofANewCardAnswered: answered)

        try #require(spans.count == 4)
        #expect(spans[1] <= .days(3))
        #expect(spans[2] == .days(3))
    }

    // Generated cases: 200 cards, each with its own first entry, which seeds
    // the fuzz, from the fixtures' fixed IDs, so a failure reproduces. Each
    // card is answered as the step answers, each answer the span before it
    // after the last, so FSRS works from the same days; its graduated
    // intervals are fuzzed around the step's spans, which they straddle.
    @Test("the spans are those a review log sets, before the fuzz", .bug(id: 664))
    func theSpansAreTheLogsBeforeTheFuzz() throws {
        let scheduler = Scheduler.newInstall
        let spans = try scheduler.spans(ofANewCardAnswered: answered)
        try #require(spans.count == answered.count)

        var set: [[Duration]] = []
        for card in 0..<200 {
            var time = start + Double(card) * 7 * minute
            var log: [ReviewLogEntry] = []
            var intervals: [Duration] = []
            for (rating, span) in zip(answered, spans) {
                let kept = try scheduler.preview(of: wayOne, after: log, at: time)[rating]
                let last = log.max { $0.precedes($1) }
                log.append(review(rating, at: time, keeping: kept, answering: last?.uuid))
                intervals.append(kept)
                time += span.timeInterval
            }
            set.append(intervals)
        }

        for (index, span) in spans.enumerated() {
            let column = set.map { $0[index] }
            #expect(column.min() ?? .zero <= span, "answer \(index + 1): every card waits longer than \(span)")
            #expect(column.max() ?? .zero >= span, "answer \(index + 1): every card waits less than \(span)")
            let reach = max(Duration.days(2), span * 0.2)
            #expect(column.allSatisfy { abs(($0 - span).timeInterval) <= reach.timeInterval })
        }
        // The learning and relearning steps aren't fuzzed.
        #expect(set.allSatisfy { $0[0] == spans[0] && $0[3] == spans[3] })
    }
}

extension Duration {
    /// Whether this span is a whole number of days.
    fileprivate var isWholeDaysForTest: Bool {
        let (seconds, attoseconds) = components
        return seconds % Int64(day) == 0 && attoseconds == 0
    }
}
