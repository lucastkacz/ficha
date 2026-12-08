import FichaCore
import FichaData
import Foundation
import GRDB
import Testing

/// Tests on the Cards window's decks (ADR 0024): the sidebar's Your Decks
/// section, choosing a deck, and Change Deck… with its sheet and New Deck…, on
/// the default scheduler. They start at 9 in the morning in Buenos Aires, when
/// active hours start.
struct CardsWindowDecksTests {
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        let calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    }

    // Each card met the day before is due but guernica, set aside on its
    // own, which Pintura's grid lists and its count holds, though not among
    // those due (#539). Música::Tango has no card. The three cards came in
    // at once, so the queue has Default, Arte and Arte::Pintura by their
    // names, and the folder Arte sits where Arte::Pintura would.
    @Test(
        "the Your Decks section, first in the sidebar, lists every deck, Default first while it holds cards, each with its own due cards alone, and a folder for each first level of a deck's whole name, beside a deck of the same name",
        .bug(id: 540), .bug(id: 620))
    func theDecksSection() throws {
        let gioconda = try engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo."))
        let guernica = try engine.create(card(.concept, front: "Guernica", back: "De Picasso."))
        let pieta = try engine.create(card(.concept, front: "La Piedad", back: "De Miguel Ángel."))
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        for met in [gioconda, guernica, pieta, petricor] {
            try engine.meet(met)
        }
        try engine.changeDeck(of: [gioconda.id, guernica.id], to: "Arte::Pintura")
        try engine.changeDeck(of: [pieta.id], to: "Arte")
        try engine.makeDeck(named: "Música::Tango")
        try engine.bury(guernica.id)
        time.advance(by: days(1))

        let window = openWindow()

        #expect(window.sidebarSections.map(\.id) == [.decks])
        #expect(
            window.sidebarRows.outline == ["Default 1", "Arte 1", "[Arte] 1", "  Pintura 1", "[Música] 0", "  Tango 0"])
        #expect(
            window.sidebarSections[0].items
                == [
                    CardGroup.deck(Deck.defaultName), .deck("Arte"), .folder("Arte"), .deck("Arte::Pintura"),
                    .folder("Música"), .deck("Música::Tango"),
                ].map { .cards($0) })
    }

    @Test(
        "choosing a deck lists its own cards alone, and choosing a folder those of its decks; once Default holds none, the sidebar goes back to the first deck of the queue new cards come from",
        .bug(id: 536), .bug(id: 620))
    func choosingADeck() throws {
        let gioconda = try engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo."))
        let pieta = try engine.create(card(.concept, front: "La Piedad", back: "De Miguel Ángel."))
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try engine.changeDeck(of: [gioconda.id], to: "Arte::Pintura")
        try engine.changeDeck(of: [pieta.id], to: "Arte")
        var window = openWindow()

        window.choose(.cards(.deck("Arte")))
        let arte = window.listedCardIDs
        window.choose(.cards(.folder("Arte")))
        let folder = window.listedCardIDs
        window.choose(.cards(.deck(Deck.defaultName)))
        let defaults = window.listedCardIDs
        try engine.changeDeck(of: [petricor.id], to: "Lenguaje")
        window.read(with: scheduler)

        #expect(arte == [pieta.id])
        #expect(folder == [gioconda.id])
        #expect(defaults == [petricor.id])
        #expect(window.sidebarItem == .cards(.deck("Arte")))
        #expect(window.deckRows.map(\.id) == ["Arte", "Arte::Pintura", "Lenguaje"])
    }

    @Test(
        "each folder in the sidebar starts open, and stays closed once Lucas closes it, until he opens it",
        .bug(id: 620))
    func foldersOpenAndClose() throws {
        try engine.makeDeck(named: "Arte::Pintura")
        var window = openWindow()
        let atFirst = window.isFolderOpen("Arte")

        window.setFolderOpen(false, "Arte")
        window.read(with: scheduler)
        let closed = window.isFolderOpen("Arte")
        window.setFolderOpen(true, "Arte")

        #expect(atFirst)
        #expect(!closed)
        #expect(window.isFolderOpen("Arte"))
    }

    @Test(
        "closing a folder while one of its decks is chosen chooses the folder, as Finder does, and closing another leaves the choice as it was"
    )
    func closingAFolderChoosesItInPlaceOfItsDeck() throws {
        try engine.makeDeck(named: "Arte::Pintura")
        try engine.makeDeck(named: "Lenguaje::Lunfardo")
        var window = openWindow()
        window.choose(.cards(.deck("Arte::Pintura")))

        window.setFolderOpen(false, "Lenguaje")
        let otherClosed = window.sidebarItem
        window.setFolderOpen(false, "Arte")

        #expect(otherClosed == .cards(.deck("Arte::Pintura")))
        #expect(window.sidebarItem == .cards(.folder("Arte")))
        #expect(!window.isFolderOpen("Arte"))
    }

    @Test("Change Deck… is offered with one card or several selected, and not with none")
    func changeDeckIsOffered() throws {
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        let ubuntu = try engine.create(card(.concept, front: "ubuntu", back: "Soy porque somos."))
        var window = openWindow()
        let withNone = window.actions

        window.select([petricor.id])
        let withOne = window.actions
        window.select([petricor.id, ubuntu.id])

        #expect(!withNone.contains(.changeDeck))
        #expect(withOne.contains(.changeDeck))
        #expect(window.actions.contains(.changeDeck))
    }

    @Test(
        "Change Deck… asks with every deck by its whole name, Default too, on the deck the cards all live in, and Move moves them, keeping their progress",
        .bug(id: 620))
    func changeDeckMovesTheCards() throws {
        let gioconda = try engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo."))
        let pieta = try engine.create(card(.concept, front: "La Piedad", back: "De Miguel Ángel."))
        try engine.meet(gioconda)
        try engine.meet(pieta)
        try engine.changeDeck(of: [gioconda.id, pieta.id], to: "Arte")
        try engine.makeDeck(named: "Arte::Escultura")
        time.advance(by: days(1))
        let standing = try engine.standing(of: gioconda.id, with: scheduler)
        var window = openWindow()
        window.select([gioconda.id, pieta.id])

        window.askToChangeDeck()
        let asked = window.deckChangeAsked
        let choices = window.deckChoices.outline
        window.chooseInDeckChange("Arte::Escultura")
        window.changeDeck()

        #expect(asked == DeckChangeAsked(cardIDs: [gioconda.id, pieta.id], chosen: "Arte"))
        #expect(choices == ["Default 0", "Arte 2", "Arte › Escultura 0"])
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.deck) == ["Arte::Escultura", "Arte::Escultura"])
        #expect(try engine.standing(of: gioconda.id, with: scheduler) == standing)
        // Arte, emptied, is named as the folder, so Your Decks no longer
        // lists it.
        #expect(window.sidebarRows.outline == ["[Arte] 2", "  Escultura 2"])
    }

    @Test("Change Deck… starts on no deck for cards that live in several, and Move does nothing until Lucas picks one")
    func changeDeckWithCardsInSeveralDecks() throws {
        let gioconda = try engine.create(card(.concept, front: "La Gioconda", back: "De Leonardo."))
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try engine.changeDeck(of: [gioconda.id], to: "Arte::Pintura")
        try engine.changeDeck(of: [petricor.id], to: "Arte::Escultura")
        var window = openWindow()
        window.choose(.cards(.folder("Arte")))
        window.select([gioconda.id, petricor.id])

        window.askToChangeDeck()
        window.changeDeck()
        let afterMove = window.deckChangeAsked
        window.chooseInDeckChange("Música")
        window.chooseInDeckChange(Deck.defaultName)
        window.changeDeck()

        #expect(afterMove == DeckChangeAsked(cardIDs: [gioconda.id, petricor.id], chosen: nil))
        #expect(window.question == nil)
        #expect(try engine.cards().map(\.deck) == [Deck.defaultName, Deck.defaultName])
    }

    @Test(
        "New Deck… in Change Deck refuses Default's name, lists the deck it names, by its whole name, chosen, and Move makes it alone; Cancel makes none",
        .bug(id: 620))
    func newDeckInChangeDeck() throws {
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        try engine.makeDeck(named: "Arte")
        var window = openWindow()
        window.select([petricor.id])

        window.askToChangeDeck()
        window.askForNewDeck()
        let blank = window.newDeckEntry(" :: ")
        let defaultsName = window.newDeckEntry("default")
        window.chooseNewDeck("Default")
        let afterRefusal = window.deckChangeAsked
        window.chooseNewDeck(" Idiomas :: Inglés ")
        let choices = window.deckChoices.outline
        let asked = window.deckChangeAsked
        window.cancelQuestion()
        let afterCancel = try engine.decks().map(\.name)
        window.askToChangeDeck()
        window.askForNewDeck()
        window.cancelNewDeck()
        let afterCancellingTheName = window.deckChangeAsked
        window.askForNewDeck()
        window.chooseNewDeck("Idiomas::Inglés")
        window.changeDeck()

        #expect(blank == .blankName)
        #expect(defaultsName == .refused(.defaultDeckName("default")))
        #expect(afterRefusal == DeckChangeAsked(cardIDs: [petricor.id], chosen: "", isNamingNewDeck: true))
        #expect(choices == ["Default 0", "Arte 0", "Idiomas › Inglés 0"])
        #expect(
            asked
                == DeckChangeAsked(cardIDs: [petricor.id], chosen: "Idiomas::Inglés", newDecks: ["Idiomas::Inglés"]))
        #expect(afterCancel == [Deck.defaultName, "Arte"])
        #expect(afterCancellingTheName == DeckChangeAsked(cardIDs: [petricor.id], chosen: ""))
        #expect(window.question == nil)
        #expect(try engine.cards().map(\.deck) == ["Idiomas::Inglés"])
        #expect(try engine.decks().map(\.name) == ["Arte", "Idiomas::Inglés"])
    }

    @Test(
        "New Deck… in the sidebar refuses Default's name, Create makes a deck with no card in no folder, and A::B makes B in the folder A, each with no How fast? after it; Cancel makes none",
        .bug(id: 491), .bug(id: 620), .bug(id: 662))
    func newDeckFromTheSidebar() throws {
        let petricor = try engine.create(card(.word, front: "petricor", back: "El olor de la lluvia."))
        var window = openWindow()
        window.choose(.cards(.deck(Deck.defaultName)))

        window.askToMakeDeck()
        window.cancelQuestion()
        let afterCancel = try engine.decks().map(\.name)
        window.askToMakeDeck()
        let asked = window.question
        let blank = window.newDeckEntry(" :: ")
        let defaultsName = window.newDeckEntry("default")
        window.chooseNewDeck("Default")
        let afterRefusal = window.question
        window.chooseNewDeck(" Arte ")
        let afterFirst = window.deckRows.outline
        let afterFirstCreate = window.question
        window.askToMakeDeck()
        window.chooseNewDeck("Idiomas :: Inglés")
        let afterSecondCreate = window.question

        #expect(afterCancel == [Deck.defaultName])
        #expect(asked == .makeDeck)
        #expect(blank == .blankName)
        #expect(defaultsName == .refused(.defaultDeckName("default")))
        #expect(afterRefusal == .makeDeck)
        #expect(afterFirst == ["Default 0", "Arte 0"])
        // A deck made empty asks no How fast? (#662, ADR 0055).
        #expect(afterFirstCreate == nil)
        #expect(afterSecondCreate == nil)
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(window.sidebarRows.outline == ["Default 0", "Arte 0", "[Idiomas] 0", "  Inglés 0"])
        #expect(try engine.decks().map(\.name) == [Deck.defaultName, "Arte", "Idiomas::Inglés"])
        // The sidebar stays where it was, and no card moved.
        #expect(window.sidebarItem == .cards(.deck(Deck.defaultName)))
        #expect(window.listedCardIDs == [petricor.id])
        #expect(try engine.cards().map(\.deck) == [Deck.defaultName])
    }

    // Arte::Pintura is there; Idiomas holds no deck yet, and a folder exists
    // through its decks alone (ADR 0052).
    @Test(
        "New Folder… asks for a folder's name and its first deck's, refuses a blank one, a folder's name with levels or Default's, and OK makes the deck in the folder, asking no How fast?, or chooses a deck already there, asking nothing",
        .bug(id: 620), .bug(id: 662))
    func newFolderMakesItsFirstDeck() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        var window = openWindow()

        window.askToMakeFolder()
        let asked = window.question
        let entries = [
            window.newFolderEntry(folder: "", deck: ""), window.newFolderEntry(folder: "Idiomas", deck: " :: "),
            window.newFolderEntry(folder: "Idiomas :: Lenguas", deck: "Inglés"),
            window.newFolderEntry(folder: "default", deck: "Inglés"),
            window.newFolderEntry(folder: " Idiomas ", deck: " Inglés "),
        ]
        window.chooseNewFolder(folder: "Default", deck: "Inglés")
        let afterRefusal = window.question
        window.chooseNewFolder(folder: "Idiomas", deck: "Inglés")
        let afterOK = window.question
        window.askToMakeFolder()
        window.chooseNewFolder(folder: "Arte", deck: "Pintura")

        #expect(asked == .makeFolder)
        #expect(
            entries == [
                .blankName, .blankName, .refused(.folderNameWithLevels("Idiomas::Lenguas")),
                .refused(.defaultDeckName("default")), .name("Idiomas::Inglés"),
            ])
        #expect(afterRefusal == .makeFolder)
        #expect(afterOK == nil)
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(window.sidebarRows.map(\.id) == [.cards(.folder("Arte")), .cards(.folder("Idiomas"))])
        #expect(window.folderRow("Idiomas")?.decks.map(\.title) == ["Inglés"])
        #expect(try engine.decks().map(\.name) == ["Arte::Pintura", "Idiomas::Inglés"])
    }

    @Test("a folder's row is grayed while every deck in it is set aside, and only then", .bug(id: 620))
    func aFolderIsGrayedWhileAllItsDecksAreSetAside() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("La Piedad", deck: "Arte::Escultura", in: engine)
        try engine.setAside(deck: "Arte::Pintura")
        let oneSetAside = openWindow().folderRow("Arte")?.isGrayed
        try engine.setAside(deck: "Arte::Escultura")
        let bothSetAside = openWindow().folderRow("Arte")?.isGrayed

        #expect(oneSetAside == false)
        #expect(bothSetAside == true)
    }

    @Test("New Deck… from the Your Decks title makes the first deck of a window that lists none")
    func newDeckFromTheTitleWithNoDeck() throws {
        var window = openWindow()
        let before = window.sidebarSections.contains(.decks([]))

        window.askToMakeDeck()
        window.chooseNewDeck("Arte")

        #expect(before)
        #expect(window.deckRows.outline == ["Arte 0"])
        #expect(try engine.decks().map(\.name) == ["Arte"])
    }

    @Test(
        "New Deck… in the sidebar opens the closed folder the new deck goes in, so it shows, and no other",
        .bug(id: 620))
    func newDeckInAClosedFolder() throws {
        try engine.makeDeck(named: "Idiomas::Inglés")
        try engine.makeDeck(named: "Arte::Pintura")
        var window = openWindow()
        window.setFolderOpen(false, "Idiomas")
        window.setFolderOpen(false, "Arte")

        window.askToMakeDeck()
        window.chooseNewDeck("Idiomas::Inglés::Phrasal verbs")

        #expect(window.isFolderOpen("Idiomas"))
        #expect(!window.isFolderOpen("Arte"))
        #expect(window.folderRow("Idiomas")?.decks.map(\.title) == ["Inglés", "Inglés › Phrasal verbs"])
    }

    @Test("New Deck… in the sidebar with the name of a deck already there takes nothing from it")
    func newDeckNamedAsOneAlreadyThere() throws {
        try engine.makeDeck(named: "Arte")
        try engine.setAside(deck: "Arte")
        var window = openWindow()

        window.askToMakeDeck()
        window.chooseNewDeck("Arte")

        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.decks().map(\.name) == ["Arte"])
        #expect(try engine.decks().first?.isSetAside == true)
    }

    // A name OK takes only fails when the write does, so this one takes a
    // database in a file, whose deck table a trigger closes behind the engine.
    @Test("when New Deck… in the sidebar can't write the deck, the window says so and the sheet goes on asking")
    func newDeckThatCantBeWritten() throws {
        let folder = URL.temporaryDirectory.appending(
            path: "CardsWindowDecksTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = try Engine(location: .folder(folder), time: time, calendar: try buenosAiresCalendar())
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        let database = try DatabaseQueue(path: folder.appending(path: "Ficha.sqlite").path(percentEncoded: false))
        try database.write { db in
            try db.execute(sql: "CREATE TRIGGER noDeck BEFORE INSERT ON deck BEGIN SELECT RAISE(ABORT, 'no'); END")
        }
        try database.close()

        window.askToMakeDeck()
        window.chooseNewDeck("Arte")

        #expect(window.question == .makeDeck)
        #expect(window.failure?.action == .makeDeck)
        #expect(window.failure?.error == .storage)
        #expect(try engine.decks().isEmpty)
    }

    // The window opens on the first deck of the queue new cards come from
    // that Your Decks lists, the one the user is meeting, as the desktop mock
    // opens on the first of its Your Decks (`mockups/desktop/index.html`).
    // While Your Decks lists no deck, as when the user has no cards, it opens
    // on nothing, here with none of Ficha's decks offered either. Música,
    // made with no card, puts no deck in the queue, so the window opens on
    // the first deck Your Decks lists. Then petricor comes into Default, a
    // minute before Coliseo into Historia, and a minute after it La Gioconda
    // into Arte, so the queue is Default, Historia and Arte, and the window
    // opens on Default. Once Arte is put first in the queue, it opens on
    // Arte, though Your Decks lists Default first, as it does while Default
    // holds cards.
    @Test(
        "the Cards window opens on the first deck of the queue new cards come from that Your Decks lists, Default too when it's first there, listing that deck's cards alone; on the first deck Your Decks lists while none is in the queue; and on nothing while it lists none",
        .bug(id: 536))
    func theWindowOpensOnTheFirstDeckOfTheQueue() throws {
        let empty = openWindow()
        try engine.makeDeck(named: "Música")
        let noneInTheQueue = openWindow()
        let petricor = try engine.create(card(nil, front: "petricor", back: "El olor de la lluvia."))
        time.advance(by: minutes(1))
        let coliseo = try engine.create(card(nil, front: "Coliseo", back: "En Roma."), deck: "Historia")
        time.advance(by: minutes(1))
        let gioconda = try engine.create(card(nil, front: "La Gioconda", back: "De Leonardo."), deck: "Arte")
        let defaultFirst = openWindow()
        try engine.moveInQueue(deck: "Arte", to: .first)

        var window = openWindow()
        let openedOn = window.selectedDeck
        let listedOnOpening = window.listedCardIDs
        window.choose(.cards(.deck("Historia")))

        #expect(empty.selectedDeck == nil)
        #expect(noneInTheQueue.selectedDeck == "Música")
        #expect(defaultFirst.selectedDeck == Deck.defaultName)
        #expect(defaultFirst.listedCardIDs == [petricor.id])
        #expect(window.deckRows.map(\.id) == [Deck.defaultName, "Arte", "Historia", "Música"])
        #expect(openedOn == "Arte")
        #expect(listedOnOpening == [gioconda.id])
        #expect(window.selectedDeck == "Historia")
        #expect(window.listedCardIDs == [coliseo.id])
    }

    // Each group of cards the sidebar offers is a deck: no All cards, New,
    // Due, Learned, Flagged or Buried, and no tag or type (#538).
    @Test(
        "the sidebar offers the decks, and no group of cards by where they stand: All cards, New, Due, Learned, Flagged or Buried",
        .bug(id: 536))
    func theSidebarOffersTheDecksAlone() throws {
        try engine.create(card(nil, front: "Coliseo", back: "En Roma."), deck: "Historia")
        try engine.create(card(nil, front: "La Gioconda", back: "De Leonardo."), deck: "Arte")

        let window = openWindow()

        let groups = window.sidebarSections.flatMap(\.items).compactMap { item -> CardGroup? in
            guard case .cards(let group) = item else { return nil }
            return group
        }
        #expect(groups.count == 2)
        #expect(Set(groups) == [.deck("Historia"), .deck("Arte")])
    }

    // Idiomas is a deck of its own, with hola, beside the folder its name
    // makes for Idiomas::Inglés, with hello, and Idiomas::Francés::Verbos,
    // with no card; Lenguaje, with no card, is in no folder.
    @Test(
        "Your Decks lists, from the decks' whole names, folders with their decks, each titled by its name past the folder and with its own line, and the decks out of any, a deck named as a folder beside it",
        .bug(id: 620))
    func yourDecksListsFoldersAndDecks() throws {
        try engine.makeDeck(named: "Lenguaje")
        try newCardInDeck("hola", deck: "Idiomas", in: engine)
        try engine.makeDeck(named: "Idiomas::Francés::Verbos")
        try newCardInDeck("hello", deck: "Idiomas::Inglés", in: engine)

        let window = openWindow()
        let rows = window.sidebarRows.compactMap { described($0) }
        let folders = window.sidebarRows.compactMap { folderRow(of: $0) }
        let folder = try #require(folders.first)
        let linesInTheFolder = folder.decks.map { $0.line != nil }

        #expect(rows.count == 3)
        #expect(
            Set(rows) == [
                "deck Idiomas as Idiomas", "deck Lenguaje as Lenguaje",
                "folder Idiomas holding Idiomas::Inglés as Inglés, Idiomas::Francés::Verbos as Francés › Verbos",
            ])
        #expect(folder.counts.cards == 1)
        #expect(linesInTheFolder == [true, true])
    }

    // Before folders, Arte was the parent of Arte::Pintura, with La Gioconda,
    // and red; with no card of its own, it would only stand for the folder
    // Arte. Música, beside the folder Música, is one the window makes.
    @Test(
        "a deck named as a folder, with no card of its own, isn't listed in Your Decks, the Change Deck sheet or the Deck field, and keeps its row, unless the window made it",
        .bug(id: 620))
    func anEmptyDeckNamedAsAFolderIsntListed() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.setColor(.red, ofDeck: "Arte")
        try newCardInDeck("Libertango", deck: "Música::Tango", in: engine)
        var window = openWindow()
        let rows = window.sidebarRows.compactMap { described($0) }
        window.openNewCardForm()
        let choices = window.deckFieldChoices(.form).map(\.name)

        window.askToMakeDeck()
        window.chooseNewDeck("Música")
        window.read(with: scheduler)

        #expect(
            Set(rows) == [
                "folder Arte holding Arte::Pintura as Pintura", "folder Música holding Música::Tango as Tango",
            ])
        #expect(choices == [Deck.defaultName, "Arte::Pintura", "Música::Tango"])
        #expect(try engine.decks().contains(Deck(name: "Arte", color: .red)))
        #expect(window.menu(forDeck: "Música") != nil)
        #expect(window.menu(forDeck: "Arte") == nil)
    }

    // Arte::Pintura holds La Gioconda; Escultura, with no card, was made
    // before the window opened, and Lucas renames it Arte, the folder's name.
    @Test(
        "an empty deck the window renames to a folder's name stays listed in Your Decks, beside the folder",
        .bug(id: 620))
    func anEmptyDeckRenamedAsAFolderStaysListed() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.makeDeck(named: "Escultura")
        var window = openWindow()

        window.askToRenameDeck("Escultura")
        window.chooseNewName("Arte")
        window.read(with: scheduler)
        let rows = window.sidebarRows.compactMap { described($0) }

        #expect(window.failure == nil)
        #expect(Set(rows) == ["deck Arte as Arte", "folder Arte holding Arte::Pintura as Pintura"])
        #expect(window.menu(forDeck: "Arte") != nil)
        #expect(window.menu(forDeck: "Escultura") == nil)
    }

    // La Gioconda, met the day before and due, lives in Arte::Pintura and is
    // in Arte::Escultura too.
    @Test(
        "a card in two decks of a folder is counted and listed by each deck, and once by the folder and the menu's total",
        .bug(id: 622))
    func aFolderCountsACardInTwoOfItsDecksOnce() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try engine.meet(gioconda)
        try engine.addToDeck([gioconda.id], deck: "Arte::Escultura")
        time.advance(by: days(1))
        var window = openWindow()

        let outline = window.sidebarRows.outline
        window.choose(.cards(.deck("Arte::Escultura")))
        let escultura = window.listedCardIDs
        window.choose(.cards(.folder("Arte")))
        let folder = window.listedCardIDs

        #expect(outline == ["[Arte] 1", "  Escultura 1", "  Pintura 1"])
        #expect(escultura == [gioconda.id])
        #expect(folder == [gioconda.id])
        #expect(try engine.progress(.defaults).due == 1)
    }

    // La Gioconda lives in Arte, Coliseo in Historia.
    @Test(
        "Add to Deck… is offered beside Change Deck…, asks on no deck in its add mode, and Add puts the cards in the deck chosen too, where they were",
        .bug(id: 622))
    func addToDeckPutsTheCardsInAnotherDeckToo() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openWindow()
        window.choose(.cards(.deck("Arte")))
        window.select([gioconda.id])

        let actions = window.actions
        window.askToAddToDeck()
        let asked = window.deckChange
        let askedAbout = asked?.cards.map { $0.id }
        window.chooseInDeckChange("Historia")
        window.changeDeck()
        window.choose(.cards(.deck("Historia")))
        let historia = Set(window.listedCardIDs ?? [])

        #expect(actions.contains(.addToDeck))
        #expect(actions.contains(.changeDeck))
        #expect(asked?.mode == .add)
        #expect(askedAbout == [gioconda.id])
        #expect(asked?.chosenDeck == nil)
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.decks) == [["Arte", "Historia"], ["Historia"]])
        #expect(historia == [gioconda.id, coliseo.id])
    }

    // La Gioconda lives in Arte::Pintura, petricor in Default. The sidebar
    // shows the folder Arte, and then Default.
    @Test(
        "Add to Deck… from a folder or from Default asks on no deck, Add stays off until a deck is chosen, Cancel changes no card, and New Deck… in its add mode chooses the deck it names, which Add makes and puts the cards in too",
        .bug(id: 622))
    func addToDeckFromAFolderOrDefaultWithNewDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        let petricor = try newCardInDeck("petricor", in: engine)
        var window = openWindow()
        window.choose(.cards(.folder("Arte")))
        window.select([gioconda.id])

        window.askToAddToDeck()
        let fromTheFolder = window.deckChange
        window.chooseInDeckChange("Arte::Pintura")
        window.cancelQuestion()
        let afterCancel = try engine.cards().map(\.decks)
        window.choose(.cards(.deck(Deck.defaultName)))
        window.select([petricor.id])
        window.askToAddToDeck()
        let fromDefault = window.deckChange
        window.askForNewDeck()
        window.chooseNewDeck("Museos")
        let withTheNewDeck = window.deckChange
        window.changeDeck()

        #expect(fromTheFolder?.mode == .add)
        #expect(fromTheFolder?.chosenDeck == nil)
        #expect(fromTheFolder?.canMove == false)
        #expect(afterCancel == [["Arte::Pintura"], [Deck.defaultName]])
        #expect(fromDefault?.mode == .add)
        #expect(fromDefault?.chosenDeck == nil)
        #expect(withTheNewDeck?.mode == .add)
        #expect(withTheNewDeck?.chosenDeck == "Museos")
        #expect(withTheNewDeck?.canMove == true)
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.decks) == [["Arte::Pintura"], [Deck.defaultName, "Museos"]])
        #expect(try engine.decks().map(\.name).contains("Museos"))
    }

    // La Gioconda lives in Arte and is in Historia too; the sidebar shows
    // Historia.
    @Test(
        "Change Deck… with the sidebar on one of a card's other decks asks on that deck and moves it out of that deck alone, keeping its home",
        .bug(id: 622))
    func changeDeckFromOneOfACardsOtherDecks() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.makeDeck(named: "Museos")
        var window = openWindow()
        window.choose(.cards(.deck("Historia")))
        window.select([gioconda.id])

        window.askToChangeDeck()
        let asked = window.deckChangeAsked
        window.chooseInDeckChange("Museos")
        window.changeDeck()

        #expect(asked == DeckChangeAsked(cardIDs: [gioconda.id], chosen: "Historia"))
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.decks) == [["Arte", "Museos"]])
    }

    // La Gioconda lives in Arte and is in Historia too; petricor lives in
    // Historia alone. The sidebar shows Historia.
    @Test(
        "Remove from This Deck is offered while every selected card is in the deck shown and in another, and takes the deck shown alone out of their decks",
        .bug(id: 622))
    func removeFromThisDeck() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let petricor = try newCardInDeck("petricor", deck: "Historia", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        var window = openWindow()
        window.choose(.cards(.deck("Historia")))

        window.select([gioconda.id, petricor.id])
        let withItsLastDeck = window.actions
        window.select([gioconda.id])
        let withAnother = window.actions
        window.removeFromThisDeck()

        #expect(!withItsLastDeck.contains(.removeFromThisDeck))
        #expect(withAnother.contains(.removeFromThisDeck))
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.decks) == [["Arte"], ["Historia"]])
        #expect(window.listedCardIDs == [petricor.id])
    }

    // La Gioconda lives in Arte and is in Historia too; petricor lives in
    // Historia alone. The sidebar shows Historia.
    @Test(
        "the detail names every deck of a card in several, its home first, and none of a card in one deck alone",
        .bug(id: 622))
    func theDetailNamesACardsDecksWhenItHasSeveral() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        let petricor = try newCardInDeck("petricor", deck: "Historia", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        var window = openWindow()
        window.choose(.cards(.deck("Historia")))

        window.select([gioconda.id])
        let inTwo = shownRow(in: window)?.decksShown
        window.select([petricor.id])
        let inOne = try #require(shownRow(in: window))

        #expect(inTwo == ["Arte", "Historia"])
        #expect(inOne.decksShown == nil)
    }

    /// The card the detail shows whole, or nil when it shows none.
    private func shownRow(in window: CardsWindowState) -> CardRow? {
        guard case .card(let row, _) = window.detail else { return nil }
        return row
    }

    /// A row of Your Decks in words: a deck's whole name and title, or a
    /// folder's name with its decks', in their order; nil for Default.
    private func described(_ row: CardsWindowState.SidebarRow) -> String? {
        switch row {
        case .deck(let deck):
            return deck.deck.isDefault ? nil : "deck \(deck.deck.name) as \(deck.title)"
        case .folder(let folder):
            let decks = folder.decks.map { "\($0.deck.name) as \($0.title)" }
            return "folder \(folder.name) holding " + decks.joined(separator: ", ")
        }
    }

    /// The folder `row` is, or nil for a deck.
    private func folderRow(of row: CardsWindowState.SidebarRow) -> CardsWindowState.FolderRow? {
        guard case .folder(let folder) = row else { return nil }
        return folder
    }

    /// The window as it opens, with the cards read.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
    }
}

extension CardsWindowState {
    /// The ids of the cards the grid lists, or nil when it couldn't read
    /// them.
    fileprivate var listedCardIDs: [Int64]? {
        guard case .success(.cards(let rows)) = listing else {
            return nil
        }
        return rows.map(\.id)
    }

    /// What Change Deck… asks, while it asks.
    fileprivate var deckChangeAsked: DeckChangeAsked? {
        guard case .changeDeck(let change) = question else {
            return nil
        }
        return DeckChangeAsked(
            cardIDs: change.cards.map(\.id), chosen: change.chosenDeck, newDecks: change.newDecks,
            isNamingNewDeck: change.isNamingNewDeck)
    }
}

/// What Change Deck… asks, by the ids of the cards it moves.
private struct DeckChangeAsked: Equatable {
    let cardIDs: [Int64]
    let chosen: String?
    var newDecks: [String] = []
    var isNamingNewDeck = false
}
