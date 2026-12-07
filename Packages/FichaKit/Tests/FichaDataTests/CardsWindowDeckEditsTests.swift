import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on renaming, moving and deleting decks and folders in the Cards
/// window (ADR 0024, ADR 0052): Rename…, Move to Folder ▸ and Delete… in a
/// deck's menu, which the Actions menu above the grid offers too, as the
/// keyboard's way to them, a folder's Rename… and Delete Folder…, and
/// dropping cards and decks on the sidebar's decks and folders. On the default scheduler; they start
/// at 9 in the morning in Buenos Aires, when active hours start.
struct CardsWindowDeckEditsTests {
    let time: ManualTimeSource
    let engine: Engine
    let scheduler = ReviewSettings.defaults.scheduler

    init() throws {
        let calendar = try buenosAiresCalendar()
        time = ManualTimeSource(now: try morning(of: 14, in: calendar))
        engine = try Engine(location: .inMemory, time: time, calendar: calendar)
    }

    @Test(
        "a deck's menu offers Rename…, Move to Folder ▸ and Delete…, in the sidebar and in the Actions menu, and Default's offers none of them",
        .bug(id: 620))
    func aDecksMenuOffersRenameAndDelete() throws {
        try newCardInDeck("petricor", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        var window = openWindow()

        let menus = [Deck.defaultName, "Arte", "Arte::Pintura"].map(window.menu(forDeck:))
        window.choose(.cards(.deck("Arte::Pintura")))
        let onPintura = window.chosenDeckMenu
        window.choose(.cards(.deck(Deck.defaultName)))
        let onDefault = window.chosenDeckMenu

        // Arte is a folder, and no deck: it has no deck's menu.
        #expect(menus.map { $0?.offersRenameAndDelete } == [false, nil, true])
        #expect(onPintura?.offersRenameAndDelete == true)
        #expect(onPintura?.folderItems.map(\.folder) == [nil, "Arte"])
        #expect(onPintura?.folderItems.map(\.isTicked) == [false, true])
        #expect(onDefault?.folderItems.map(\.isTicked) == [true, false])
        #expect(onPintura?.folder == "Arte")
        #expect(onDefault?.offersRenameAndDelete == false)
        #expect(window.deckRows.map(\.isDraggable) == [false, true])
    }

    // New Deck… is the sidebar's button and ⇧⌘N, and Open Deck… is ⌘O: a
    // deck's menu holds only what acts on that deck.
    @Test(
        "a deck's menu, in the sidebar and in the Actions menu, holds neither New Deck…, New Folder… nor Open Deck…, and the Your Decks title's holds all three",
        .bug(id: 606), .bug(id: 620), .bug(id: 675))
    func aDecksMenuHoldsOnlyWhatActsOnIt() throws {
        try newCardInDeck("petricor", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        var window = openWindow()

        window.choose(.cards(.deck("Arte")))
        let onArte = try #require(window.chosenDeckMenu)
        let onDefault = try #require(window.menu(forDeck: Deck.defaultName))

        #expect(
            onArte.items == [
                .setAside, .rename, .moveToFolder, .color, .emoji, .description, .importCards, .shareDeck,
                .statistics, .delete,
            ])
        #expect(onDefault.items == [.setAside, .color, .emoji, .description, .importCards, .shareDeck, .statistics])
        #expect(CardsWindowState.yourDecksTitleMenu == [.newDeck, .newFolder, .openDeck])
        #expect(CardsWindowState.folderMenu == [.rename, .statistics, .delete])
    }

    // The sidebar chose Arte::Pintura.
    @Test(
        "Rename… asks for the deck's whole name, refuses a blank one or Default's, and OK renames the deck alone, into another folder too, with the sidebar following it",
        .bug(id: 620))
    func renameAsksForTheWholeName() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openWindow()
        window.choose(.cards(.deck("Arte::Pintura")))

        window.askToRenameDeck("Arte::Pintura")
        #expect(window.question == .renameDeck(Deck(name: "Arte::Pintura")))
        #expect(window.renameEntry(" :: ") == .refused(.blankDeckName))
        #expect(window.renameEntry("Default") == .refused(.defaultDeckName("Default")))
        #expect(window.renameEntry(" Cultura :: Pintura ") == .name("Cultura::Pintura"))
        window.chooseNewName("Cultura::Pintura")

        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(window.sidebarItem == .cards(.deck("Cultura::Pintura")))
        #expect(window.sidebarRows.outline == ["[Cultura] 0", "  Pintura 0", "Historia 0"])
        #expect(try engine.cards().map(\.deck) == ["Cultura::Pintura", "Historia"])
    }

