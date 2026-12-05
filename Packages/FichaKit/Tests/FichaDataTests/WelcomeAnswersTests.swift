import FichaCore
import Foundation
import Testing

@testable import FichaData

/// Tests on the Welcome page's step on what each answer does (ADR 0056,
/// #664), apart from the page's: its stops when two spans round to the same
/// word, and the page passing the step when its spans couldn't be worked out.
struct WelcomeAnswersTests {
    @Test(
        "two hops whose spans round to the same word land on the same stop, which the line of time has once",
        .bug(id: 664))
    func twoHopsOnTheSameStop() throws {
        let scheduler = try #require(
            Scheduler(
                learningSteps: [.seconds(30 * 60), .seconds(60 * 60)], relearningSteps: [.seconds(60 * 60)],
                desiredRetention: 0.85, longestIntervalInDays: 36_500, parameters: []))

        let answers = try WelcomeAnswers(scheduler: scheduler)

        #expect(answers.hops.first?.words == .hours(1))
        #expect(answers.hops.last?.words == .hours(1))
        #expect(answers.hops.first?.stop == 1)
        #expect(answers.hops.last?.stop == 1)
        #expect(answers.stops.count == 3)
        #expect(answers.stops.first == .hours(1))
        #expect(Set(answers.stops).count == answers.stops.count)
    }

    // The page as it opens when the scheduler couldn't work out the step's
    // spans, which openWelcomePage logs: with no step on what each answer
    // does, which its Next passes.
    @Test("with no step on what each answer does, the Welcome page's first Next goes on to the decks", .bug(id: 664))
    func withoutTheAnswersNextGoesOnToTheDecks() throws {
        let clock = ManualTimeSource(now: Date(timeIntervalSince1970: 1_760_000_000))
        let engine = try Engine(location: .inMemory, time: clock)
        var page = engine.openWelcomePage(
            AppOpening(appMayStartAtLogin: true, isSetUp: false, startsAtLogin: false, launch: .byHand),
            fichaDecks: [:], settings: .defaults)
        page.answers = nil

        page.goOn()

        #expect(page.step == .start)
    }
}
