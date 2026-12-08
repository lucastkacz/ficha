import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the card over time's scene and its six scripts (ADR 0062,
/// #710): a card's intervals as the scheduler gives them, with the
/// setting's value given to it, and where the scene stands at moments of
/// its loop.
struct SettingsCardSceneTests {
    /// Ficha's defaults, with `scheduler` in place of theirs.
    func settings(_ scheduler: Scheduler? = nil, forgottenOftenAfter: Int? = 8) -> ReviewSettings {
        var settings = ReviewSettings.defaults
        if let scheduler {
            settings.scheduler = scheduler
        }
        settings.forgottenOftenAfter = forgottenOftenAfter
        return settings
    }

    /// The scheduler with these steps, desired retention and longest
    /// interval.
    func scheduler(
        learning: [Duration] = [.seconds(3_600), .seconds(14_400)], relearning: [Duration] = [.seconds(3_600)],
        retention: Double = 0.85, longest: Int = 36_500
    ) throws -> Scheduler {
        try #require(
            Scheduler(
                learningSteps: learning, relearningSteps: relearning, desiredRetention: retention,
                longestIntervalInDays: longest, parameters: []))
    }

    @Test(
        "every script's intervals are the scheduler's for the answers it plays, with the setting's value",
        .bug(id: 710))
    func theSchedulersIntervals() throws {
        let settings = settings(try scheduler(learning: [.seconds(600), .seconds(3_600), .seconds(14_400)]))

        for script in CardScript.allCases {
            let scene = try SettingsCardScene(script, settings: settings)
            let spans = try settings.scheduler.spans(ofANewCardAnswered: scene.hops.map(\.rating))
            #expect(!scene.hops.isEmpty, "\(script)")
            #expect(scene.hops.map(\.span) == spans, "\(script)")
        }
    }

    @Test("Learning steps: a new card's Got its hop along the steps, then to days", .bug(id: 710))
    func learningSteps() throws {
        let scene = try SettingsCardScene(.learningSteps, settings: settings())

        #expect(scene.hops.allSatisfy { $0.rating == .good })
        #expect(scene.hops.first?.stage == .learning)
        #expect(scene.hops.last?.stage == .graduated)
        for hop in scene.hops {
            #expect((hop.stage == .graduated) == (hop.span >= .seconds(86_400)))
        }
        // With no steps, the first Got it graduates it.
        let none = try SettingsCardScene(.learningSteps, settings: settings(try scheduler(learning: [])))
        #expect(none.hops.allSatisfy { $0.stage == .graduated })
    }

    @Test("Relearning steps: a forgotten card comes back at the relearning step, then to days again", .bug(id: 710))
    func relearningSteps() throws {
        let scene = try SettingsCardScene(.relearningSteps, settings: settings())

        let lapse = try #require(scene.hops.firstIndex { $0.rating == .again })
        #expect(scene.hops[..<lapse].contains { $0.stage == .graduated })
        #expect(scene.hops[lapse].stage == .relearning)
        #expect(scene.hops[lapse].span == .seconds(3_600))
        #expect(scene.hops[lapse].lapses == 1)
        #expect(scene.hops.last?.stage == .graduated)
        #expect(scene.hops.last?.lapses == 1)
    }

    @Test("Desired retention: higher means shorter intervals, lower longer ones", .bug(id: 710))
    func desiredRetention() throws {
        let scene = try SettingsCardScene(.desiredRetention, settings: settings(try scheduler(retention: 0.85)))

        #expect(scene.retention == 0.85)
        let compared = try #require(scene.comparedRetention)
        #expect(compared > 0.85)
        #expect(scene.compared.count == scene.hops.count)
        #expect(scene.compared.map(\.rating) == scene.hops.map(\.rating))
        let last = try #require(scene.hops.last)
        let comparedLast = try #require(scene.compared.last)
        #expect(comparedLast.span < last.span)
        // At the top, it compares with a lower one, whose intervals are longer.
        let top = try SettingsCardScene(.desiredRetention, settings: settings(try scheduler(retention: 0.99)))
        let topCompared = try #require(top.comparedRetention)
        let topComparedLast = try #require(top.compared.last)
        let topLast = try #require(top.hops.last)
        #expect(topCompared < 0.99)
        #expect(topComparedLast.span > topLast.span)
    }

    @Test("Longest interval: the intervals grow up to the limit, and stay there", .bug(id: 710))
    func longestInterval() throws {
        let scene = try SettingsCardScene(.longestInterval, settings: settings(try scheduler(longest: 10)))

        #expect(scene.longest == .seconds(10 * 86_400))
        #expect(scene.hops.allSatisfy { $0.span <= .seconds(10 * 86_400) })
        #expect(scene.hops.suffix(2).allSatisfy { $0.span == .seconds(10 * 86_400) })
        let last = try #require(scene.hops.last)
        #expect(scene.isAtTheLongest(last))
        let steps = try SettingsCardScene(.learningSteps, settings: settings())
        #expect(steps.longest == nil)
    }

    @Test("Longest interval at No limit: the intervals keep growing, with no limit drawn", .bug(id: 710))
    func longestIntervalWithNoLimit() throws {
        let scene = try SettingsCardScene(.longestInterval, settings: settings())

        #expect(scene.longest == nil)
        let spans = scene.hops.map(\.span)
        #expect(zip(spans, spans.dropFirst()).suffix(4).allSatisfy { $0 < $1 })
        let last = try #require(scene.hops.last)
        #expect(!scene.isAtTheLongest(last))
    }

    @Test("Longest interval at a hundred days: the Got its go on until two come back at it", .bug(id: 710))
    func longestIntervalAtAHundredDays() throws {
        let scene = try SettingsCardScene(.longestInterval, settings: settings(try scheduler(longest: 100)))

        #expect(scene.longest == .seconds(100 * 86_400))
        #expect(scene.hops.suffix(2).allSatisfy { $0.span == .seconds(100 * 86_400) })
        #expect(scene.hops.dropLast(2).allSatisfy { $0.span < .seconds(100 * 86_400) })
    }

    @Test(
        "Offer to flag and After forgetting it this many times: the lapses count up to the number, and the offer comes at it",
        .bug(id: 710))
    func forgottenOften() throws {
        for script in [CardScript.offerToFlag, .forgottenOftenAfter] {
            let scene = try SettingsCardScene(script, settings: settings(forgottenOftenAfter: 3))

            let lapses = scene.hops.filter { $0.rating == .again }
            #expect(lapses.map(\.lapses) == [1, 2, 3], "\(script)")
            #expect(lapses.map(\.offersToFlag) == [false, false, true], "\(script)")
            #expect(scene.flagsAfter == 3, "\(script)")
            #expect(scene.hops.last?.rating == .again, "\(script)")
        }
        // Off, the card is forgotten as often, and nothing is offered.
        let off = try SettingsCardScene(.offerToFlag, settings: settings(forgottenOftenAfter: nil))
        #expect(off.flagsAfter == nil)
        #expect(!off.hops.isEmpty)
        #expect(off.hops.allSatisfy { !$0.offersToFlag })
    }

    @Test("its hops come in turn over the loop, and still, all of them", .bug(id: 710))
    func frames() throws {
        let scene = try SettingsCardScene(.learningSteps, settings: settings())

        #expect(scene.frame(at: 0.2).shown == 0)
        #expect(scene.stillFrame.shown == scene.hops.count)
        #expect(scene.frame(at: 7.5) == scene.stillFrame)
        #expect(scene.frame(at: 3.55).shown > 0)
        #expect(scene.frame(at: 3.55).shown < scene.hops.count)
        #expect(scene.frame(at: 8.2) == scene.frame(at: 0.2))
    }

    @Test(
        "every script holds still on all its hops, and Desired retention's other hops are the scheduler's at it",
        .bug(id: 710))
    func stillFramesAndTheComparedIntervals() throws {
        let settings = settings(try scheduler())
        for script in CardScript.allCases {
            let scene = try SettingsCardScene(script, settings: settings)
            #expect(scene.stillFrame.shown == scene.hops.count, "\(script)")
            #expect(scene.frame(at: 0.2).shown == 0, "\(script)")
        }
        let scene = try SettingsCardScene(.desiredRetention, settings: settings)
        let other = try #require(scene.comparedRetention)
        let changed = try #require(settings.scheduler.changingDesiredRetention(to: other))
        let spans = try changed.spans(ofANewCardAnswered: scene.compared.map(\.rating))
        #expect(scene.compared.map(\.span) == spans)
    }
}
