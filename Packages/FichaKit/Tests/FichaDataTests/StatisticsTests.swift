import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on Statistics, the Cards window's view behind the switch in its
/// toolbar (ADR 0058, ADR 0060), against an engine in memory whose cards are
/// reviewed from 9 in the morning of Wednesday, October 28, 2026, in Buenos
/// Aires, whose weeks start on Monday: the switch, what the sidebar lists
/// and picks with it, and the toolbar (#689); the Statistics button in a
/// deck's bar and a folder's (#690); the four numbers (#675); the calendar's
/// year and its ring (#682, #686); its hardest cards, its list of every
/// card and the order its Back sorts in (#683); and the card chosen, shown
/// as the Cards view shows its own, a double click that goes to it there
/// (#688), and its place, whose divider drags (#700).
struct StatisticsTests {
    let calendar: Calendar
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        var calendar = try buenosAiresCalendar()
        calendar.firstWeekday = 2
        self.calendar = calendar
        time = ManualTimeSource(now: try morning(of: 28, in: calendar))
        engine = try Engine(location: .inMemory, time: time, calendar: calendar)
    }

    /// The Cards window as it opens, with the cards read.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
    }

    /// The Cards window as the menu's Statistics… opens it, on All Decks,
    /// then on `group`, a deck or a folder, as its bar's Statistics button
    /// picks it, when it's given.
    private func openStatistics(on group: CardGroup? = nil) -> CardsWindowState {
        var window = openWindow()
        window.openFromMenu(.statistics)
        if let group {
            window.choose(.cards(group))
        }
        return window
    }

    @Test(
        "the window opens on the Cards view, the menu's Statistics… turns it to Statistics on All Decks, and Cards… back to the cards",
        .bug(id: 689))
    func theMenuOpensEitherView() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openWindow()
        let opened = (window.view, window.sidebarItem)

        window.openFromMenu(.statistics)
        let onStatistics = (window.view, window.sidebarItem)
        window.openFromMenu(.cards)

        #expect(opened.0 == .cards)
        #expect(opened.1 == .cards(.deck("Historia")))
        #expect(onStatistics.0 == .statistics)
        #expect(onStatistics.1 == .allDecks)
        #expect(window.view == .cards)
        #expect(window.sidebarItem == .cards(.deck("Historia")))
    }

    @Test(
        "with Statistics on, the sidebar lists All Decks first and no Ficha's Decks section, and with the cards no All Decks, which can't be chosen then",
        .bug(id: 689))
    func theSidebarFollowsTheSwitch() async throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let fichaDeck = try #require(FichaDeck.allCases.first)
        let file = try await engine.readFichaDeck(fichaDeck, at: try fichaDeckFileInTheRepo(of: fichaDeck))
        var window = openWindow()
        window.offerFichaDecks([fichaDeck: .success(file)])
        let withCards = window.sidebarSections.map(\.id)
        window.choose(.allDecks)
        let choseAllDecksWithCards = window.sidebarItem

        window.show(.statistics)

        #expect(withCards == [.decks, .fichaDecks])
        #expect(choseAllDecksWithCards == .cards(.deck("Historia")))
        #expect(window.sidebarSections.map(\.id) == [.allDecks, .decks])
        #expect(window.sidebarSections.first?.items == [.allDecks])
    }

    @Test(
        "the toolbar holds the switch, New Card and the search field with the cards, and the switch alone with Statistics",
        .bug(id: 689))
    func theToolbarFollowsTheSwitch() throws {
        var window = openWindow()
        let withCards = window.toolbarItems

        window.show(.statistics)

        #expect(withCards == [.viewSwitch, .newCard, .search])
        #expect(window.toolbarItems == [.viewSwitch])
    }

    // La Gioconda lives in Arte::Pintura and is also in Historia (#622),
    // met, then remembered on its first learning step. Coliseo, in
    // Historia, is met. Mate, in Arte::Escultura, is met. Petricor, in
    // Default, is new.
    @Test(
        "All Decks counts each card once, a folder each card of its decks once, and a deck its own, a card in two decks counting in each",
        .bug(id: 689))
    func theNumbersFollowWhatTheSidebarPicked() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Arte::Escultura")
        try engine.addToDeck([gioconda.id], deck: "Historia")
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let mate = try newCardInDeck("Mate", deck: "Arte::Escultura", in: engine)
        try newCardInDeck("petricor", in: engine)
        try engine.meet(gioconda)
        try engine.reviewWhenDue(gioconda, .good, movingForward: time)
        try engine.meet(coliseo)
        try engine.meet(mate)

        var window = openStatistics()
        let inAllDecks = window.statistics.numbers
        window.choose(.cards(.folder("Arte")))
        let inArte = (window.statistics.picked, window.statistics.numbers)
        window.choose(.cards(.deck("Historia")))
        let inHistoria = (window.statistics.picked, window.statistics.numbers)
        window.choose(.cards(.deck("Arte::Pintura")))
        let inPintura = window.statistics.numbers
        window.choose(.cards(.deck(Deck.defaultName)))

        #expect(inAllDecks == StatisticsNumbers(cardsSeen: 3, reviews: 4, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inArte.0 == .folder("Arte"))
        #expect(inArte.1 == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inHistoria.0 == .deck("Historia"))
        #expect(inHistoria.1 == StatisticsNumbers(cardsSeen: 2, reviews: 3, remembered: 1, rememberedOf: 1, days: 1))
        #expect(inPintura == StatisticsNumbers(cardsSeen: 1, reviews: 2, remembered: 1, rememberedOf: 1, days: 1))
        #expect(window.statistics.numbers == .zero)
        #expect(window.statistics.hasNoReview)
    }

    @Test(
        "turning Statistics on keeps a deck or a folder chosen, and turning back to the cards from All Decks chooses what was chosen before it",
        .bug(id: 689))
    func turningTheSwitchKeepsOrReturnsTheChoice() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openWindow()
        window.choose(.cards(.folder("Arte")))

        window.show(.statistics)
        let onTheFolder = (window.sidebarItem, window.statistics.picked)
        window.show(.cards)
        window.choose(.cards(.deck("Historia")))
        window.show(.statistics)
        let onTheDeck = (window.sidebarItem, window.statistics.picked)
        window.choose(.allDecks)
        let onAllDecks = window.statistics.picked
        window.show(.cards)

        #expect(onTheFolder.0 == .cards(.folder("Arte")))
        #expect(onTheFolder.1 == .folder("Arte"))
        #expect(onTheDeck.0 == .cards(.deck("Historia")))
        #expect(onTheDeck.1 == .deck("Historia"))
        #expect(onAllDecks == .allDecks)
        #expect(window.sidebarItem == .cards(.deck("Historia")))
    }

    @Test(
        "turning Statistics on from one of Ficha's decks chooses All Decks, and turning back chooses that deck again",
        .bug(id: 689))
    func turningStatisticsOnFromFichasDecksChoosesAllDecks() async throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let fichaDeck = try #require(FichaDeck.allCases.first)
        let file = try await engine.readFichaDeck(fichaDeck, at: try fichaDeckFileInTheRepo(of: fichaDeck))
        var window = openWindow()
        window.offerFichaDecks([fichaDeck: .success(file)])
        window.choose(.fichaDeck(fichaDeck))

        window.show(.statistics)
        let onStatistics = (window.sidebarItem, window.statistics.picked)
        window.show(.cards)

        #expect(onStatistics.0 == .allDecks)
        #expect(onStatistics.1 == .allDecks)
        #expect(window.sidebarItem == .fichaDeck(fichaDeck))
    }

    @Test(
        "a deck Statistics picked that's gone, renamed or deleted, leaves it on All Decks at the next read",
        .bug(id: 689))
    func aDeckGoneFallsBackToAllDecks() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("petricor", in: engine)
        var window = openStatistics(on: .deck("Historia"))
        let before = window.statistics.picked

        _ = try engine.deleteDeck("Historia")
        window.read(with: scheduler)

        #expect(before == .deck("Historia"))
        #expect(window.sidebarItem == .allDecks)
        #expect(window.statistics.picked == .allDecks)
        #expect(window.view == .statistics)
    }

    @Test(
        "Statistics in a deck's bar or its menu turns Statistics on for the deck, with the button on, and the same call turns it off; a folder's too",
        .bug(id: 690))
    func theBarsStatisticsButtonTurnsTheSwitch() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openWindow()
        let offAtFirst = window.isStatisticsButtonOn

        window.chooseStatistics(of: .deck("Historia"))
        let onTheDeck = (window.view, window.sidebarItem, window.statistics.picked, window.isStatisticsButtonOn)
        window.chooseStatistics(of: .deck("Historia"))
        let offAgain = (window.view, window.sidebarItem, window.isStatisticsButtonOn)
        window.chooseStatistics(of: .folder("Arte"))
        let onTheFolder = (window.view, window.statistics.picked, window.chosenFolderMenu?.folder)
        window.chooseStatistics(of: .deck("Historia"))
        let onAnotherDeck = (window.view, window.statistics.picked)
        window.chooseStatistics(of: .deck("Historia"))

        #expect(!offAtFirst)
        #expect(onTheDeck.0 == .statistics)
        #expect(onTheDeck.1 == .cards(.deck("Historia")))
        #expect(onTheDeck.2 == .deck("Historia"))
        #expect(onTheDeck.3)
        #expect(offAgain.0 == .cards)
        #expect(offAgain.1 == .cards(.deck("Historia")))
        #expect(!offAgain.2)
        #expect(onTheFolder.0 == .statistics)
        #expect(onTheFolder.1 == .folder("Arte"))
        #expect(onTheFolder.2 == "Arte")
        #expect(onAnotherDeck.0 == .statistics)
        #expect(onAnotherDeck.1 == .deck("Historia"))
        #expect(window.view == .cards)
        #expect(window.chosenDeckMenu?.deck.name == "Historia")
    }

    @Test("the window reads Statistics again once a review is logged", .bug(id: 675))
    func theNumbersFollowAReview() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        var window = openStatistics()
        let before = window.statistics.numbers
        let hadNoReview = window.statistics.hasNoReview

        try engine.meet(petricor)
        window.read(with: scheduler)

        #expect(before == .zero)
        #expect(hadNoReview)
        #expect(
            window.statistics.numbers
                == StatisticsNumbers(cardsSeen: 1, reviews: 1, remembered: 0, rememberedOf: 0, days: 1))
        #expect(!window.statistics.hasNoReview)
        #expect(window.statistics.failure == nil)
    }

    // Coliseo, in Historia, is met on Wednesday the 28th; petricor, in
    // Default, and La Gioconda, in Arte, on Thursday the 29th, today.
    @Test("the calendar shows this year's days of what's picked, January to December", .bug(id: 686))
    func theCalendarFollowsWhatsPicked() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.meet(coliseo)
        time.move(to: try morning(of: 29, in: calendar))
        try engine.meet(petricor)
        try engine.meet(gioconda)
        let today = calendar.startOfDay(for: time.now)
        let yesterday = calendar.startOfDay(for: try morning(of: 28, in: calendar))
        let newYear = try #require(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)))

        var window = openStatistics()
        let inAllDecks = window.statistics.reviewCalendar
        window.choose(.cards(.deck("Arte")))
        let inArte = window.statistics.reviewCalendar

        let daysInAllDecks = inAllDecks.days.filter { $0.day == yesterday || $0.day == today }
        let daysInArte = inArte.days.filter { $0.day == yesterday || $0.day == today }
        #expect(inAllDecks.year == 2026)
        #expect(inAllDecks.days.first?.day == newYear)
        #expect(inAllDecks.days.count == 365)
        #expect(daysInAllDecks == [ReviewsOnADay(day: yesterday, reviews: 1), ReviewsOnADay(day: today, reviews: 2)])
        #expect(daysInArte == [ReviewsOnADay(day: yesterday, reviews: 0), ReviewsOnADay(day: today, reviews: 1)])
    }

    // Petricor is met in December 2024, and Coliseo, in Historia, today,
    // October 28, 2026.
    @Test(
        "Statistics opens on this year, steps back as far as the first review's year and forward as far as this one, saying which step is off, and offers neither with no review",
        .bug(id: 686))
    func theYearStepsBetweenTheFirstReviewAndThisYear() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("abeja", deck: "Nuevas", in: engine)
        let now = time.now
        time.move(to: try #require(calendar.date(from: DateComponents(year: 2024, month: 12, day: 10, hour: 9))))
        try engine.meet(petricor)
        time.move(to: now)
        try engine.meet(coliseo)

        var window = openStatistics()
        let opened = (window.statistics.year, window.statistics.stepsBack, window.statistics.stepsForward)
        window.stepStatisticsYear(forward: false)
        let aYearBack = (window.statistics.reviewCalendar.year, window.statistics.stepsBack)
        window.stepStatisticsYear(forward: false)
        let atTheFirst = (window.statistics.year, window.statistics.stepsBack, window.statistics.stepsForward)
        window.stepStatisticsYear(forward: false)
        let stayed = window.statistics.year
        window.stepStatisticsYear(forward: true)
        window.stepStatisticsYear(forward: true)
        let backToThisYear = (window.statistics.year, window.statistics.stepsForward)
        window.stepStatisticsYear(forward: true)
        let pastThisYear = window.statistics.year
        window.choose(.cards(.deck("Nuevas")))

        #expect(opened.0 == 2026)
        #expect(opened.1)
        #expect(!opened.2)
        #expect(aYearBack.0 == 2025)
        #expect(aYearBack.1)
        #expect(atTheFirst.0 == 2024)
        #expect(!atTheFirst.1)
        #expect(atTheFirst.2)
        #expect(stayed == 2024)
        #expect(backToThisYear.0 == 2026)
        #expect(!backToThisYear.1)
        #expect(pastThisYear == 2026)
        #expect(!window.statistics.offersYearSteps)
        #expect(!window.statistics.stepsBack)
        #expect(!window.statistics.stepsForward)
        #expect(window.statistics.year == 2026)
    }

    // Petricor, in Default, is met in 2024; Coliseo, in Historia, today.
    @Test(
        "another pick keeps the year shown while its reviews reach it, and goes back to this year otherwise",
        .bug(id: 686))
    func anotherPickKeepsTheYearWhileItsReviewsReachIt() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let now = time.now
        time.move(to: try #require(calendar.date(from: DateComponents(year: 2024, month: 12, day: 10, hour: 9))))
        try engine.meet(petricor)
        time.move(to: now)
        try engine.meet(coliseo)

        var window = openStatistics()
        window.stepStatisticsYear(forward: false)
        window.choose(.cards(.deck(Deck.defaultName)))
        let inDefault = window.statistics.year
        window.choose(.cards(.deck("Historia")))

        #expect(inDefault == 2025)
        #expect(window.statistics.year == 2026)
        #expect(window.statistics.reviewCalendar.year == 2026)
    }

    // Petricor is met today, Wednesday the 28th; the calendar's weeks start
    // on Monday.
    @Test(
        "the calendar's ring starts on today as the calendar takes the keyboard, a click puts it on a day, the arrow keys move it, and a day outside the calendar holds none",
        .bug(id: 682))
    func theRingMovesThroughTheCalendar() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        try engine.meet(petricor)
        let today = calendar.startOfDay(for: time.now)
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))
        let aWeekAgo = try #require(calendar.date(byAdding: .day, value: -7, to: today))
        let nextYear = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 5)))
        var window = openStatistics()
        let beforeTheKeyboard = window.statistics.ringedDay

        window.startStatisticsRing()
        let started = window.statistics.ringed
        window.moveStatisticsRing(.dayBefore)
        let movedBack = window.statistics.ringedDay
        window.startStatisticsRing()
        let startedAgain = window.statistics.ringedDay
        window.ringInStatistics(aWeekAgo)
        let clicked = window.statistics.ringedDay
        window.moveStatisticsRing(.weekAfter)
        let movedAWeek = window.statistics.ringedDay
        window.read(with: scheduler)
        let afterARead = window.statistics.ringedDay
        window.ringInStatistics(nextYear)

        #expect(beforeTheKeyboard == nil)
        #expect(started == ReviewsOnADay(day: today, reviews: 1))
        #expect(movedBack == yesterday)
        #expect(startedAgain == yesterday)
        #expect(clicked == aWeekAgo)
        #expect(movedAWeek == today)
        #expect(afterARead == today)
        #expect(window.statistics.ringedDay == nil)
        #expect(window.statistics.ringed == nil)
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

        let window = openStatistics()

        #expect(window.statistics.hardest.map(\.name) == ["siete", "seis", "cinco", "cuatro", "tres"])
        #expect(window.statistics.hardest.map(\.forgot) == [6, 5, 4, 3, 3])
        #expect(
            window.statistics.lines.map(\.name) == [
                "siete", "seis", "cinco", "cuatro", "tres", "dos", "uno", "abeja", "zorro",
            ])
        #expect(window.statistics.lines.map(\.forgot) == [6, 5, 4, 3, 3, 2, 1, 0, 0])
        #expect(window.statistics.lines.map(\.seen) == [7, 6, 5, 4, 4, 3, 2, 0, 2])
    }

    @Test("Hardest cards lists fewer than five when fewer were forgotten, and none when none was", .bug(id: 683))
    func hardestCardsListsFewerOrNone() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let ataraxia = try newCardInDeck("ataraxia", in: engine)
        try engine.meet(petricor)
        try engine.meet(ataraxia)
        var window = openStatistics()
        let beforeForgetting = window.statistics.hardest
        let listed = window.statistics.lines.map(\.name)

        try engine.reviewWhenDue(petricor, .again, movingForward: time)
        window.read(with: scheduler)

        // Each first review, an again, met its card.
        #expect(beforeForgetting.isEmpty)
        #expect(listed == ["ataraxia", "petricor"])
        #expect(window.statistics.hardest.map(\.name) == ["petricor"])
        #expect(window.statistics.hardest.map(\.forgot) == [1])
    }

    // Petricor, in Default, and Coliseo, in Historia, are each met and
    // forgotten once.
    @Test(
        "Hardest cards and the list hold only the cards of the deck the sidebar picked, with a Deck column in All Decks and a folder",
        .bug(id: 683), .bug(id: 689))
    func hardestCardsAndTheListFollowTheSidebar() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        for card in [petricor, coliseo] {
            try engine.meet(card)
            try engine.reviewWhenDue(card, .again, movingForward: time)
        }
        try newCardInDeck("Mate", deck: "Arte::Escultura", in: engine)

        var window = openStatistics()
        let inAllDecks = window.statistics.hardest.map(\.name)
        let showedDecks = window.statistics.showsDecks
        window.choose(.cards(.deck("Historia")))

        #expect(inAllDecks == ["Coliseo", "petricor"])
        #expect(showedDecks)
        #expect(window.statistics.hardest.map(\.name) == ["Coliseo"])
        #expect(window.statistics.lines.map(\.name) == ["Coliseo"])
        #expect(!window.statistics.showsDecks)
        window.choose(.cards(.folder("Arte")))
        #expect(window.statistics.picked == .folder("Arte"))
        #expect(window.statistics.showsDecks)
    }

    // Tres climbed out of its learning steps, back on a later day. Dos was
    // met, and uno once dos was due again, so uno waits on its first
    // learning step while dos is due. Abeja is new; cuatro is flagged,
    // cinco's deck, Pausa, is set aside, and seis is set aside on its own.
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
        let seis = try newCardInDeck("seis", in: engine)
        try engine.bury(seis.id)
        let unoDue = try #require(try engine.standing(of: uno.id, with: scheduler).due)
        let tresDue = try #require(try engine.standing(of: tres.id, with: scheduler).due)
        let tresDay = calendar.calendarDay(ofFichasDayOf: tresDue, startingAt: 4)

        let window = openStatistics()
        let byBack = window.statistics.lines.sorted { $0.backOrder < $1.backOrder }.map(\.name)
        let byBackButSeis = byBack.filter { $0 != "seis" }

        #expect(window.statistics.lines.map(\.name) == ["abeja", "cinco", "cuatro", "dos", "seis", "tres", "uno"])
        #expect(
            window.statistics.lines.map(\.back) == [
                .new, .setAside, .flagged, .inReviews(.now), .setAside, .inReviews(.on(tresDay, inThisYear: true)),
                .inReviews(.today(at: unoDue)),
            ])
        #expect(byBackButSeis == ["dos", "uno", "tres", "abeja", "cuatro", "cinco"])
        #expect(byBack.suffix(2).sorted() == ["cinco", "seis"])
    }

    // Each case's lines are a kind and, for a card met, a due time in
    // quarter hours over three days from midnight, so due times after
    // midnight and before the start of Ficha's day are among them: the
    // order reads the due time itself, never the calendar day it falls on.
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

        let window = openStatistics()

        // The portrait's back has no text, so its front names it.
        #expect(window.statistics.lines.map(\.name) == ["La Gioconda", "Lluvia", "petricor", "Retrato"])
    }

    // La Gioconda lives in Arte and is also in Historia (#622), met once.
    @Test(
        "the card chosen in Statistics shows as the Cards view's detail takes it, with its actions, Edit first among them",
        .bug(id: 688))
    func theCardChosenShowsAsTheCardsViewShowsIt() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.meet(gioconda)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let inBoth = try #require(try engine.cards().first { $0.id == gioconda.id })

        var window = openStatistics(on: .deck("Historia"))
        let beforeChoosing = window.detail
        window.chooseInStatistics(gioconda.id)

        guard case .card(let row, let reviewLog) = window.detail else {
            Issue.record("The detail shows no card once La Gioconda is chosen: \(window.detail)")
            return
        }
        let reviewsLogged = try reviewLog?.get().count
        #expect(beforeChoosing == .noCardSelected)
        #expect(window.chosenInStatistics == gioconda.id)
        #expect(row.card == inBoth)
        #expect(reviewsLogged == 1)
        #expect(
            window.actions == [.edit, .flag, .setAside, .changeDeck, .addToDeck, .removeFromThisDeck, .delete])
    }

    // Petricor, in Default, is met and forgotten once; abeja, in Default
    // too, is new; Coliseo, in Historia, is met.
    @Test(
        "an edit or a delete of the card chosen in Statistics shows in its lists and numbers, and a card outside what's picked can't be chosen",
        .bug(id: 688))
    func anEditOrADeleteFollowsInStatistics() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        try newCardInDeck("abeja", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.meet(petricor)
        try engine.reviewWhenDue(petricor, .again, movingForward: time)
        try engine.meet(coliseo)
        var window = openStatistics(on: .deck(Deck.defaultName))
        window.chooseInStatistics(coliseo.id)
        let outside = window.chosenInStatistics
        window.chooseInStatistics(petricor.id)

        window.startEditing()
        window.saveCard(try card(nil, front: "petricor, el olor", back: "El olor de la lluvia"))
        let afterTheEdit = (window.statistics.hardest.map(\.name), window.statistics.lines.map(\.name))
        let chosenAfterTheEdit = window.chosenInStatistics
        window.askToDelete()
        window.delete(window.selectedRows)
        // The app reads again as the engine says the cards changed.
        window.read(with: scheduler)

        #expect(outside == nil)
        #expect(afterTheEdit.0 == ["petricor, el olor"])
        #expect(afterTheEdit.1 == ["petricor, el olor", "abeja"])
        #expect(chosenAfterTheEdit == petricor.id)
        #expect(window.statistics.lines.map(\.name) == ["abeja"])
        #expect(window.statistics.numbers == .zero)
        #expect(window.chosenInStatistics == nil)
        #expect(window.detail == .noCardSelected)
    }

    // La Gioconda lives in Arte::Pintura and is also in Historia (#622).
    @Test(
        "a double click on a row goes to its card in the Cards view, chosen or not, in the deck picked or else its home deck",
        .bug(id: 688))
    func aDoubleClickGoesToTheCardInItsDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        let petricor = try newCardInDeck("petricor", in: engine)

        var inHistoria = openStatistics(on: .deck("Historia"))
        let fromHistoria = inHistoria.cardToOpen(gioconda.id)
        let notInHistoria = inHistoria.cardToOpen(petricor.id)
        inHistoria.openInCards(gioconda.id)
        var inArte = openStatistics(on: .folder("Arte"))
        let fromArte = inArte.cardToOpen(gioconda.id)
        var inAllDecks = openStatistics()
        inAllDecks.chooseInStatistics(petricor.id)
        let fromAllDecks = inAllDecks.cardToOpen(gioconda.id)
        inAllDecks.openInCards(gioconda.id)
        inArte.openInCards(petricor.id)

        #expect(fromHistoria == CardsWindowState.CardToOpen(deck: "Historia", cardID: gioconda.id))
        #expect(notInHistoria == nil)
        #expect(inHistoria.view == .cards)
        #expect(inHistoria.sidebarItem == .cards(.deck("Historia")))
        #expect(inHistoria.selectedRows.map(\.id) == [gioconda.id])
        #expect(inHistoria.cardToReveal == gioconda.id)
        #expect(fromArte == CardsWindowState.CardToOpen(deck: "Arte::Pintura", cardID: gioconda.id))
        #expect(fromAllDecks == CardsWindowState.CardToOpen(deck: "Arte::Pintura", cardID: gioconda.id))
        #expect(inAllDecks.view == .cards)
        #expect(inAllDecks.sidebarItem == .cards(.deck("Arte::Pintura")))
        #expect(inAllDecks.selectedRows.map(\.id) == [gioconda.id])
        #expect(inAllDecks.chosenInStatistics == nil)
        #expect(inArte.view == .statistics)
    }

    @Test(
        "Show All shows the list in place of the numbers, and its Back the numbers again, the card chosen staying chosen",
        .bug(id: 683))
    func showAllAndBackKeepTheCardChosen() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        var window = openStatistics()
        let showedAllAtFirst = window.statistics.showsAll
        window.chooseInStatistics(petricor.id)

        window.showAllInStatistics(true)
        let showedAll = window.statistics.showsAll
        let chosenInTheList = window.chosenInStatistics
        window.showAllInStatistics(false)

        #expect(!showedAllAtFirst)
        #expect(showedAll)
        #expect(chosenInTheList == petricor.id)
        #expect(!window.statistics.showsAll)
        #expect(window.chosenInStatistics == petricor.id)
    }

    // Two cards say eco, one in Default and one in Historia.
    @Test("two cards never forgotten with the same name are listed by their ids", .bug(id: 683))
    func equalNamesGoByID() throws {
        let first = try newCardInDeck("eco", deck: "Historia", in: engine)
        let second = try newCardInDeck("eco", in: engine)
        let abeja = try newCardInDeck("abeja", in: engine)

        let window = openStatistics()

        #expect(window.statistics.lines.map(\.name) == ["abeja", "eco", "eco"])
        #expect(window.statistics.lines.map(\.id) == [abeja.id, first.id, second.id])
    }

    @Test(
        "showing a card in its deck chooses the deck in the Cards view, with no search, selects the card and scrolls to it",
        .bug(id: 683))
    func openInCardsShowsTheCardInItsDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try newCardInDeck("petricor", in: engine)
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
        var window = openStatistics()
        func chosen() -> String? {
            window.chosenInStatistics.flatMap { window.statistics.line(of: $0)?.name }
        }

        window.moveChoiceInHardest(forward: true)
        let first = chosen()
        window.moveChoiceInHardest(forward: true)
        window.moveChoiceInHardest(forward: true)
        let atTheEnd = chosen()
        window.moveChoiceInHardest(forward: false)
        window.moveChoiceInHardest(forward: false)
        let backAtTheStart = chosen()
        // Tres, never forgotten, chosen in the list, isn't among the five.
        window.chooseInStatistics(tres.id)
        window.moveChoiceInHardest(forward: false)
        let fromOutside = chosen()

        #expect(first == "dos")
        #expect(atTheEnd == "uno")
        #expect(backAtTheStart == "dos")
        #expect(fromOutside == "dos")
    }

    @Test(
        "turning Statistics on with nothing chosen chooses All Decks, and turning back chooses nothing again",
        .bug(id: 689))
    func turningStatisticsOnFromNothingChosen() throws {
        var window = openWindow()
        let opened = window.sidebarItem

        window.show(.statistics)
        let onStatistics = window.sidebarItem
        window.show(.cards)

        #expect(opened == nil)
        #expect(onStatistics == .allDecks)
        #expect(window.sidebarItem == nil)
        #expect(window.view == .cards)
    }

    @Test(
        "while a card is edited, neither the switch, ⌘1, ⌘2 nor a double click change the view or the deck chosen",
        .bug(id: 689), .bug(id: 688))
    func theSwitchWaitsWhileACardIsEdited() throws {
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.meet(coliseo)
        var inCards = openWindow()
        inCards.select([coliseo.id])
        inCards.startEditing()
        var inStatistics = openStatistics(on: .deck("Historia"))
        inStatistics.chooseInStatistics(coliseo.id)
        inStatistics.startEditing()

        inCards.show(.statistics)
        inStatistics.show(.cards)
        inStatistics.openInCards(coliseo.id)

        #expect(inCards.editing != nil)
        #expect(inCards.view == .cards)
        #expect(inCards.sidebarItem == .cards(.deck("Historia")))
        #expect(inStatistics.editing != nil)
        #expect(inStatistics.view == .statistics)
        #expect(inStatistics.chosenInStatistics == coliseo.id)
    }

    // Petricor is met in 2024; Coliseo, in Historia, today.
    @Test(
        "the menu's Statistics… on a deck's Statistics a year back goes to All Decks and this year, and Cards… back to the deck",
        .bug(id: 689), .bug(id: 686))
    func theMenuOnStatisticsGoesToAllDecksAndThisYear() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.addToDeck([petricor.id], deck: "Historia")
        let now = time.now
        time.move(to: try #require(calendar.date(from: DateComponents(year: 2024, month: 12, day: 10, hour: 9))))
        try engine.meet(petricor)
        time.move(to: now)
        try engine.meet(coliseo)
        var window = openStatistics(on: .deck("Historia"))
        window.stepStatisticsYear(forward: false)
        let stepped = window.statistics.year

        window.openFromMenu(.statistics)
        let fromTheMenu = (window.view, window.sidebarItem, window.statistics.year)
        window.openFromMenu(.cards)

        #expect(stepped == 2025)
        #expect(fromTheMenu.0 == .statistics)
        #expect(fromTheMenu.1 == .allDecks)
        #expect(fromTheMenu.2 == 2026)
        #expect(window.view == .cards)
        #expect(window.sidebarItem == .cards(.deck("Historia")))
    }

    // La Gioconda lives in Arte::Pintura and is also in Historia (#622).
    @Test(
        "the card chosen in All Decks or a folder offers the Cards view's actions but Remove from This Deck, and choosing none shows none",
        .bug(id: 688))
    func theCardChosenOutsideADeckOffersNoRemoveFromThisDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.meet(gioconda)

        var inAllDecks = openStatistics()
        inAllDecks.chooseInStatistics(gioconda.id)
        let allDecksActions = inAllDecks.actions
        inAllDecks.chooseInStatistics(nil)
        var inArte = openStatistics(on: .folder("Arte"))
        inArte.chooseInStatistics(gioconda.id)

        #expect(allDecksActions == [.edit, .flag, .setAside, .changeDeck, .addToDeck, .delete])
        #expect(inArte.actions == [.edit, .flag, .setAside, .changeDeck, .addToDeck, .delete])
        #expect(inAllDecks.chosenInStatistics == nil)
        #expect(inAllDecks.detail == .noCardSelected)
    }

    @Test(
        "the review panel's ask for one of Ficha's decks, waiting while Statistics is on, turns the switch to the cards as How fast? asks",
        .bug(id: 689))
    func anAskForOneOfFichasDecksTurnsToTheCards() async throws {
        let pinturas = try await engine.readFichaDeck(.pinturas, at: try fichaDeckFileInTheRepo(of: .pinturas))
        try newCardInDeck("serendipia", deck: "Lenguaje", in: engine)
        var window = openStatistics()
        window.offerFichaDecks([.pinturas: .success(pinturas)])

        window.askToMakeDeck()
        window.askToAddFichaDeck(.pinturas)
        window.cancelQuestion()

        #expect(window.view == .cards)
        #expect(window.sidebarItem == .fichaDeck(.pinturas))
        #expect(window.howFast?.subject == .fichaDeck(.pinturas))
    }

    @Test(
        "before any drag, the chosen card's place takes half the width beside Hardest cards and a third beside the list",
        .bug(id: 700))
    func theCardsPlaceStartsAtAShare() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openStatistics()

        let besideHardest = window.statisticsCardWidth(in: 900, at: .normal)
        window.showAllInStatistics(true)
        let besideTheList = window.statisticsCardWidth(in: 900, at: .normal)

        #expect(besideHardest == 450)
        #expect(besideTheList == 300)
    }

    @Test(
        "a width dragged to is kept apart beside Hardest cards and beside the list, and a new window opened with the kept widths shows them",
        .bug(id: 700))
    func theCardsPlaceKeepsTheWidthsGiven() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openStatistics()

        window.giveStatisticsCardWidth(500, in: 900, at: .normal)
        window.showAllInStatistics(true)
        let listBeforeItsOwn = window.statisticsCardWidth(in: 900, at: .normal)
        window.giveStatisticsCardWidth(400, in: 900, at: .normal)
        var next = engine.openCardsWindow(with: scheduler, statisticsCardWidths: window.statisticsCardPlace.given)
        next.read(with: scheduler)
        next.openFromMenu(.statistics)
        let nextBesideHardest = next.statisticsCardWidth(in: 900, at: .normal)
        next.showAllInStatistics(true)

        #expect(listBeforeItsOwn == 300)
        #expect(window.statisticsCardPlace.given == [.hardestCards: 500, .list: 400])
        #expect(nextBesideHardest == 500)
        #expect(next.statisticsCardWidth(in: 900, at: .normal) == 400)
    }

    @Test(
        "a width past the limits is held to them, 260 points for the card and 320 beside Hardest cards, and a kept width comes back when the room does",
        .bug(id: 700))
    func theCardsPlaceStaysWithinItsLimits() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openStatistics()

        window.giveStatisticsCardWidth(800, in: 900, at: .normal)
        let tooWide = window.statisticsCardWidth(in: 900, at: .normal)
        window.giveStatisticsCardWidth(100, in: 900, at: .normal)
        let tooNarrow = window.statisticsCardWidth(in: 900, at: .normal)
        window.giveStatisticsCardWidth(500, in: 900, at: .normal)
        let inLessRoom = window.statisticsCardWidth(in: 700, at: .normal)
        let roomBack = window.statisticsCardWidth(in: 900, at: .normal)

        #expect(tooWide == 580)
        #expect(tooNarrow == 260)
        #expect(inLessRoom == 380)
        #expect(roomBack == 500)
    }

    @Test(
        "beside the list, the card's place leaves it 480 points, so its five columns' headers stay whole",
        .bug(id: 700))
    func theListKeepsItsColumns() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openStatistics()
        window.showAllInStatistics(true)

        window.giveStatisticsCardWidth(800, in: 900, at: .normal)

        #expect(window.statisticsCardWidth(in: 900, at: .normal) == 420)
    }

    @Test(
        "where what's beside the card needs more than its least, as the list's columns at the app's size, the card leaves it that",
        .bug(id: 700))
    func theCardsPlaceLeavesWhatTheNeighborNeeds() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openStatistics()
        window.showAllInStatistics(true)

        let first = window.statisticsCardWidth(in: 1200, at: .normal, neighborAtLeast: 900)
        window.giveStatisticsCardWidth(800, in: 1200, at: .normal, neighborAtLeast: 700)
        let given = window.statisticsCardWidth(in: 1200, at: .normal)
        window.giveStatisticsCardWidth(1000, in: 1200, at: .normal, neighborAtLeast: 100)
        let besideLessThanItsLeast = window.statisticsCardWidth(in: 1200, at: .normal, neighborAtLeast: 100)

        #expect(first == 300)
        #expect(given == 500)
        #expect(besideLessThanItsLeast == 720)
    }

    @Test(
        "a kept width that isn't one, not a number, negative or zero, is left out, and the others stay",
        .bug(id: 700))
    func theCardsPlaceLeavesOutWidthsThatArent() {
        let nan = StatisticsCardPlace(given: [.hardestCards: .nan, .list: 400])
        let negative = StatisticsCardPlace(given: [.hardestCards: -10, .list: 400])
        let zero = StatisticsCardPlace(given: [.hardestCards: 0, .list: 400])

        #expect(nan.given == [.list: 400])
        #expect(negative.given == [.list: 400])
        #expect(zero.given == [.list: 400])
    }

    @Test("the limits of the chosen card's place grow with the app's size", .bug(id: 700))
    func theCardsPlaceLimitsGrowWithTheSize() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let large = try #require(CardSize(percent: 200))
        var window = openStatistics()

        window.giveStatisticsCardWidth(100, in: 1600, at: large)
        let tooNarrow = window.statisticsCardWidth(in: 1600, at: large)
        window.giveStatisticsCardWidth(1500, in: 1600, at: large)
        let tooWide = window.statisticsCardWidth(in: 1600, at: large)

        #expect(tooNarrow == 520)
        #expect(tooWide == 960)
    }

    @Test(
        "where the room holds neither limit whole, the chosen card's place gives way first, down to a third of the room",
        .bug(id: 700))
    func theCardsPlaceGivesWayFirst() throws {
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        let large = try #require(CardSize(percent: 200))
        let window = openStatistics()

        #expect(window.statisticsCardWidth(in: 560, at: .normal) == 240)
        #expect(window.statisticsCardWidth(in: 900, at: large) == 300)
    }

    @Test(
        "over generated rooms, sizes and drags, the card's place keeps its limits while the room holds them, gives way first, and never leaves less than a third of the room",
        .bug(id: 700))
    func theCardsPlaceRuleHoldsOverGeneratedCases() throws {
        var generator = SeededGenerator(seed: 700)
        for _ in 0..<2000 {
            let size = CardSize.steps[Int.random(in: 0..<CardSize.steps.count, using: &generator)]
            let neighbor = StatisticsCardPlace.Neighbor.allCases.randomElement(using: &generator) ?? .list
            let room = Double(Int.random(in: 300...3000, using: &generator))
            var place = StatisticsCardPlace()
            if Bool.random(using: &generator) {
                let dragRoom = Double(Int.random(in: 300...3000, using: &generator))
                let given = Double(Int.random(in: -200...3000, using: &generator))
                place.give(given, beside: neighbor, in: dragRoom, at: size)
            }
            let width = place.width(beside: neighbor, in: room, at: size)
            let leastCard = size.scaled(260)
            let leastNeighbor = size.scaled(neighbor.leastWidth)
            let label = "room \(room) at \(size.percent)% beside \(neighbor), given \(place.given)"

            if room >= leastCard + leastNeighbor {
                #expect(width >= leastCard - 0.001, "\(label): \(width)")
                #expect(room - width >= leastNeighbor - 0.001, "\(label): \(width)")
            } else {
                #expect(abs(width - max(room - leastNeighbor, min(leastCard, room / 3))) < 0.001, "\(label): \(width)")
            }
            #expect(width >= min(leastCard, room / 3) - 0.001, "\(label): \(width)")
            #expect(width <= room, "\(label): \(width)")
        }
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
