import FichaCore
import Foundation
import GRDB
import Testing

// For a review log entry of a card not on this device, as `insert` writes
// it.
@testable import FichaData

/// Tests on the Statistics window's state (ADR 0058), against an engine in
/// memory whose cards are reviewed from 9 in the morning of Wednesday,
/// October 28, 2026, in Buenos Aires, whose weeks start on Monday: its
/// pop-up and its four numbers (#675), its calendar and its ring (#682), and
/// its hardest cards, its list of every card, the order its Back sorts in,
/// and the card chosen (#683).
struct StatisticsTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine

    init() throws {
        var calendar = try buenosAiresCalendar()
        calendar.firstWeekday = 2
        self.calendar = calendar
        time = ManualTimeSource(now: try morning(of: 28, in: calendar))
        engine = try Engine(location: .inMemory, time: time, calendar: calendar)
    }

    /// Opens the Statistics window on `deck`, or All decks, and reads it, as
    /// the window does once it listens for the engine's changes.
    private func openStatistics(on deck: String? = nil) -> StatisticsState {
        var statistics = engine.openStatistics(on: deck)
        statistics.read()
        return statistics
    }

    @Test(
        "the pop-up offers All decks and then the user's decks by their whole names, as Your Decks lists them, and the window opens on the deck it's asked for, or All decks",
        .bug(id: 675))
    func thePopUpOffersAllDecksAndTheUsersDecks() throws {
        try newCardInDeck("petricor", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)

        let onAllDecks = openStatistics()
        let onPintura = openStatistics(on: "Arte::Pintura")

        // Arte is a folder, and no deck.
        #expect(onAllDecks.decks == [Deck.defaultName, "Arte::Pintura", "Historia"])
        #expect(
            onAllDecks.pickable == [.allDecks, .deck(Deck.defaultName), .deck("Arte::Pintura"), .deck("Historia")])
        #expect(onAllDecks.picked == .allDecks)
        #expect(onPintura.picked == .deck("Arte::Pintura"))
    }

    @Test(
        "a deck picked that's gone, renamed or deleted, leaves the pop-up on All decks at the next read", .bug(id: 675))
    func aDeckGoneFallsBackToAllDecks() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("petricor", in: engine)
        var statistics = openStatistics(on: "Historia")
        let before = statistics.picked

        try engine.renameDeck("Historia", to: "Historia antigua")
        statistics.read()

        #expect(before == .deck("Historia"))
        #expect(statistics.picked == .allDecks)
        #expect(statistics.decks == [Deck.defaultName, "Historia antigua"])
    }

    // La Gioconda lives in Arte and is also in Historia (#622): met, then
    // remembered on its first learning step. Coliseo, in Historia, is met.
    // Petricor, in Default, is new.
    @Test(
        "the four numbers count a card in two decks in each, and once in All decks, and a deck alone counts its own",
        .bug(id: 675))
    func theFourNumbersFollowThePopUp() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("petricor", in: engine)
        try engine.meet(gioconda)
        try engine.reviewWhenDue(gioconda, .good, movingForward: time)
        try engine.meet(coliseo)

        var statistics = openStatistics()
        let inAllDecks = statistics.numbers
        statistics.pick(.deck("Arte"))
        let inArte = statistics.numbers
        statistics.pick(.deck("Historia"))
        let inHistoria = statistics.numbers
        statistics.pick(.deck(Deck.defaultName))
        let inDefault = statistics.numbers

        #expect(inAllDecks == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inArte == StatisticsNumbers(cardsSeen: 1, reviews: 2, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inHistoria == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inDefault == .zero)
        #expect(statistics.picked == .deck(Deck.defaultName))
    }

    @Test("the window reads its numbers again once a review is logged", .bug(id: 675))
    func theNumbersFollowAReview() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        var statistics = openStatistics()
        let before = statistics.numbers

        let hadNoReview = statistics.hasNoReview

        try engine.meet(petricor)
        statistics.read()

        #expect(before == .zero)
        #expect(hadNoReview)
        #expect(
            statistics.numbers == StatisticsNumbers(cardsSeen: 1, reviews: 1, remembered: 0, rememberedOf: 0, days: 1))
        #expect(!statistics.hasNoReview)
        #expect(statistics.failure == nil)
    }

    // Uno is met on a device that doesn't hold it, under selective sync,
    // and forgotten twice there; its entries reach this one's log alone.
    @Test(
        "All decks counts only the cards on this device, leaving out the log's entries of a card that isn't here",
        .bug(id: 675))
    func allDecksCountsOnlyTheCardsHere() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        try engine.meet(petricor)
        let elsewhere: Int64 = 9_999
        let answers: [Rating] = [.again, .again, .again]
        for (minutes, rating) in answers.enumerated() {
            try engine.receive(
                ReviewLogEntry(
                    cardID: elsewhere, kind: .review(rating), answeredAt: time.now + TimeInterval(60 * (minutes + 1)),
                    responseTime: .seconds(5), trigger: .reviewNow, uuid: UUID(), interval: .seconds(3_600)))
        }

        let statistics = openStatistics()

        #expect(
            statistics.numbers == StatisticsNumbers(cardsSeen: 1, reviews: 1, remembered: 0, rememberedOf: 0, days: 1))
        #expect(statistics.lines.map(\.name) == ["petricor"])
        #expect(statistics.hardest.isEmpty)
    }

    // Coliseo, in Historia, is met on Wednesday the 28th; petricor, in
    // Default, and La Gioconda, in Arte, on Thursday the 29th, today.
    @Test(
        "the window's calendar shows the days of what's picked, its 12 weeks from the calendar's first weekday to today",
        .bug(id: 682))
    func theCalendarFollowsThePopUp() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.meet(coliseo)
        time.move(to: try morning(of: 29, in: calendar))
        try engine.meet(petricor)
        try engine.meet(gioconda)
        let today = calendar.startOfDay(for: time.now)
        let yesterday = calendar.startOfDay(for: try morning(of: 28, in: calendar))
        // Twelve weeks back from Monday the 26th.
        let firstMonday = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 10)))

        var statistics = openStatistics()
        let inAllDecks = statistics.reviewCalendar
        statistics.pick(.deck("Arte"))
        let inArte = statistics.reviewCalendar

        let lastDaysInAllDecks = inAllDecks.weeks.last.map { Array($0.suffix(2)) }
        let lastDaysInArte = inArte.weeks.last.map { Array($0.suffix(2)) }
        #expect(inAllDecks.weeks.count == ReviewCalendar.weekCount)
        #expect(inAllDecks.weeks.first?.first?.day == firstMonday)
        #expect(
            lastDaysInAllDecks == [ReviewsOnADay(day: yesterday, reviews: 1), ReviewsOnADay(day: today, reviews: 2)])
        #expect(lastDaysInArte == [ReviewsOnADay(day: yesterday, reviews: 0), ReviewsOnADay(day: today, reviews: 1)])
    }

    // Petricor is met today, Wednesday the 28th; the calendar's weeks start
    // on Monday, so its last week holds the 26th to the 28th.
    @Test(
        "the calendar's ring starts on today as the calendar takes the keyboard, a click puts it on a day, the arrow keys move it, and a day outside the calendar holds none",
        .bug(id: 682))
    func theRingMovesThroughTheCalendar() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        try engine.meet(petricor)
        let today = calendar.startOfDay(for: time.now)
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))
        let aWeekAgo = try #require(calendar.date(byAdding: .day, value: -7, to: today))
        let nextWeek = try #require(calendar.date(byAdding: .day, value: 7, to: today))
        var statistics = openStatistics()
        let beforeTheKeyboard = statistics.ringedDay

        statistics.startRing()
        let started = statistics.ringed
        statistics.moveRing(.dayBefore)
        let movedBack = statistics.ringedDay
        statistics.startRing()
        let startedAgain = statistics.ringedDay
        statistics.ring(aWeekAgo)
        let clicked = statistics.ringedDay
        statistics.moveRing(.weekAfter)
        let movedAWeek = statistics.ringedDay
        statistics.read()
        let afterARead = statistics.ringedDay
        statistics.ring(nextWeek)

        #expect(beforeTheKeyboard == nil)
        #expect(started == ReviewsOnADay(day: today, reviews: 1))
        #expect(movedBack == yesterday)
        #expect(startedAgain == yesterday)
        #expect(clicked == aWeekAgo)
        #expect(movedAWeek == today)
        #expect(afterARead == today)
        #expect(statistics.ringedDay == nil)
        #expect(statistics.ringed == nil)
    }

    // No Swift test runs a SwiftUI menu, so this reads the menu's source, as
    // `SourceWordsTests` reads the sources: each item's title is a string
    // of its own line.
    @Test("the menu bar's menu has Statistics… between Cards… and Settings…", .bug(id: 675))
    func theMenuHasStatisticsBetweenCardsAndSettings() throws {
        let app = try SourceFile.swift(in: ["App"])
        let menuFile = app.first { $0.path == "App/MenuContent.swift" }
        let menu = try #require(menuFile, "App/MenuContent.swift, the menu bar's menu, is gone.")
        let cardsLine = menu.lines.firstIndex { $0.contains(#""Cards…""#) }
        let statisticsLine = menu.lines.firstIndex { $0.contains(#""Statistics…""#) }
        let settingsLine = menu.lines.firstIndex { $0.contains(#""Settings…""#) }

        let cards = try #require(cardsLine, "The menu bar's menu has no Cards… item.")
        let statistics = try #require(statisticsLine, "The menu bar's menu has no Statistics… item (#675).")
        let settings = try #require(settingsLine, "The menu bar's menu has no Settings… item.")
        #expect(cards < statistics)
        #expect(statistics < settings)
    }

    // Each card is met, an again that doesn't count, and then forgotten as
    // many times as `forgets` says, one card after another, so tres, forgotten
    // three times, before cuatro. Zorro is met and remembered; abeja is new.
    @Test(
        "Hardest cards lists the five forgotten most, and the list every card, opening by Forgot, a tie going to the card forgotten last, then those never forgotten by name",
        .bug(id: 683))
    func hardestCardsAndTheList() throws {
        let names = ["uno", "dos", "tres", "cuatro", "cinco", "seis", "siete"]
        let forgets = [1, 2, 3, 3, 4, 5, 6]
        for (name, times) in zip(names, forgets) {
            let card = try newCardInDeck(name, in: engine)
            try engine.meet(card)
            for _ in 0..<times {
                try engine.reviewWhenDue(card, .again, movingForward: time)
            }
        }
        let zorro = try newCardInDeck("zorro", in: engine)
        try newCardInDeck("abeja", in: engine)
        try engine.meet(zorro)
        try engine.reviewWhenDue(zorro, .good, movingForward: time)

        let statistics = openStatistics()

        #expect(statistics.hardest.map(\.name) == ["siete", "seis", "cinco", "cuatro", "tres"])
        #expect(statistics.hardest.map(\.forgot) == [6, 5, 4, 3, 3])
        #expect(
            statistics.lines.map(\.name) == [
                "siete", "seis", "cinco", "cuatro", "tres", "dos", "uno", "abeja", "zorro",
            ])
        #expect(statistics.lines.map(\.forgot) == [6, 5, 4, 3, 3, 2, 1, 0, 0])
        #expect(statistics.lines.map(\.seen) == [7, 6, 5, 4, 4, 3, 2, 0, 2])
    }

    @Test("Hardest cards lists fewer than five when fewer were forgotten, and none when none was", .bug(id: 683))
    func hardestCardsListsFewerOrNone() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let ataraxia = try newCardInDeck("ataraxia", in: engine)
        try engine.meet(petricor)
        try engine.meet(ataraxia)
        var statistics = openStatistics()
        let beforeForgetting = statistics.hardest
        let listed = statistics.lines.map(\.name)

        try engine.reviewWhenDue(petricor, .again, movingForward: time)
        statistics.read()

        // Each first review, an again, met its card.
        #expect(beforeForgetting.isEmpty)
        #expect(listed == ["ataraxia", "petricor"])
        #expect(statistics.hardest.map(\.name) == ["petricor"])
        #expect(statistics.hardest.map(\.forgot) == [1])
    }

    // Petricor, in Default, and Coliseo, in Historia, are each met and
    // forgotten once.
    @Test("Hardest cards and the list hold only the cards of the deck picked", .bug(id: 683))
    func hardestCardsAndTheListFollowThePopUp() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        for card in [petricor, coliseo] {
            try engine.meet(card)
            try engine.reviewWhenDue(card, .again, movingForward: time)
        }

        var statistics = openStatistics()
        let inAllDecks = statistics.hardest.map(\.name)
        let showedDecks = statistics.showsDecks
        statistics.pick(.deck("Historia"))

        #expect(inAllDecks == ["Coliseo", "petricor"])
        #expect(showedDecks)
        #expect(statistics.hardest.map(\.name) == ["Coliseo"])
        #expect(statistics.lines.map(\.name) == ["Coliseo"])
        #expect(!statistics.showsDecks)
    }

    // Uno is met at 9:00 and waits on its first learning step; dos was met
    // before it, and is due again by then. Tres climbed out of its learning
    // steps, back on a later day. Abeja is new; cuatro is flagged, and
    // cinco's deck, Pausa, is set aside.
    @Test(
        "the list's Back says when each card is back, as a card's detail says it, or that it's new, flagged or set aside, and sorts the soonest first, then new, flagged and set aside",
        .bug(id: 683))
    func theListSaysWhenEachCardIsBack() throws {
        let scheduler = ReviewSettings.defaults.scheduler
        let tres = try newCardInDeck("tres", in: engine)
        try engine.climb(tres, goods: 2, movingForward: time)
        let dos = try newCardInDeck("dos", in: engine)
        try engine.meet(dos)
        time.move(to: try #require(try engine.standing(of: dos.id, with: scheduler).due))
        let uno = try newCardInDeck("uno", in: engine)
        try engine.meet(uno)
        try newCardInDeck("abeja", in: engine)
        let cuatro = try newCardInDeck("cuatro", in: engine)
        try engine.flag(cuatro.id, note: note("Falta un ejemplo"))
        try newCardInDeck("cinco", deck: "Pausa", in: engine)
        try engine.setAside(deck: "Pausa")
        let unoDue = try #require(try engine.standing(of: uno.id, with: scheduler).due)
        let tresDue = try #require(try engine.standing(of: tres.id, with: scheduler).due)
        let tresDay = calendar.calendarDay(ofFichasDayOf: tresDue, startingAt: 4)

        let statistics = openStatistics()
        let byBack = statistics.lines.sorted { $0.backOrder < $1.backOrder }.map(\.name)

        #expect(statistics.lines.map(\.name) == ["abeja", "cinco", "cuatro", "dos", "tres", "uno"])
        #expect(
            statistics.lines.map(\.back) == [
                .new, .setAside, .flagged, .inReviews(.now), .inReviews(.on(tresDay, inThisYear: true)),
                .inReviews(.today(at: unoDue)),
            ])
        #expect(byBack == ["dos", "uno", "tres", "abeja", "cuatro", "cinco"])
    }

    // Each case's lines are a kind and a due time in quarter hours over
    // three days from midnight, nights between midnight and the start of
    // Ficha's day among them, where a card back later today can be due
    // after the midnight that starts a card's later day.
    @Test(
        "the list's Back sorts in a strict total order: the cards met by their due times, then new, flagged and set aside, over generated cases",
        .bug(id: 683), arguments: 0..<20)
    func theBackOrderIsStrictAndTotal(seed: Int) throws {
        let midnight = calendar.startOfDay(for: time.now)
        var random = SeededGenerator(seed: seed)
        var lines: [GeneratedLine] = []
        for _ in 0..<30 {
            let kind = Int.random(in: 0...3, using: &random)
            let quarters = Int.random(in: -1..<(3 * 24 * 4), using: &random)
            let due = kind != 0 || quarters < 0 ? nil : midnight + TimeInterval(quarters * 15 * 60)
            lines.append(GeneratedLine(kind: kind, due: due))
        }

        var broken: [String] = []
        for first in lines {
            for second in lines {
                let ruled = first.comesBefore(second)
                let alike = !ruled && !second.comesBefore(first)
                if (first.order < second.order) != ruled || (first.order == second.order) != alike {
                    broken.append("\(first) and \(second)")
                }
            }
        }
        #expect(broken.isEmpty, "Seed \(seed) orders these pairs against the rule: \(broken.prefix(3))")
    }

    // A picture deck's fronts share their question (ADR 0054), so the
    // back's first line names the card.
    @Test(
        "a card's name is its front's text, or its back's first line when its front has a picture or no text, or its front's text when its back has none",
        .bug(id: 683))
    func aCardsNameIsItsFrontOrItsBacksFirstLine() throws {
        let image = try engine.addImage(try picture(width: 40, height: 30))
        let painting = try card(
            nil, front: "¿Quién la pintó?", back: "La Gioconda\nLeonardo da Vinci, hacia 1503.", frontImage: image)
        try engine.create(painting)
        let portrait = try card(nil, front: "Retrato", back: "", frontImage: image, backImage: image)
        try engine.create(portrait)
        let sound = try #require(SoundName(rawValue: String(repeating: "a", count: 64) + ".m4a"))
        try engine.create(try card(nil, front: "", back: "Lluvia\nEl ruido de la lluvia.", frontSound: sound))
        try newCardInDeck("petricor", in: engine)

        let statistics = openStatistics()

        // The portrait's back has no text, so its front names it.
        #expect(statistics.lines.map(\.name) == ["La Gioconda", "Lluvia", "petricor", "Retrato"])
    }

    // La Gioconda lives in Arte and is also in Historia (#622).
    @Test(
        "choosing a card shows it whole, and Open in Cards opens it in the deck picked, or in its home deck in All decks",
        .bug(id: 683))
    func choosingACardShowsItAndOpensItInCards() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let inBoth = try #require(try engine.cards().first { $0.id == gioconda.id })

        var inHistoria = openStatistics(on: "Historia")
        let beforeChoosing = inHistoria.openInCards
        inHistoria.choose(gioconda.id)
        var inAllDecks = openStatistics()
        inAllDecks.choose(gioconda.id)
        let chosenInAllDecks = inAllDecks.chosenCard
        inAllDecks.choose(nil)

        #expect(beforeChoosing == nil)
        #expect(inHistoria.chosenCard?.card == inBoth)
        #expect(inHistoria.chosenCard?.name == "La Gioconda")
        #expect(inHistoria.openInCards == StatisticsState.CardToOpen(deck: "Historia", cardID: gioconda.id))
        #expect(chosenInAllDecks?.card == inBoth)
        #expect(inAllDecks.chosenCard == nil)
        inAllDecks.choose(gioconda.id)
        #expect(inAllDecks.openInCards == StatisticsState.CardToOpen(deck: "Arte", cardID: gioconda.id))
    }

    // La Gioconda lives in Arte; petricor in Default; Coliseo in Historia.
    @Test(
        "a card chosen goes, with Open in Cards, once what's picked no longer holds it, and a card outside what's picked can't be chosen",
        .bug(id: 683))
    func aCardOutsideWhatsPickedIsntChosen() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let petricor = try newCardInDeck("petricor", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)

        var statistics = openStatistics()
        statistics.choose(gioconda.id)
        let chosenInAllDecks = statistics.chosenCard?.name
        statistics.pick(.deck(Deck.defaultName))
        let chosenInDefault = statistics.chosenCard
        let openedInDefault = statistics.openInCards
        var inHistoria = openStatistics(on: "Historia")
        inHistoria.choose(petricor.id)
        var inDefault = openStatistics(on: Deck.defaultName)
        inDefault.choose(petricor.id)
        let chosenBeforeDeleting = inDefault.chosenCard?.name
        try engine.delete([petricor.id])
        inDefault.read()

        #expect(chosenInAllDecks == "La Gioconda")
        #expect(chosenInDefault == nil)
        #expect(openedInDefault == nil)
        #expect(inHistoria.chosenCard == nil)
        #expect(inHistoria.openInCards == nil)
        #expect(chosenBeforeDeleting == "petricor")
        #expect(inDefault.chosenCard == nil)
        #expect(inDefault.openInCards == nil)
    }

    @Test(
        "Show All shows the list in the window's place, and its Back the numbers again, the card chosen staying chosen",
        .bug(id: 683))
    func showAllAndBackKeepTheCardChosen() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        var statistics = openStatistics()
        let showedAllAtFirst = statistics.showsAll
        statistics.choose(petricor.id)

        statistics.showAll(true)
        let showedAll = statistics.showsAll
        let chosenInTheList = statistics.chosenCard?.name
        statistics.showAll(false)

        #expect(!showedAllAtFirst)
        #expect(showedAll)
        #expect(chosenInTheList == "petricor")
        #expect(!statistics.showsAll)
        #expect(statistics.chosenCard?.name == "petricor")
    }

    // Two cards say eco, one in Default and one in Historia.
    @Test("two cards never forgotten with the same name are listed by their ids", .bug(id: 683))
    func equalNamesGoByID() throws {
        let first = try newCardInDeck("eco", deck: "Historia", in: engine)
        let second = try newCardInDeck("eco", in: engine)
        let abeja = try newCardInDeck("abeja", in: engine)

        let statistics = openStatistics()

        #expect(statistics.lines.map(\.name) == ["abeja", "eco", "eco"])
        #expect(statistics.lines.map(\.id) == [abeja.id, first.id, second.id])
    }

    @Test(
        "Open in Cards chooses the card's deck in the Cards window, with no search, selects the card and scrolls to it",
        .bug(id: 683))
    func openInCardsShowsTheCardInItsDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try newCardInDeck("petricor", in: engine)
        let scheduler = ReviewSettings.defaults.scheduler
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        window.choose(.cards(.deck(Deck.defaultName)))
        window.search(for: "petri")

        window.showCard(gioconda.id, inDeck: "Historia")

        #expect(window.sidebarItem == .cards(.deck("Historia")))
        #expect(window.search == "")
        #expect(window.selectedRows.map(\.id) == [gioconda.id])
        #expect(window.cardToReveal == gioconda.id)
    }

    // Each card is met, then forgotten once, dos after uno, so dos comes
    // first.
    @Test(
        "the arrow keys move the choice through Hardest cards, from the first while none is chosen, staying at either end",
        .bug(id: 683))
    func theArrowKeysMoveThroughHardestCards() throws {
        for name in ["uno", "dos"] {
            let card = try newCardInDeck(name, in: engine)
            try engine.meet(card)
            try engine.reviewWhenDue(card, .again, movingForward: time)
        }
        let tres = try newCardInDeck("tres", in: engine)
        var statistics = openStatistics()

        statistics.moveChoiceInHardest(forward: true)
        let first = statistics.chosenCard?.name
        statistics.moveChoiceInHardest(forward: true)
        statistics.moveChoiceInHardest(forward: true)
        let atTheEnd = statistics.chosenCard?.name
        statistics.moveChoiceInHardest(forward: false)
        statistics.moveChoiceInHardest(forward: false)
        let backAtTheStart = statistics.chosenCard?.name
        // Tres, never forgotten, chosen in the list, isn't among the five.
        statistics.choose(tres.id)
        statistics.moveChoiceInHardest(forward: false)
        let fromOutside = statistics.chosenCard?.name

        #expect(first == "dos")
        #expect(atTheEnd == "uno")
        #expect(backAtTheStart == "dos")
        #expect(fromOutside == "dos")
    }
}