    // Another device renamed Arte meanwhile, as the window still lists it.
    @Test("Rename… on a deck renamed meanwhile is refused, and the window says so, going on asking")
    func renamingADeckRenamedMeanwhile() throws {
        try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        var window = openWindow()
        window.askToRenameDeck("Arte")
        try engine.renameDeck("Arte", to: "Artes")

        window.chooseNewName("Cultura")

        #expect(window.failure?.action == .renameDeck(deck: "Arte"))
        #expect(window.failure?.error == .deckNotFound("Arte"))
        #expect(window.question == .renameDeck(Deck(name: "Arte")))
        #expect(try engine.cards().map(\.deck) == ["Artes"])
    }

    // The sidebar chose Arte::Pintura; Arte, a deck beside the folder Arte,
    // and Arte::Escultura, in it, stay.
    @Test(
        "Delete… asks first, counting the cards it deletes, the deck's alone, and Delete deletes them, the sidebar going back to the first deck of the queue new cards come from",
        .bug(id: 536), .bug(id: 620))
    func deleteAsksFirst() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("La Piedad", deck: "Arte", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try engine.makeDeck(named: "Arte::Escultura")
        var window = openWindow()
        window.choose(.cards(.deck("Arte::Pintura")))

        window.askToDeleteDeck(Deck.defaultName)
        #expect(window.question == nil)
        window.askToDeleteDeck("Arte::Pintura")
        guard case .deleteDeck(let deletion)? = window.question else {
            Issue.record("Delete… didn't ask")
            return
        }
        #expect(deletion.deck == "Arte::Pintura")
        #expect(deletion.cards == 1)
        #expect(try engine.cards().count == 3)
        window.deleteDeck(deletion)

        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(window.sidebarItem == .cards(.deck("Arte")))
        #expect(window.sidebarRows.outline == ["Arte 0", "Historia 0", "[Arte] 0", "  Escultura 0"])
        #expect(try engine.cards().map(\.front) == ["La Piedad", "Coliseo"])
    }

    // The last card was added to Arte::Pintura, and the sidebar chose
    // Historia. The card form's Deck field and Coliseo's editor hold
    // Arte::Pintura too.
    @Test(
        "after Delete…, the card form goes back to the deck a new card starts in, and the editor and the last deck added to go to Default, never naming a deck it deleted"
    )
    func deletingADeckTheFieldsHold() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = engine.openCardsWindow(with: scheduler, lastDeckAddedTo: "Arte::Pintura")
        window.read(with: scheduler)
        window.choose(.cards(.deck("Historia")))
        window.openNewCardForm()
        var draft = try #require(window.cardForm?.draft)
        draft.deck = "Arte::Pintura"
        window.changeDraft(draft)
        window.select([coliseo.id])
        window.startEditing()
        window.setDeckInEditor("Arte::Pintura")

        window.askToDeleteDeck("Arte::Pintura")
        guard case .deleteDeck(let deletion)? = window.question else {
            Issue.record("Delete… didn't ask")
            return
        }
        window.deleteDeck(deletion)

