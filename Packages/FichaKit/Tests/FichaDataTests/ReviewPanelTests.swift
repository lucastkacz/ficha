import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the review panel while it's open: how it closes, when an
/// appearance's panel takes the keyboard, how long Lucas takes on a card, and
/// what its buttons, its keys and its ⋯ menu do, with the default settings.
/// Left untouched for 10 minutes, the panel closes on its own, and its end
/// 5 or 10 seconds after it shows (ADR 0050); an appearance's panel takes
/// the keyboard once Lucas has been idle for 5 seconds.
struct ReviewPanelTests {
    let calendar: Calendar
    let time: ManualTimeSource
    /// The steady clock the panel times Lucas on.
    let clock = ManualClock()
    let engine: Engine
    let settings = ReviewSettings.defaults

    init() throws {
        calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    @Test("a panel left untouched for 10 minutes closes on its own, which counts as a snooze")
    func anUntouchedPanelClosesOnItsOwn() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.appearance, with: [.new(serendipia)], settings: settings)

        time.advance(by: minutes(10) - 1)
        panel.closeIfUntouched()
        #expect(panel.outcome == nil)
        time.advance(by: 1)
        panel.closeIfUntouched()

        #expect(panel.outcome == .autoClosed)
        #expect(try engine.appearanceLog().map(\.outcome) == [.autoClosed])
        #expect(try engine.standing(of: serendipia.id, with: settings.scheduler) == .new)
    }

    @Test("doing something in the panel keeps it open for another 10 minutes")
    func touchingThePanelKeepsItOpen() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.appearance, with: [.new(serendipia)], settings: settings)

        time.advance(by: minutes(5))
        panel.touch()
        time.advance(by: minutes(10) - 1)
        panel.closeIfUntouched()
        #expect(panel.outcome == nil)
        time.advance(by: 1)
        panel.closeIfUntouched()

        #expect(panel.outcome == .autoClosed)
    }

    @Test("pressing a key that changes the app's size counts as touching the panel, so it stays open another 10 minutes")
    func aSizeKeyKeepsThePanelOpen() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.appearance, with: [.new(serendipia)], settings: settings)

        time.advance(by: minutes(5))
        panel.sizeKeyPressed()
        time.advance(by: minutes(10) - 1)
        panel.closeIfUntouched()
        #expect(panel.outcome == nil)
        time.advance(by: 1)
        panel.closeIfUntouched()

        #expect(panel.outcome == .autoClosed)
    }

    // Ubuntu and petricor, good at 10:00 on their first learning step, are
    // due at 14:00.
    @Test(
        "the panel's end that says only its title, when the next card comes, closes on its own 5 seconds after it shows, as finished, and not at 4",
        .bug(id: 602))
    func thePlainEndClosesAfterFiveSeconds() throws {
        var panel = try panelAtThePlainEnd()
        let nextCard = panel.nextCard
        let fourHoursOn = time.now + hours(4)

        time.advance(by: 4)
        panel.closeIfUntouched()
        let atFour = panel.outcome
        time.advance(by: 1)
        panel.closeIfUntouched()

        #expect(nextCard == .around(fourHoursOn))
        #expect(atFour == nil)
        #expect(panel.outcome == .finished)
        #expect(try engine.appearanceLog().map(\.outcome) == [.finished])
    }

    @Test(
        "the panel's end that says more, See more? or You've met them all, closes on its own at 10 seconds, not at 9",
        .bug(id: 602), arguments: [EndThatSaysMore.seeMore, .metThemAll])
    func anEndThatSaysMoreClosesAfterTenSeconds(_ end: EndThatSaysMore) throws {
        var panel: ReviewPanelState
        switch end {
        case .seeMore:
            panel = try panelAtTheEndWithSeeMore()
            try #require(panel.canSeeMore)
        case .metThemAll:
            let meninas = try newCardInDeck("Las Meninas", deck: "Arte", in: engine)
            panel = try engine.openPanel(.appearance, with: [.new(meninas)], settings: settings)
            try panel.answer(.review(.good), responseTime: .seconds(3))
            try #require(panel.metThemAll != nil)
        }
        try #require(panel.content == .done)

        time.advance(by: 9)
        panel.closeIfUntouched()
        let atNine = panel.outcome
        time.advance(by: 1)
        panel.closeIfUntouched()

        #expect(atNine == nil)
        #expect(panel.outcome == .finished)
    }

    @Test(
        "with the pointer over the panel's end, it stays past its seconds, and closes 5 seconds after the pointer leaves",
        .bug(id: 602))
    func thePointerOverTheEndKeepsItOpen() throws {
        var panel = try panelAtThePlainEnd()

        panel.pointerEntered()
        time.advance(by: 60)
        panel.closeIfUntouched()
        let withThePointerOver = panel.outcome
        panel.pointerLeft()
        time.advance(by: 4)
        panel.closeIfUntouched()
        let fourSecondsAfter = panel.outcome
        time.advance(by: 1)
        panel.closeIfUntouched()

        #expect(withThePointerOver == nil)
        #expect(fourSecondsAfter == nil)
        #expect(panel.outcome == .finished)
    }

    // Ubuntu, met at 9:00, is due at 10:00, and petricor, met at 9:15, at
    // 10:15. An appearance brings ubuntu alone at 10:00: once Lucas answers
    // it, the panel is about to close, so the next one waits for the
    // separation from then, not from the last closing in the log, none.
    @Test(
        "at the panel's end, it says the next card comes around the next appearance, which waits the separation from now, as the panel is about to close",
        .bug(id: 601))
    func theEndSaysWhenTheNextCardComes() throws {
        let nine = time.now
        let ubuntu = try newCard("ubuntu", in: engine)
        let petricor = try newCard("petricor", in: engine)
        try engine.meet(ubuntu)
        time.move(to: nine + minutes(15))
        try engine.meet(petricor)
        time.move(to: nine + hours(1))
        var panel = try engine.openPanel(.appearance, with: [.review(ubuntu)], settings: settings)
        let onTheCard = panel.nextCard

        try panel.answer(.review(.good), responseTime: .seconds(3))

        #expect(onTheCard == nil)
        #expect(panel.content == .done)
        #expect(panel.nextCard == .around(nine + minutes(90)))
    }

    // Seven cards, met at 9:00, are due at 10:00. An appearance brings
    // ubuntu alone then, and See more five of the other six, the most an
    // appearance brings, answered at 10:10: one is still due, so each end's
    // next card waits the separation from when that end showed, as the panel
    // is about to close then.
    @Test(
        "after See more's cards, the panel's end says again when the next card comes, the separation after the later end",
        .bug(id: 601))
    func theEndSaysTheNextCardAgainAfterSeeMore() throws {
        let ten = time.now + hours(1)
        let words = ["ubuntu", "petricor", "serendipia", "sobremesa", "limerencia", "resiliencia", "efímero"]
        let cards = try words.map { try newCard($0, in: engine) }
        for card in cards {
            try engine.meet(card)
        }
        time.move(to: ten)
        let ubuntu = try #require(cards.first)
        var panel = try engine.openPanel(.appearance, with: [.review(ubuntu)], settings: settings)
        try panel.answer(.review(.good), responseTime: .seconds(3))
        let atTheFirstEnd = panel.nextCard
        try #require(panel.canSeeMore)

        panel.seeMore()
        time.move(to: ten + minutes(10))
        for _ in 0..<settings.cardsPerAppearance {
            try panel.answer(.review(.good), responseTime: .seconds(3))
        }

        #expect(atTheFirstEnd == .around(ten + minutes(30)))
        #expect(panel.content == .done)
        #expect(panel.canSeeMore)
        #expect(panel.nextCard == .around(ten + minutes(40)))
    }

    // ⌘Z can't undo the answer to a card deleted meanwhile, so the end says
    // so, and waits for Lucas.
    @Test(
        "the panel's end that says something failed doesn't close before the usual 10 minutes untouched",
        .bug(id: 602))
    func anEndShowingAFailureWaits() throws {
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.meet(ubuntu)
        time.advance(by: hours(1))
        var panel = try engine.openPanel(.appearance, with: [.review(ubuntu)], settings: settings)
        try panel.answer(.review(.good), responseTime: .seconds(3))
        try engine.delete([ubuntu.id])
        panel.undoLastCard()
        try #require(panel.failure != nil)
        try #require(panel.content == .done)

        time.advance(by: minutes(10) - 1)
        panel.closeIfUntouched()
        let beforeTheAutoClose = panel.outcome
        time.advance(by: 1)
        panel.closeIfUntouched()

        #expect(beforeTheAutoClose == nil)
        #expect(panel.outcome == .finished)
    }

    @Test(
        "review now with nothing to bring doesn't close at 10 seconds, only after the usual 10 minutes untouched",
        .bug(id: 602))
    func reviewNowWithNothingWaits() throws {
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)
        try #require(panel.content == .nothingToReview)

        time.advance(by: 10)
        panel.closeIfUntouched()
        let atTen = panel.outcome
        time.advance(by: minutes(10) - 10)
        panel.closeIfUntouched()

        #expect(atTen == nil)
        #expect(panel.outcome != nil)
    }

    // So Lucas can ask for more cards, or undo the last one.
    @Test("once Lucas answered every card, the panel shows its end, and closing it then finishes it")
    func thePanelShowsItsEndOnceEveryCardIsAnswered() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let start = time.now
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)
        time.advance(by: 8)

        try panel.answer(.review(.again), responseTime: .seconds(8))
        #expect(panel.current == nil)
        #expect(panel.outcome == nil)
        panel.close(.byLucas)

        #expect(panel.outcome == .finished)
        #expect(
            try engine.appearanceLog() == [
                AppearanceLogEntry(trigger: .reviewNow, shownAt: start, closedAt: start + 8, outcome: .finished)
            ]
        )
        #expect(
            try engine.standing(of: serendipia.id, with: settings.scheduler).stageAndDue
                == learning(step: 0, due: start + 8 + hours(1)))
    }

    @Test("closed with cards left, the panel is snoozed, and the cards Lucas didn't answer stay as they were")
    func closingWithCardsLeftSnoozes() throws {
        let ubuntu = try newCard("ubuntu", in: engine)
        let petricor = try newCard("petricor", in: engine)
        try engine.meet(ubuntu)
        try engine.meet(petricor)
        time.advance(by: hours(1))
        var panel = try engine.openPanel(.appearance, with: [.review(ubuntu), .review(petricor)], settings: settings)

        try panel.answer(.review(.good), responseTime: .seconds(3))
        panel.close(.byLucas)

        #expect(panel.outcome == .snoozed)
        #expect(try engine.appearanceLog().map(\.outcome) == [.snoozed])
        #expect(try engine.standing(of: petricor.id, with: settings.scheduler).isDue(at: time.now))
    }

    @Test("an appearance's panel takes the keyboard once Lucas has been idle for 5 seconds, and only once")
    func anAppearanceTakesTheKeyboardOnceIdle() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.appearance, with: [.new(serendipia)], settings: settings)
        #expect(!panel.mayHaveKeyboard)

        let takesItBeforeFiveSeconds = panel.takesKeyboard(on: FakeMac(idleTime: .milliseconds(4_999)))
        let takesItAtFiveSeconds = panel.takesKeyboard(on: FakeMac(idleTime: .seconds(5)))
        let takesItAgain = panel.takesKeyboard(on: FakeMac(idleTime: .seconds(60)))

        #expect(!takesItBeforeFiveSeconds)
        #expect(takesItAtFiveSeconds)
        #expect(!takesItAgain)
        #expect(panel.mayHaveKeyboard)
    }

    // Without the idle time, the panel can't tell whether Lucas is typing.
    @Test("an appearance's panel doesn't take the keyboard when the Mac doesn't say how long Lucas has been idle")
    func anAppearanceWaitsForTheIdleTime() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.appearance, with: [.new(serendipia)], settings: settings)

        let takesIt = panel.takesKeyboard(on: FakeMac(idleTime: nil))

        #expect(!takesIt)
        #expect(!panel.mayHaveKeyboard)
    }

    @Test("once Lucas clicks an appearance's panel, it has the keyboard and doesn't take it again on its own")
    func clickingThePanelGivesItTheKeyboard() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.appearance, with: [.new(serendipia)], settings: settings)

        panel.clicked()
        let takesItOnItsOwn = panel.takesKeyboard(on: FakeMac(idleTime: .seconds(60)))

        #expect(panel.mayHaveKeyboard)
        #expect(!takesItOnItsOwn)
    }

    @Test("review now's panel has the keyboard from the start: Lucas opened it")
    func reviewNowHasTheKeyboard() throws {
        try newCard("serendipia", in: engine)

        let panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)

        #expect(panel.mayHaveKeyboard)
    }

    // What a review stores stays Anki's four ratings, of which the panel's
    // buttons record three (ADR 0039).
    @Test("Forgot, Kind of and Got it record again, hard and good through the panel", .bug(id: 517))
    func theButtonsRecordAnkisRatings() throws {
        let cards = try ["serendipia", "ubuntu", "hygge"].map { try newCard($0, in: engine) }
        var panel = try engine.openPanel(.reviewNow, with: cards.map { .new($0) }, settings: settings)

        for button in AnswerButton.allCases {
            panel.flip()
            panel.rate(button.rating)
        }

        #expect(panel.failure == nil)
        #expect(try engine.reviewLog().map(\.kind) == [.review(.again), .review(.hard), .review(.good)])
    }

    @Test(
        "a new way's first Kind of records hard, and the card waits halfway between the first two learning steps",
        .bug(id: 517))
    func kindOfOnANewWay() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)
        try #require(settings.scheduler.learningSteps == [.seconds(hours(1)), .seconds(hours(4))])

        panel.flip()
        let flipped = panel.content
        panel.rate(AnswerButton.kindOf.rating)

        #expect(flipped == .bothSides(serendipia, isNew: true))
        #expect(try engine.reviewLog().map(\.kind) == [.review(.hard)])
        // Halfway between 1 hour and 4 hours, as Anki's Hard on the first
        // learning step.
        let standing = try engine.standing(of: serendipia.id, with: settings.scheduler)
        #expect(standing.stage == .learning(step: 0))
        #expect(standing.interval == .seconds(minutes(150)))
        #expect(standing.due == time.now + minutes(150))
    }

    @Test(
        "the ⋯ menu and M and E flag and set aside the card, and the menu holds Close alone while Lucas writes",
        .bug(id: 489), .bug(id: 539), .bug(id: 540))
    func theMenuAndItsKeysFlagAndSetAside() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.reviewNow, with: [.new(serendipia)], settings: settings)

        var offersUndo: [Bool] = []
        let onItsUpperSide = panel.cardActions
        offersUndo.append(panel.menuOffersUndo)
        panel.flip()
        let onBothSides = panel.cardActions
        offersUndo.append(panel.menuOffersUndo)
        panel.choose(.flag)
        let flagging = panel.content
        let whileFlagging = panel.cardActions
        offersUndo.append(panel.menuOffersUndo)
        panel.cancelFlagging()
        panel.choose(.setAside)
        offersUndo.append(panel.menuOffersUndo)

        #expect(onItsUpperSide == [.flag, .setAside])
        #expect(onBothSides == [.flag, .setAside])
        #expect(flagging == .flagging(serendipia, showsLowerSide: true))
        #expect(whileFlagging.isEmpty)
        #expect(try engine.cards().map(\.buriedAt) == [time.now])
        #expect(panel.content == .done)
        #expect(panel.cardActions.isEmpty)
        // Undo on both sides, not while writing, and once done.
        #expect(offersUndo == [true, true, false, true])
    }

    // As Anki records the intervals its buttons showed, the review keeps the
    // ones the scheduler worked out as the card flipped, though the panel
    // shows none (ADR 0033), also when Lucas answers after the time since the
    // card's last review went past half a day more, which rounds FSRS's days
    // up.
    @Test(
        "a review keeps the intervals the scheduler worked out as the card flipped, for a new card and a graduated one",
        .bug(id: 489))
    func theReviewKeepsTheIntervalsOfTheFlip() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.climb(ubuntu, goods: 2, movingForward: time)
        // Due a whole number of days after its last review.
        let due = try #require(try engine.standing(of: ubuntu.id, with: settings.scheduler).due)
        time.move(to: due + hours(12) - minutes(1))
        var panel = try engine.openPanel(.reviewNow, with: [.new(serendipia), .review(ubuntu)], settings: settings)

        panel.flip()
        let atTheNewCardsFlip = try settings.scheduler.preview(
            of: CardWay(cardID: serendipia.id, way: .frontFirst), after: [], at: time.now)
        panel.rate(.easy)
        panel.flip()
        let ubuntusLog = try engine.reviewLog().filter { $0.cardID == ubuntu.id }
        let atTheGraduatedCardsFlip = try settings.scheduler.preview(
            of: CardWay(cardID: ubuntu.id, way: .frontFirst), after: ubuntusLog, at: time.now)
        time.advance(by: minutes(2))
        panel.rate(.hard)

        // Easy graduates it.
        #expect(atTheNewCardsFlip.easy >= .seconds(days(1)))
        #expect(
            try engine.reviewLog().suffix(2).map(\.interval) == [
                atTheNewCardsFlip.easy, atTheGraduatedCardsFlip.hard,
            ])
        // At the answer, the days since ubuntu's last review round up, so
        // its intervals there would differ.
        #expect(
            try settings.scheduler.preview(
                of: CardWay(cardID: ubuntu.id, way: .frontFirst), after: ubuntusLog, at: time.now)
                != atTheGraduatedCardsFlip)
    }

    // As when the Cards window deleted the card while the panel showed it.
    @Test(
        "a card deleted before it's flipped shows its lower side, and answering it says it was deleted", .bug(id: 489))
    func answeringADeletedCardSaysWhy() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.reviewNow, with: [.new(serendipia)], settings: settings)

        _ = try engine.delete([serendipia.id])
        panel.flip()
        let afterTheFlip = panel.failure
        panel.rate(.good)

        #expect(afterTheFlip == nil)
        #expect(panel.content == .bothSides(serendipia, isNew: true))
        #expect(panel.failure?.action == .answer)
        #expect(panel.failure?.error == .cardNotFound(serendipia.id))
    }

    @Test(
        "writing a flag's note leaves its time out of the card's response time, and cancelling it goes on from where it waited"
    )
    func writingANoteWaits() throws {
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.meet(ubuntu)
        time.advance(by: hours(1))
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings, clock: clock)

        clock.advance(by: .seconds(3))
        panel.startFlagging()
        panel.write(note: "Falta un ejemplo")
        clock.advance(by: .seconds(20))
        panel.cancelFlagging()
        clock.advance(by: .seconds(2))
        panel.flip()
        panel.rate(.good)

        #expect(try engine.reviewLog().last?.responseTime == .seconds(5))
    }

    // The Cards window can delete the card the panel shows.
    @Test(
        "setting aside a card deleted meanwhile leaves the panel on it, and records that setting it aside failed",
        .bug(id: 539))
    func aFailedSetAsideLeavesTheCard() throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings, clock: clock)
        try engine.delete([serendipia.id])

        panel.setCardAside()

        #expect(panel.failure?.action == .setAside)
        #expect(panel.failure?.error == .cardNotFound(serendipia.id))
        #expect(panel.content == .upperSide(serendipia, isNew: true))
        panel.dismissFailure()
        #expect(panel.failure == nil)
    }

    // The Cards window can set aside the deck of the card the panel shows, as
    // it can set aside the card on its own.
    @Test(
        "answering a card whose deck was set aside after the panel opened fails as for a card set aside on its own")
    func answeringACardSetAsideMeanwhileFailsAsOneSetAsideOnItsOwnDoes() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let ubuntu = try newCardInDeck("ubuntu", deck: "Filosofía", in: engine)
        var buriedPanel = try engine.openPanel(.reviewNow, with: [.new(serendipia)], settings: settings)
        var setAsidePanel = try engine.openPanel(.reviewNow, with: [.new(ubuntu)], settings: settings)
        try engine.bury(serendipia.id)
        try engine.setAside(deck: "Filosofía")

        buriedPanel.flip()
        buriedPanel.rate(.again)
        setAsidePanel.flip()
        setAsidePanel.rate(.again)

        #expect(buriedPanel.failure?.action == .answer)
        #expect(buriedPanel.failure?.error == .cardBuried(serendipia.id))
        #expect(setAsidePanel.failure?.action == .answer)
        #expect(setAsidePanel.failure?.error == .cardSetAside(ubuntu.id, decks: ["Filosofía"]))
        #expect(buriedPanel.content == .bothSides(serendipia, isNew: true))
        #expect(setAsidePanel.content == .bothSides(ubuntu, isNew: true))
        #expect(try engine.reviewLog().isEmpty)
    }

    // Ficha Dev's debug menu moves the engine's time forward, as this test's
    // time does.
    @Test("Ficha Dev moving the time doesn't change how long Lucas took on a card")
    func movingTheTimeLeavesTheResponseTime() throws {
        try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings, clock: clock)

        clock.advance(by: .seconds(8))
        time.advance(by: hours(3))
        panel.flip()
        panel.rate(.good)

        #expect(try engine.reviewLog().map(\.responseTime) == [.seconds(8)])
    }

    @Test(
        "after the eighth “Again”, the panel stays on the card, flagging it with the note “Forgotten 8 times”, which Lucas can add to, and Return flags it and moves on"
    )
    func theEighthAgainOffersToFlagTheCard() throws {
        let cards = try dueCards(forgottenSevenTimes: "ubuntu", then: "petricor")
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)
        panel.flip()

        panel.rate(.again)
        #expect(panel.content == .flagging(cards[0], showsLowerSide: true))
        #expect(panel.offersToFlag)
        #expect(panel.note == "Forgotten 8 times")
        panel.write(note: "Forgotten 8 times. Falta un ejemplo.")
        panel.finishFlagging()

        #expect(panel.content == .upperSide(cards[1]))
        #expect(!panel.offersToFlag)
        #expect(try engine.flaggedCards().map(\.flag?.note) == ["Forgotten 8 times. Falta un ejemplo."])
        #expect(try engine.reviewLog().last?.kind == .review(.again))
        // Its first review, two goods, and seven lapses, each relearned with
        // a good, before the eighth.
        #expect(try engine.reviewLog().filter { $0.cardID == cards[0].id }.count == 1 + 2 + 7 * 2 + 1)
    }

    @Test(
        "with seven lapses each way, the eighth back first offers to flag the card with the note “Forgotten 8 times back first”, and the eighth front first with “Forgotten 8 times”"
    )
    func theEighthAgainOfEachWayOffersToFlagTheCard() throws {
        let ubuntu = try newCard("ubuntu", in: engine)
        let bothWays = try engine.setBothWays(true, of: [ubuntu.id])
        try engine.lapse(ubuntu, times: 7, movingForward: time)
        try engine.lapse(ubuntu, times: 7, way: .backFirst, movingForward: time)
        let dues = try [Way.frontFirst, .backFirst].map { way in
            try #require(try engine.standing(of: ubuntu.id, way: way, with: settings.scheduler).due)
        }
        time.move(to: try #require(dues.max()))
        var panel = try engine.openPanel(
            .reviewNow, with: [.review(bothWays[0], .backFirst), .review(bothWays[0])], settings: settings)

        panel.flip()
        panel.rate(.again)
        let backFirstOffer = panel.content
        let backFirstNote = panel.note
        panel.cancelFlagging()
        panel.flip()
        panel.rate(.again)

        #expect(backFirstOffer == .flagging(bothWays[0], .backFirst, showsLowerSide: true))
        #expect(backFirstNote == "Forgotten 8 times back first")
        #expect(panel.content == .flagging(bothWays[0], showsLowerSide: true))
        #expect(panel.note == "Forgotten 8 times")
    }

    @Test("Esc on the offer to flag a card leaves it in the reviews, its “Again” recorded, and moves on")
    func cancellingTheOfferMovesOnWithoutFlagging() throws {
        let cards = try dueCards(forgottenSevenTimes: "ubuntu", then: "petricor")
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)
        panel.flip()
        panel.rate(.again)

        panel.cancelFlagging()

        #expect(panel.content == .upperSide(cards[1]))
        #expect(!panel.offersToFlag)
        #expect(try engine.flaggedCards().isEmpty)
        #expect(
            try engine.standing(of: cards[0].id, with: settings.scheduler).stageAndDue
                == relearning(step: 0, due: time.now + hours(1)))
        #expect(try engine.reviewNow(settings) == [.review(cards[1])])
    }

    @Test(
        "one ⌘Z after the offer undoes the flag and the “Again”, and shows the card's back again, its time going on from the answer; rating it again offers again"
    )
    func undoAfterTheOfferUndoesTheFlagAndTheRating() throws {
        let cards = try dueCards(forgottenSevenTimes: "ubuntu", then: "petricor")
        let standing = try engine.standing(of: cards[0].id, with: settings.scheduler)
        let log = try engine.reviewLog()
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings, clock: clock)
        clock.advance(by: .seconds(4))
        panel.flip()
        panel.rate(.again)
        clock.advance(by: .seconds(20))
        panel.finishFlagging()

        panel.undoLastCard()
        #expect(panel.content == .bothSides(cards[0]))
        #expect(try engine.flaggedCards().isEmpty)
        #expect(try engine.standing(of: cards[0].id, with: settings.scheduler) == standing)
        #expect(try engine.reviewLog() == log)
        #expect(!panel.canUndo)
        clock.advance(by: .seconds(1))
        panel.rate(.again)

        #expect(panel.content == .flagging(cards[0], showsLowerSide: true))
        #expect(panel.note == "Forgotten 8 times")
        #expect(try engine.reviewLog().last?.responseTime == .seconds(5))
        #expect(panel.failure == nil)
    }

    // Lucas answered the card, so the panel went through it.
    @Test("closing the panel while it offers to flag its last card finishes it, and leaves the card in the reviews")
    func closingDuringTheOfferFinishesThePanel() throws {
        let cards = try dueCards(forgottenSevenTimes: "ubuntu")
        var panel = try engine.openPanel(.appearance, with: [.review(cards[0])], settings: settings)
        panel.flip()
        panel.rate(.again)

        panel.close(.byLucas)

        #expect(panel.outcome == .finished)
        #expect(try engine.flaggedCards().isEmpty)
        #expect(try engine.reviewLog().last?.kind == .review(.again))
    }

    @Test("an “Again” under the number, or with the offer turned off, moves on without offering to flag the card")
    func noOfferBelowTheNumberOrWhenTurnedOff() throws {
        var turnedOff = settings
        turnedOff.forgottenOftenAfter = nil
        let cards = try dueCards(forgottenSevenTimes: "ubuntu", then: "petricor")
        var belowTheNumber = try engine.openPanel(.reviewNow, with: [.review(cards[1])], settings: settings)
        var offerOff = try engine.openPanel(.reviewNow, with: [.review(cards[0])], settings: turnedOff)

        belowTheNumber.flip()
        belowTheNumber.rate(.again)
        offerOff.flip()
        offerOff.rate(.again)

        #expect(belowTheNumber.content == .done)
        #expect(offerOff.content == .done)
        #expect(try engine.flaggedCards().isEmpty)
    }

    // Lucas, 2026-10-15: nothing was reviewed, so there's nothing to wait
    // after.
    @Test("an empty review now isn't logged, so it doesn't hold the next appearance back")
    func anEmptyReviewNowIsNotLogged() throws {
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)
        time.advance(by: minutes(1))

        panel.close(.byLucas)

        #expect(panel.outcome == .finished)
        #expect(try engine.appearanceLog().isEmpty)
        let serendipia = try newCard("serendipia", in: engine)
        #expect(try engine.checkAppearance(settings, mac: FakeMac()) == .show([.new(serendipia)]))
    }

    @Test(
        "a side's ▶ plays its sound, with its length, showing ■, pressing it again stops it, and once more plays it from the start"
    )
    func aSidesPlayButtonPlaysItsSound() async throws {
        let la = try await addTone(440, to: engine)
        let coloratura = try dueCard("coloratura", frontSound: la)
        var panel = try engine.openPanel(.reviewNow, with: [.review(coloratura)], settings: settings)

        panel.playOrStopSound(on: .front)
        let playing = panel.playingSound
        let showsStop = panel.isPlaying(on: .front)
        panel.playOrStopSound(on: .front)
        let stopped = panel.playingSound
        let showsPlay = !panel.isPlaying(on: .front)
        panel.playOrStopSound(on: .front)

        #expect(playing?.side == .front)
        #expect(playing?.name == la)
        #expect(showsStop)
        #expect(stopped == nil)
        #expect(showsPlay)
        #expect(panel.playingSound == playing)
        let length = try #require(try panel.sounds[la]?.get().length)
        #expect(length > .milliseconds(950) && length < .milliseconds(1_050))
    }

    @Test("R plays the front's sound once the back shows when the back's sound couldn't be read")
    func rPlaysTheFrontsSoundWhenTheBacksCouldntBeRead() async throws {
        let la = try await addTone(440, to: engine)
        let missing = try #require(SoundName(rawValue: String(repeating: "0", count: 64) + ".m4a"))
        let coloratura = try dueCard("coloratura", frontSound: la, backSound: missing)
        var panel = try engine.openPanel(.reviewNow, with: [.review(coloratura)], settings: settings)
        panel.flip()

        panel.playOrStopSound()

        #expect(panel.sounds[missing].map { (try? $0.get()) == nil } == true)
        #expect(panel.playingSound?.side == .front)
    }

    // Esc would throw away what he writes, and R goes into it, so the sound
    // has no key to stop it while he writes.
    @Test(
        "writing a note about the card stops its sound, which plays again once the card shows again", .bug(id: 540))
    func writingAboutTheCardStopsItsSound() async throws {
        let la = try await addTone(440, to: engine)
        let coloratura = try dueCard("coloratura", frontSound: la)
        var panel = try engine.openPanel(.reviewNow, with: [.review(coloratura)], settings: settings)
        panel.playOrStopSound()

        panel.startFlagging()
        let whileWriting = panel.playingSound
        panel.playOrStopSound(on: .front)
        let afterItsPlay = panel.playingSound
        let canPlay = panel.canPlaySounds
        panel.cancelFlagging()
        panel.playOrStopSound()

        #expect(whileWriting == nil)
        #expect(afterItsPlay == nil)
        #expect(!canPlay)
        #expect(panel.canPlaySounds)
        #expect(panel.playingSound?.name == la)
    }

    @Test(
        "a new card shows its front alone, marked new, then its back under it once flipped, to rate with any of the four ratings",
        arguments: Rating.allCases)
    func aNewCardShowsItsFrontFirst(rating: Rating) throws {
        let serendipia = try newCard("serendipia", in: engine)
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)

        let beforeTheFlip = panel.content
        panel.rate(rating)
        let logBeforeTheFlip = try engine.reviewLog()
        panel.flip()
        let afterTheFlip = panel.content
        panel.rate(rating)

        #expect(beforeTheFlip == .upperSide(serendipia, isNew: true))
        #expect(logBeforeTheFlip.isEmpty)
        #expect(afterTheFlip == .bothSides(serendipia, isNew: true))
        #expect(panel.current == nil)
        #expect(try engine.reviewLog().map(\.kind) == [.review(rating)])
        #expect(try engine.standing(of: serendipia.id, with: settings.scheduler) != .new)
    }

    @Test(
        "a new back-first way shows the back alone, marked new, then the front under it once flipped, and its rating moves only that way"
    )
    func aNewBackFirstWayFlipsBeforeItsRating() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let bothWays = try engine.setBothWays(true, of: [serendipia.id])
        try engine.meet(serendipia)
        let frontFirst = try engine.standing(of: serendipia.id, with: settings.scheduler)
        var panel = try engine.openPanel(.reviewNow, with: engine.reviewNow(settings), settings: settings)

        let beforeTheFlip = panel.content
        panel.flip()
        let afterTheFlip = panel.content
        panel.rate(.again)

        #expect(beforeTheFlip == .upperSide(bothWays[0], .backFirst, isNew: true))
        #expect(afterTheFlip == .bothSides(bothWays[0], .backFirst, isNew: true))
        #expect(panel.current == nil)
        #expect(
            try engine.standing(of: serendipia.id, way: .backFirst, with: settings.scheduler).stageAndDue
                == learning(step: 0, due: time.now + hours(1)))
        #expect(try engine.standing(of: serendipia.id, with: settings.scheduler) == frontFirst)
    }

    @Test(
        "a back-first review shows the back alone, then the front under it to rate, and the rating moves only that way")
    func aBackFirstReviewShowsTheBackOnTop() throws {
        let serendipia = try newCard("serendipia", in: engine)
        let bothWays = try engine.setBothWays(true, of: [serendipia.id])
        try engine.meet(serendipia)
        try engine.meet(serendipia, way: .backFirst)
        time.advance(by: hours(1))
        var panel = try engine.openPanel(.reviewNow, with: [.review(bothWays[0], .backFirst)], settings: settings)

        let beforeTheFlip = panel.content
        panel.flip()
        let afterTheFlip = panel.content
        panel.rate(.good)

        #expect(beforeTheFlip == .upperSide(bothWays[0], .backFirst))
        #expect(afterTheFlip == .bothSides(bothWays[0], .backFirst))
        #expect(
            try engine.standing(of: serendipia.id, way: .backFirst, with: settings.scheduler).stageAndDue
                == learning(step: 1, due: time.now + hours(4)))
        #expect(
            try engine.standing(of: serendipia.id, with: settings.scheduler).stageAndDue
                == learning(step: 0, due: time.now))
    }

    @Test(
        "back first, R plays the back's sound before the flip, and once flipped the front's, or the back's without one")
    func rPlaysTheSoundOfTheSideThatShowsBackFirst() async throws {
        let la = try await addTone(440, to: engine)
        let mi = try await addTone(330, to: engine)
        let coloratura = try wordCard("coloratura", frontSound: la, backSound: mi)
        let aria = try wordCard("aria", backSound: mi)
        let bothWays = try engine.setBothWays(true, of: [coloratura.id, aria.id])
        var withBoth = try engine.openPanel(.reviewNow, with: [.review(bothWays[0], .backFirst)], settings: settings)
        var withBack = try engine.openPanel(.reviewNow, with: [.review(bothWays[1], .backFirst)], settings: settings)

        let rBeforeTheFlip = withBoth.sideForR
        withBoth.flip()
        withBack.flip()

        #expect(rBeforeTheFlip == .back)
        #expect(withBoth.sideForR == .front)
        #expect(withBack.sideForR == .back)
    }

    @Test("R plays the front's sound while only the front shows, and the back's once the back shows")
    func rPlaysTheSoundOfTheSideThatShows() async throws {
        let la = try await addTone(440, to: engine)
        let mi = try await addTone(330, to: engine)
        let coloratura = try dueCard("coloratura", frontSound: la, backSound: mi)
        var panel = try engine.openPanel(.reviewNow, with: [.review(coloratura)], settings: settings)

        let rOnTheFront = panel.sideForR
        panel.playOrStopSound()
        let playedOnTheFront = panel.playingSound
        panel.playOrStopSound()
        panel.flip()
        let rOnTheBack = panel.sideForR
        panel.playOrStopSound()

        #expect(rOnTheFront == .front)
        #expect(playedOnTheFront?.side == .front)
        #expect(playedOnTheFront?.name == la)
        #expect(rOnTheBack == .back)
        #expect(panel.playingSound?.side == .back)
        #expect(panel.playingSound?.name == mi)
    }

    @Test(
        "a new card, which shows its front alone, R plays the front's sound, and once flipped the back's, or the front's when the back has none"
    )
    func rPlaysTheFrontsSoundOnANewCard() async throws {
        let la = try await addTone(440, to: engine)
        let mi = try await addTone(330, to: engine)
        let coloratura = try wordCard("coloratura", frontSound: la, backSound: mi)
        let aria = try wordCard("aria", frontSound: la)
        var withBoth = try engine.openPanel(.reviewNow, with: [.new(coloratura)], settings: settings)
        var withFront = try engine.openPanel(.reviewNow, with: [.new(aria)], settings: settings)

        let rBeforeTheFlip = withBoth.sideForR
        withBoth.flip()
        withFront.flip()
        withBoth.playOrStopSound()
        withFront.playOrStopSound()

        #expect(rBeforeTheFlip == .front)
        #expect(withBoth.playingSound?.side == .back)
        #expect(withFront.playingSound?.side == .front)
    }

    @Test("once the back shows, R plays the front's sound when the back has none, and nothing on a card without sounds")
    func rPlaysTheFrontsSoundWhenTheBackHasNone() async throws {
        let la = try await addTone(440, to: engine)
        let aria = try dueCard("aria", frontSound: la)
        let tenor = try dueCard("tenor")
        var panel = try engine.openPanel(.reviewNow, with: [.review(aria), .review(tenor)], settings: settings)

        panel.flip()
        panel.playOrStopSound()
        let played = panel.playingSound
        panel.rate(.good)
        panel.playOrStopSound()

        #expect(played?.side == .front)
        #expect(panel.sideForR == nil)
        #expect(panel.playingSound == nil)
    }

    // So Lucas keeps hearing the front's sound while he reads the back.
    @Test(
        "one sound plays at a time, flipping doesn't stop it, R stops the one that plays, and pressing it again plays it from the start"
    )
    func oneSoundPlaysAtATime() async throws {
        let la = try await addTone(440, to: engine)
        let mi = try await addTone(330, to: engine)
        let coloratura = try dueCard("coloratura", frontSound: la, backSound: mi)
        var panel = try engine.openPanel(.reviewNow, with: [.review(coloratura)], settings: settings)

        panel.playOrStopSound(on: .front)
        panel.flip()
        let afterTheFlip = panel.playingSound
        let rAfterTheFlip = panel.sideForR
        panel.playOrStopSound(on: .back)
        let frontAfterTheBack = panel.isPlaying(on: .front)
        let backAfterTheBack = panel.isPlaying(on: .back)
        panel.playOrStopSound()
        let afterR = panel.playingSound
        panel.playOrStopSound()

        #expect(afterTheFlip?.side == .front)
        #expect(rAfterTheFlip == .front)
        #expect(!frontAfterTheBack)
        #expect(backAfterTheBack)
        #expect(afterR == nil)
        #expect(panel.playingSound?.side == .back)
    }

    /// How the card Lucas is on leaves the review panel, or how the panel
    /// closes.
    enum Leaving: CaseIterable, Sendable {
        case answer, flag, setAside, undo, closeWithEsc, closeOnItsOwn
    }

    @Test(
        "a sound stops as its card leaves, with an answer, a flag, a burial or an undo, or as the panel closes, with Esc or on its own",
        arguments: Leaving.allCases)
    func aSoundStopsAsItsCardLeaves(_ leaving: Leaving) async throws {
        let la = try await addTone(440, to: engine)
        let mi = try await addTone(330, to: engine)
        let aria = try dueCard("aria", frontSound: la)
        let coloratura = try dueCard("coloratura", frontSound: mi)
        var panel = try engine.openPanel(.reviewNow, with: [.review(aria), .review(coloratura)], settings: settings)
        panel.flip()
        panel.rate(.good)

        panel.playOrStopSound(on: .front)
        let played = panel.playingSound
        switch leaving {
        case .answer:
            panel.flip()
            panel.rate(.good)
        case .flag:
            panel.startFlagging()
            panel.write(note: "Falta el compositor.")
            panel.finishFlagging()
        case .setAside:
            panel.setCardAside()
        case .undo:
            panel.undoLastCard()
        case .closeWithEsc:
            panel.close(.byLucas)
        case .closeOnItsOwn:
            time.advance(by: minutes(10))
            panel.closeIfUntouched()
        }
        let afterLeaving = panel.playingSound
        panel.playOrStopSound()

        #expect(played?.name == mi)
        #expect(afterLeaving == nil)
        #expect(panel.failure == nil)
        // R then plays the card ⌘Z brought back, and nothing once every card
        // was gone through or the panel closed.
        #expect(panel.playingSound?.name == (leaving == .undo ? la : nil))
    }

    @Test("an “Again” stops the sound also when the panel stays on the card, to offer to flag it")
    func againStopsTheSoundAsThePanelOffersToFlag() async throws {
        let la = try await addTone(440, to: engine)
        let aria = try wordCard("aria", frontSound: la)
        try engine.lapse(aria, times: 7, movingForward: time)
        time.move(to: try #require(try engine.standing(of: aria.id, with: settings.scheduler).due))
        var panel = try engine.openPanel(.reviewNow, with: [.review(aria)], settings: settings)

        panel.playOrStopSound(on: .front)
        let played = panel.playingSound
        panel.flip()
        panel.rate(.again)

        #expect(played?.name == la)
        #expect(panel.offersToFlag)
        #expect(panel.playingSound == nil)
    }

    @Test("a sound that ends on its own turns its ■ back into ▶, unless another sound started meanwhile")
    func aSoundThatEndsTurnsItsStopBackIntoPlay() async throws {
        let la = try await addTone(440, to: engine)
        let mi = try await addTone(330, to: engine)
        let coloratura = try dueCard("coloratura", frontSound: la, backSound: mi)
        var panel = try engine.openPanel(.reviewNow, with: [.review(coloratura)], settings: settings)
        panel.flip()

        panel.playOrStopSound(on: .front)
        let front = try #require(panel.playingSound)
        panel.playOrStopSound(on: .back)
        let back = try #require(panel.playingSound)
        panel.soundEnded(front)
        let afterTheFrontEnded = panel.playingSound
        panel.soundEnded(back)

        #expect(afterTheFrontEnded == back)
        #expect(panel.playingSound == nil)
        #expect(!panel.isPlaying(on: .back))
    }

    /// The ends of the panel that say more than their title.
    enum EndThatSaysMore: Sendable {
        case seeMore, metThemAll
    }

    /// An appearance's panel at its plain end, which says its title alone,
    /// when the next card comes: it brought ubuntu and petricor, met an hour
    /// before, so no deck is met in full, and there's no other card for See
    /// more.
    private func panelAtThePlainEnd() throws -> ReviewPanelState {
        let ubuntu = try newCard("ubuntu", in: engine)
        let petricor = try newCard("petricor", in: engine)
        try engine.meet(ubuntu)
        try engine.meet(petricor)
        time.advance(by: hours(1))
        var panel = try engine.openPanel(.appearance, with: [.review(ubuntu), .review(petricor)], settings: settings)
        try panel.answer(.review(.good), responseTime: .seconds(3))
        try panel.answer(.review(.good), responseTime: .seconds(3))
        try #require(panel.content == .done)
        try #require(!panel.canSeeMore)
        try #require(panel.metThemAll == nil)
        return panel
    }

    /// An appearance's panel at its end with See more?: as the plain end,
    /// with sobremesa graduated meanwhile and not due, which See more
    /// offers to review ahead.
    private func panelAtTheEndWithSeeMore() throws -> ReviewPanelState {
        let sobremesa = try newCard("sobremesa", in: engine)
        try engine.climb(sobremesa, goods: 3, movingForward: time)
        let ubuntu = try newCard("ubuntu", in: engine)
        try engine.meet(ubuntu)
        time.advance(by: hours(1))
        var panel = try engine.openPanel(.appearance, with: [.review(ubuntu)], settings: settings)
        try panel.answer(.review(.good), responseTime: .seconds(3))
        return panel
    }

    /// Creates a word card with `front` and the sounds `frontSound` and
    /// `backSound` on its sides: a new card.
    private func wordCard(_ front: String, frontSound: SoundName? = nil, backSound: SoundName? = nil) throws -> Card {
        try engine.create(
            card(.word, front: front, back: "Una palabra de la ópera.", frontSound: frontSound, backSound: backSound))
    }

    /// Creates a word card with `front` and the sounds `frontSound` and
    /// `backSound` on its sides, and meets it, so that it's due an hour
    /// later, when this moves the time.
    private func dueCard(_ front: String, frontSound: SoundName? = nil, backSound: SoundName? = nil) throws -> Card {
        let created = try wordCard(front, frontSound: frontSound, backSound: backSound)
        try engine.meet(created)
        time.advance(by: hours(1))
        return created
    }

    /// Makes a word card with the front `forgotten`, graduates it and makes
    /// it lapse seven times, one under the default number of a card forgotten
    /// often, and makes a card for each of `others`, graduated
    /// with three goods, so a longer interval, and moves the time until they
    /// are all due. Review now brings them in that order: the shortest
    /// interval first.
    private func dueCards(forgottenSevenTimes forgotten: String, then others: String...) throws -> [Card] {
        let forgottenCard = try newCard(forgotten, in: engine)
        let otherCards = try others.map { try newCard($0, in: engine) }
        try engine.lapse(forgottenCard, times: 7, movingForward: time)
        for card in otherCards {
            try engine.climb(card, goods: 3, movingForward: time)
        }
        let cards = [forgottenCard] + otherCards
        let dues = try cards.map { card in
            try #require(try engine.standing(of: card.id, with: settings.scheduler).due)
        }
        time.move(to: try #require(dues.max()))
        return cards
    }
}