extension Engine {
    /// Adds `entry` to the review log as it comes from another device.
    fileprivate func receive(_ entry: ReviewLogEntry) throws {
        try write { db in try insert(entry, ids: ids, in: db) }
    }
}

/// A line of the list as a generated case makes it: its kind, 0 met in the
/// reviews, 1 new, 2 flagged and 3 set aside, and when a met card is due, or
/// nil while neither of its ways has a time.
private struct GeneratedLine: CustomStringConvertible {
    let kind: Int
    let due: Date?

    /// Where it sorts, as the state gives it.
    var order: StatisticsState.CardLine.BackOrder {
        let back: StatisticsState.CardLine.Back =
            switch kind {
            case 0: due.map { .inReviews(.today(at: $0)) } ?? .inReviews(.outOfReviews)
            case 1: .new
            case 2: .flagged
            default: .setAside
            }
        return StatisticsState.CardLine.BackOrder(of: back, due: due)
    }

    var description: String {
        "kind \(kind) due \(due.map(String.init(describing:)) ?? "never")"
    }

    /// Whether it comes before `other` by the rule: a kind before the next,
    /// and of two met cards, the one due sooner, one with no time last.
    func comesBefore(_ other: Self) -> Bool {
        guard kind == other.kind else {
            return kind < other.kind
        }
        return kind == 0 && (due ?? .distantFuture) < (other.due ?? .distantFuture)
    }
}

/// SplitMix64: numbers that look random, the same for the same seed in
/// every run.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}