        #expect(window.failure == nil)
        #expect(window.cardForm?.draft.deck == "Historia")
        #expect(window.editedDeck == Deck.defaultName)
        #expect(window.lastDeckAddedTo == Deck.defaultName)
        #expect(window.deckFieldChoices(.form).map(\.name) == [Deck.defaultName, "Historia"])
    }

    // The window opens on Default, whose grid lists petricor and ojalá, which
    // keeps Default in the sidebar; Coliseo lives in Historia already, so
    // dropping it moves it only from Historia's grid.
    @Test(
        "dropping cards on a deck in the sidebar moves them there, as Change Deck does, Default too, and refuses a drop that moves none"
    )
    func droppingCardsOnADeck() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        let coliseo = try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try newCardInDeck("ojalá", in: engine)
        var window = openWindow()
        window.select([petricor.id, coliseo.id])

        let drops = [
            window.drop([.card(petricor.id), .card(coliseo.id)], onDeck: "Historia"),
            window.drop([.card(petricor.id), .card(coliseo.id)], onDeck: "Historia"),
            window.drop([.card(99)], onDeck: "Arte"),
        ]
        let moved = try engine.cards().map(\.deck)
        let toDefaultFromDefault = window.drop([.card(coliseo.id)], onDeck: Deck.defaultName)
        window.choose(.cards(.deck("Historia")))
        let toDefault = window.drop([.card(coliseo.id)], onDeck: Deck.defaultName)
        window.select([petricor.id])
        window.startEditing()
        let whileEditing = window.drop([.card(petricor.id)], onDeck: "Arte")
        window.cancelEditing()

        #expect(drops == [true, false, false])
        #expect(moved == ["Historia", "Historia", "Arte", Deck.defaultName])
        #expect(!toDefaultFromDefault)
        #expect(toDefault)
        #expect(!whileEditing)
        #expect(try engine.cards().map(\.deck) == ["Historia", Deck.defaultName, "Arte", Deck.defaultName])
        #expect(window.deckRows.outline == ["Default 0", "Arte 0", "Historia 0"])
        #expect(window.failure == nil)
    }

    // petricor lives in Lenguaje, Coliseo in Historia; the sidebar shows
    // Lenguaje.
    @Test(
        "dropping cards on a deck with ⌥ puts them in it too, keeping them where they are, as Add to Deck… does",
        .bug(id: 622))
    func droppingCardsWithOptionAddsThem() throws {
        let petricor = try newCardInDeck("petricor", deck: "Lenguaje", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        var window = openWindow()
        window.choose(.cards(.deck("Lenguaje")))
        window.select([petricor.id])

        let added = window.drop([.card(petricor.id)], onDeck: "Historia", adding: true)

        #expect(added)
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.decks) == [["Lenguaje", "Historia"], ["Historia"]])
    }

    // La Gioconda lives in Arte and is in Historia too, and Museos has no
    // card; the sidebar shows Historia.
    @Test(
        "dropping cards on a deck without ⌥, with the sidebar on one of their other decks, moves them out of that deck alone, and a drop with ⌥ on a deck they're all in already isn't taken",
        .bug(id: 622))
    func droppingCardsFromOneOfTheirOtherDecks() throws {
        let gioconda = try newCardInDeck("La Gioconda", deck: "Arte", in: engine)
        try engine.addToDeck([gioconda.id], deck: "Historia")
        try engine.makeDeck(named: "Museos")
        var window = openWindow()
        window.choose(.cards(.deck("Historia")))
        window.select([gioconda.id])

        let addedAgain = window.drop([.card(gioconda.id)], onDeck: "Arte", adding: true)
        let afterAddingAgain = try engine.cards().map(\.decks)
        let moved = window.drop([.card(gioconda.id)], onDeck: "Museos", adding: false)

        #expect(!addedAgain)
        #expect(afterAddingAgain == [["Arte", "Historia"]])
        #expect(moved)
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.decks) == [["Arte", "Museos"]])
    }

    // The sidebar chose Pintura, and the folder Historia is closed.
    @Test(
        "dropping a deck on a deck in a folder moves it into that folder, with the sidebar following it and the folder open, on the Your Decks title out of any, and on a folder into it",
        .bug(id: 620))
    func droppingADeck() throws {
        try newCardInDeck("La Gioconda", deck: "Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia::Roma", in: engine)
        var window = openWindow()
        window.choose(.cards(.deck("Pintura")))
        window.setFolderOpen(false, "Historia")

        let onADeck = window.drop([.deck("Pintura")], onDeck: "Historia::Roma")
        #expect(onADeck)
        #expect(window.sidebarItem == .cards(.deck("Historia::Pintura")))
        #expect(window.isFolderOpen("Historia"))
        #expect(window.sidebarRows.outline == ["[Historia] 0", "  Pintura 0", "  Roma 0"])
        let onTheTitle = window.dropOnDecksTitle([.deck("Historia::Pintura")])
        #expect(onTheTitle)
        #expect(window.sidebarItem == .cards(.deck("Pintura")))
        #expect(window.sidebarRows.outline == ["[Historia] 0", "  Roma 0", "Pintura 0"])
        let onAFolder = window.drop([.deck("Pintura")], onFolder: "Historia")

        #expect(onAFolder)
        #expect(window.sidebarItem == .cards(.deck("Historia::Pintura")))
        #expect(try engine.cards().map(\.deck) == ["Historia::Pintura", "Historia::Roma"])
        #expect(window.failure == nil)
    }

    @Test(
        "a deck dropped on itself, on a deck in no folder, Default too, or on the folder it's in, Default dropped, a deck in no folder dropped on the Your Decks title, and a drop of cards with a deck, of two decks, of nothing, or of cards on the Your Decks title or a folder, are refused, saying nothing",
        .bug(id: 620))
    func refusedDeckDrops() throws {
        let petricor = try newCardInDeck("petricor", in: engine)
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia", in: engine)
        try newCardInDeck("fuga", deck: "Música", in: engine)
        var window = openWindow()
        let rows = window.deckRows

        let drops = [
            window.drop([.deck("Arte::Pintura")], onDeck: "Arte::Pintura"),
            window.drop([.deck("Historia")], onDeck: Deck.defaultName),
            window.drop([.deck("Arte::Pintura")], onDeck: "Música"),
            window.drop([.deck("Arte::Pintura")], onFolder: "Arte"),
            window.drop([.deck(Deck.defaultName)], onDeck: "Arte::Pintura"),
            window.drop([.deck(Deck.defaultName)], onFolder: "Arte"), window.dropOnDecksTitle([.deck("Historia")]),
            window.dropOnDecksTitle([.deck(Deck.defaultName)]),
            window.drop([.card(petricor.id), .deck("Historia")], onDeck: "Arte::Pintura"),
            window.drop([.deck("Historia"), .deck("Música")], onDeck: "Arte::Pintura"),
            window.drop([], onDeck: "Música"), window.dropOnDecksTitle([.card(petricor.id)]),
            window.drop([.card(petricor.id)], onFolder: "Arte"),
        ]

        #expect(drops == Array(repeating: false, count: 13))
        #expect(window.deckRows == rows)
        #expect(try engine.cards().map(\.deck) == [Deck.defaultName, "Arte::Pintura", "Historia", "Música"])
        #expect(window.failure == nil)
    }

    // Pintura is in no folder; Arte::Escultura and Música::Tango are in
    // folders, Arte and Música.
    @Test(
        "Move to Folder ▸ moves a deck into a folder, and None out of it; renaming a folder moves its decks with it, and Delete Folder… leaves them out of it, deleting no deck and no card",
        .bug(id: 620))
    func foldersMoveRenameAndDelete() throws {
        try newCardInDeck("La Gioconda", deck: "Pintura", in: engine)
        try newCardInDeck("La Piedad", deck: "Arte::Escultura", in: engine)
        try newCardInDeck("La cumparsita", deck: "Música::Tango", in: engine)
        var window = openWindow()

        window.moveDeck("Pintura", toFolder: "Arte")
        let intoArte = try engine.cards().map(\.deck)
        window.moveDeck("Música::Tango", toFolder: nil)
        let outOfMusica = try engine.cards().map(\.deck)
        window.renameFolder("Arte", to: "Cultura")
        let renamed = try engine.cards().map(\.deck)
        window.deleteFolder("Cultura")

        #expect(intoArte == ["Arte::Pintura", "Arte::Escultura", "Música::Tango"])
        #expect(outOfMusica == ["Arte::Pintura", "Arte::Escultura", "Tango"])
        #expect(renamed == ["Cultura::Pintura", "Cultura::Escultura", "Tango"])
        #expect(try engine.cards().map(\.deck) == ["Pintura", "Escultura", "Tango"])
        #expect(window.failure == nil)
    }

    @Test(
        "while the sidebar chose a folder, the Actions menu above the grid offers its menu, Rename…, Statistics… and Delete Folder…, as its row does, and none while it chose a deck",
        .bug(id: 620))
    func aChosenFoldersMenuIsAboveTheGrid() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        var window = openWindow()

        window.choose(.cards(.folder("Arte")))
        let onTheFolder = window.chosenFolderMenu
        window.choose(.cards(.deck("Arte::Pintura")))

        #expect(onTheFolder == window.menu(forFolder: "Arte"))
        #expect(onTheFolder?.folder == "Arte")
        #expect(onTheFolder?.items == [.rename, .statistics, .delete])
        #expect(window.chosenFolderMenu == nil)
        #expect(window.menu(forFolder: "Música") == nil)
    }

    // The sidebar chose the folder Arte, closed. Pintura, a deck in no
    // folder, keeps Cultura::Pintura in Cultura; Historia::Roma leaves its
    // folder.
    @Test(
        "a folder's Rename… asks for its name, refuses a blank one, one with levels or Default's, and OK renames it with the sidebar following it, chosen and closed; Delete Folder… asks, and Delete clears the question and leaves its decks out of it, or records why it couldn't",
        .bug(id: 620))
    func renamingAndDeletingAFolderFromItsMenu() throws {
        try newCardInDeck("La Gioconda", deck: "Arte::Pintura", in: engine)
        try newCardInDeck("Las Meninas", deck: "Arte::Barroco", in: engine)
        try newCardInDeck("Coliseo", deck: "Historia::Roma", in: engine)
        try newCardInDeck("Guernica", deck: "Pintura", in: engine)
        var window = openWindow()
        window.choose(.cards(.folder("Arte")))
        window.setFolderOpen(false, "Arte")

        window.askToRenameFolder("Música")
        let notListed = window.question
        window.askToRenameFolder("Arte")
        let asked = window.question
        let entries = [" :: ", "Cultura :: Arte", "Default", " Cultura "].map { window.renameEntry($0) }
        window.chooseNewName("Cultura")
        let renamed = (question: window.question, item: window.sidebarItem, isOpen: window.isFolderOpen("Cultura"))
        window.askToDeleteFolder("Cultura")
        var askedToDelete: String?
        if case .deleteFolder(let row)? = window.question {
            askedToDelete = row.name
        }
        window.deleteFolder("Cultura")
        let refused = (question: window.question, failure: window.failure)
        let decksAfterRefusal = try engine.cards().map(\.deck)
        window.dismissFailure()
        window.askToDeleteFolder("Historia")
        window.deleteFolder("Historia")

        #expect(notListed == nil)
        #expect(asked == .renameFolder("Arte"))
        #expect(
            entries == [
                .refused(.blankFolderName), .refused(.folderNameWithLevels("Cultura::Arte")),
                .refused(.defaultDeckName("Default")), .name("Cultura"),
            ])
        #expect(renamed.question == nil)
        #expect(renamed.item == .cards(.folder("Cultura")))
        #expect(!renamed.isOpen)
        #expect(askedToDelete == "Cultura")
        #expect(refused.question == nil)
        #expect(refused.failure?.action == .deleteFolder(folder: "Cultura"))
        #expect(refused.failure?.error == .deckNameTaken("Pintura"))
        #expect(decksAfterRefusal == ["Cultura::Pintura", "Cultura::Barroco", "Historia::Roma", "Pintura"])
        #expect(window.question == nil)
        #expect(window.failure == nil)
        #expect(try engine.cards().map(\.deck) == ["Cultura::Pintura", "Cultura::Barroco", "Roma", "Pintura"])
    }

    /// The window as it opens, on the first deck of the queue new cards come
    /// from that the sidebar lists, with the cards read.
    private func openWindow() -> CardsWindowState {
        var window = engine.openCardsWindow(with: scheduler)
        window.read(with: scheduler)
        return window
    }
}
