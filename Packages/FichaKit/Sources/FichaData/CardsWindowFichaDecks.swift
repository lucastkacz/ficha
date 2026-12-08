import FichaCore
import Foundation

// The Cards window's Ficha's Decks (#458): a sidebar section after Your Decks
// lists the decks of Ficha's the user hasn't added (`FichaDecks.swift`), by
// folder (#645, ADR 0055), as Your Decks draws the user's folders, each
// folder with its first deck's emoji and its decks under it, each deck with
// its emoji, name and how many cards it holds, until all are added; a folder
// with none left isn't listed. Choosing a folder shows, in the grid's place,
// its name, "3 decks · 90 cards", Add All… while two or more of its decks are
// left, and its decks as tiles, a click on one choosing that deck in the
// sidebar. Add All… asks How fast? for the folder's decks (`HowFast.swift`),
// whose Start adds them all, in the folder's order, and the sidebar then
// chooses the folder in Your Decks. Choosing a deck shows it in the grid's
// and the detail's place: its emoji, name and "40 cards · one of Ficha's
// decks", its description and Add Deck…, and under them all its cards, as
// tiles in its file's order, as an added deck's grid shows them, with no dot
// (#598): choosing one shows it whole in the detail, front and back, with
// nothing to edit, and writes nothing (`FichaDeckPreview`). Add Deck… asks
// How fast? for it before it comes in. Start adds it, sets the pace and its
// place, and the sidebar then chooses the deck in Your Decks. The review
// panel's "You've met them all" asks for one too, which opens the window on
// it with How fast?.

extension CardsWindowState {
    /// Takes Ficha's decks as the app read them from its bundle
    /// (`Engine.readFichaDeck(_:at:)`), each deck's file or why it couldn't
    /// be read, which the sidebar's Ficha's Decks section, after Your Decks,
    /// lists while the user hasn't added them, by folder, in `FichaDeck`'s order, and
    /// leaves out once all are, as each read of the cards finds them; and
    /// asks How fast? for the one the review panel asked for meanwhile
    /// (`askToAddFichaDeck(_:)`), while it's offered, as the app's read of
    /// the cards does. A deck whose file couldn't be read, such as one
    /// missing from a damaged copy of the app, isn't listed: the window says
    /// why the first couldn't until Lucas closes it, and the log says each.
    public mutating func offerFichaDecks(_ read: [FichaDeck: Result<FichaDeckFile, EngineError>]) {
        let (files, failures) = FichaDeck.files(in: read)
        fichaDeckFiles = files
        readAgain()
        askForTheFichaDeckAskedToAdd()
        if let failed = failures.first {
            record(failed.error, for: .readFichaDeck(failed.deck))
        }
    }

    /// The one of Ficha's decks the sidebar chose, as its file holds it,
    /// which the window shows in the grid's and the detail's place
    /// (`fichaDeckPreview`): nil while the sidebar chose something else.
    public var shownFichaDeck: FichaDeckFile? {
        guard case .fichaDeck(let deck) = sidebarItem else { return nil }
        return fichaDecksNotAdded.first { $0.deck == deck }
    }

    /// One of Ficha's folders, with the decks of it the user hasn't added
    /// (#645): a row of the sidebar's Ficha's Decks section, with its decks
    /// under it, and, chosen, what the grid's place shows.
    public struct FichaFolder: Sendable, Equatable, Identifiable {
        /// Its name, its decks' first level (`FichaDeck.folder`).
        public let name: String
        /// Its decks the user hasn't added, in `FichaDeck`'s order.
        public let decks: [FichaDeckFile]

        /// The emoji its row shows before its name, since a folder has none
        /// of its own: its first deck's, or nil for none.
        public var emoji: String? {
            decks.first?.emoji
        }

        /// How many cards its decks' files hold: "3 decks · 90 cards".
        public var cardCount: Int {
            decks.reduce(0) { $0 + $1.cardCount }
        }

        /// Whether it offers Add All…: with two or more of its decks left.
        public var offersAddAll: Bool {
            decks.count >= 2
        }

        public var id: String {
            name
        }

        /// What choosing it in the sidebar shows.
        public var item: SidebarItem {
            .fichaFolder(name)
        }
    }

    /// Ficha's folders the sidebar's Ficha's Decks section lists, each with
    /// its decks the user hasn't added, folders and decks in `FichaDeck`'s
    /// order, leaving out a folder with none left.
    public var fichaFolders: [FichaFolder] {
        var folders: [FichaFolder] = []
        for file in fichaDecksNotAdded {
            if let last = folders.last, last.name == file.deck.folder {
                folders[folders.count - 1] = FichaFolder(name: last.name, decks: last.decks + [file])
            } else {
                folders.append(FichaFolder(name: file.deck.folder, decks: [file]))
            }
        }
        return folders
    }

    /// The one of Ficha's folders the sidebar chose, which the window shows
    /// in the grid's place: its name, how many decks and cards it would
    /// bring, Add All… while it offers it, and its decks as tiles, a click
    /// on one choosing that deck in the sidebar; nil while the sidebar chose
    /// something else.
    public var shownFichaFolder: FichaFolder? {
        guard case .fichaFolder(let name) = sidebarItem else { return nil }
        return fichaFolders.first { $0.name == name }
    }

    /// Whether the sidebar's Ficha's Decks section shows the decks of the
    /// folder `folder`, one of Ficha's. Each starts open, and opens and
    /// closes apart from Your Decks' folders, since one of the user's may
    /// have the same name.
    public func isFichaFolderOpen(_ folder: String) -> Bool {
        !closedFichaFolders.contains(folder)
    }

    /// Opens the folder `folder` in the sidebar's Ficha's Decks section, or
    /// closes it when `isOpen` is false. Closing it while one of its decks
    /// is chosen chooses the folder instead, as `setFolderOpen` does in Your
    /// Decks.
    public mutating func setFichaFolderOpen(_ isOpen: Bool, _ folder: String) {
        if isOpen {
            closedFichaFolders.remove(folder)
        } else {
            closedFichaFolders.insert(folder)
            if case .fichaDeck(let deck)? = sidebarItem, deck.folder == folder {
                choose(.fichaFolder(folder))
            }
        }
    }

    /// Add All… on the one of Ficha's folders the sidebar chose, while it
    /// offers it, with two or more of its decks left: asks How fast? for
    /// the folder's decks not added, before they come in, with their cards
    /// counted as they'd come in now, one deck after another, as Start adds
    /// them, those that repeat none of the user's, nor a card of a deck
    /// before them; once they all repeat the user's, it says the user
    /// already has them all (ADR 0053). Each pace's finish date is the
    /// folder's last deck's in the queue. When the queue can't be read, it
    /// asks nothing, and says why.
    public mutating func askToAddFichaFolder() {
        guard let folder = shownFichaFolder, folder.offersAddAll else { return }
        do throws(EngineError) {
            question = .howFast(
                try engine.howFast(adding: folder, amongDecks: listedDecks, activeHours: activeHours))
        } catch {
            record(error, for: .addFichaFolder(folder.name))
        }
    }

    /// The one of Ficha's decks the sidebar chose, seen whole (#598): its
    /// cards as tiles, in its file's order, and the card chosen among them,
    /// with its images among those the window shows (`images`); nil while
    /// the sidebar chose something else.
    public var fichaDeckPreview: FichaDeckPreview? {
        guard let file = shownFichaDeck else { return nil }
        var preview = FichaDeckPreview(file)
        if let chosen = fichaDeckCardChosen, chosen.deck == file.deck {
            preview.choose(chosen.index)
        }
        return preview
    }

    /// Chooses the card at `index` in the file of the one of Ficha's decks
    /// the window shows, which the detail shows whole, with its images,
    /// writing nothing.
    public mutating func chooseFichaDeckCard(_ index: Int) {
        guard let file = shownFichaDeck, file.preview.cards.indices.contains(index) else { return }
        fichaDeckCardChosen = (file.deck, index)
        showFiles()
    }

    /// Chooses the card an arrow key goes to in the grid of the one of
    /// Ficha's decks the window shows, its tiles laid out `tilesPerRow` a
    /// row, or its first card while none is chosen, writing nothing.
    public mutating func moveFichaDeckChoice(_ move: TileMove, tilesPerRow: Int) {
        guard var preview = fichaDeckPreview else { return }
        preview.move(move, tilesPerRow: tilesPerRow)
        if let index = preview.chosenIndex {
            chooseFichaDeckCard(index)
        }
    }

    /// Asks How fast? for the one of Ficha's decks the sidebar chose, after
    /// its Add Deck…: before it comes in, with its cards counted as they'd
    /// come in now, those that repeat none of the user's, which Add Deck…
    /// skips, into the user's deck by its name, at its place in the queue,
    /// or else last, as a deck that comes in goes. Once they all repeat the
    /// user's, How fast? says the user already has them all (#641). Its
    /// Start adds the deck, sets the pace and its place, and the sidebar
    /// then chooses the deck in Your Decks. When the queue can't be read, it
    /// asks nothing, and says why.
    public mutating func askToAddFichaDeck() {
        guard let file = shownFichaDeck else { return }
        do throws(EngineError) {
            question = .howFast(
                try engine.howFast(adding: file, amongDecks: listedDecks, activeHours: activeHours))
        } catch {
            record(error, for: .addFichaDeck(file.deck))
        }
    }

    /// Chooses `deck`, one of Ficha's decks, in the sidebar, and asks How
    /// fast? for it, as its Add Deck… does: what the review panel's "You've
    /// met them all" asks for, which has closed, so the window never drops
    /// it. Before the app gave the window Ficha's decks
    /// (`offerFichaDecks(_:)`), or while the window asks something else,
    /// Lucas edits, or a sheet of its own is open, it waits, and asks once
    /// they come and what's open closes, as
    /// `askForTheFichaDeckAskedToAdd()` says; and it asks nothing for one
    /// the user has added.
    public mutating func askToAddFichaDeck(_ deck: FichaDeck) {
        fichaDeckAskedToAdd = deck
        askForTheFichaDeckAskedToAdd()
    }

    /// Asks How fast? for the deck of the `.ficha` Open Deck… or Finder
    /// opened meanwhile, as soon as the window can
    /// (`askForTheDeckFileOpened()`), and else for the one of Ficha's decks
    /// the review panel asked for (`askToAddFichaDeck(_:)`): once the app
    /// gave it the deck's file, and while it asks nothing else, Lucas edits
    /// nothing, a deck's description included, and no sheet of its own is
    /// open. The app's read of the
    /// cards calls it (`read(with:)`), and so does the end of each way out
    /// of a question, an edit, the card form or a sheet, once it's over,
    /// never a read partway through one (`readAgain()`), so the sidebar stays
    /// where that leaves it. Show Card's is the exception: it leaves the
    /// window on the card it shows (`showRepeatedCard()`), so the app's next
    /// read asks. It forgets the deck once it asks, or once the user has
    /// added it meanwhile.
    mutating func askForTheFichaDeckAskedToAdd() {
        askForTheDeckFileOpened()
        guard let deck = fichaDeckAskedToAdd, fichaDeckFiles.contains(where: { $0.deck == deck }),
            question == nil, editing == nil, describedDeckName == nil, cardForm == nil
        else { return }
        fichaDeckAskedToAdd = nil
        guard fichaDecksNotAdded.contains(where: { $0.deck == deck }) else { return }
        // Ficha's decks show with the cards alone (ADR 0060).
        show(.cards)
        choose(.fichaDeck(deck))
        askToAddFichaDeck()
    }

    /// Adds `deck`, one of Ficha's decks, as How fast?'s Start does before it
    /// saves the pace (`Engine.addFichaDeck(_:)`), and has the sidebar choose
    /// it in Your Decks once the window reads the cards again; or records why
    /// it couldn't: whether it did.
    mutating func addFichaDeck(_ deck: FichaDeck) -> Bool {
        guard let file = fichaDeckFiles.first(where: { $0.deck == deck }) else {
            record(.fichaDeckMissing(deck.shownName), for: .addFichaDeck(deck))
            return false
        }
        guard perform(.addFichaDeck(deck), { engine throws(EngineError) in _ = try engine.addFichaDeck(file) }) else {
            return false
        }
        sidebarItem = .cards(.deck(deck.name))
        return true
    }

    /// Adds `decks`, one of Ficha's folders' by its name, `folder`, as How
    /// fast?'s Start does before it saves the pace, one after another, in
    /// their order, each into the folder, as `addFichaDeck(_:)` adds each,
    /// and has the sidebar choose the folder in Your Decks once the window
    /// reads the cards again; or, at the first that couldn't come in,
    /// records why and stops, those before it staying in: whether they all
    /// came in.
    mutating func addFichaDecks(_ decks: [FichaDeck], into folder: String) -> Bool {
        for deck in decks {
            guard addFichaDeck(deck) else { return false }
        }
        sidebarItem = .cards(.folder(folder))
        return true
    }
}

extension Engine {
    /// How fast? as it opens about `file`, one of Ficha's decks, before it
    /// comes in, among `listed`, the decks the user has, with the queue the Cards window reads with `activeHours`: its
    /// emoji, "40 cards · one of Ficha's decks", counting the cards that
    /// would come in, or, once they all repeat the user's, as when iCloud
    /// brought them from another device, "You already have all 30 cards",
    /// counting its file's (#641), and each pace's finish date. After its
    /// Add Deck… in the Cards window, and once the Welcome page's Next
    /// leaves the deck picked for How fast? (`WelcomePage.swift`).
    func howFast(adding file: FichaDeckFile, amongDecks listed: [Deck], activeHours: ActiveHours)
        throws(EngineError) -> CardsWindowState.HowFast
    {
        let cards = try cardsForHowFast(adding: [file.file])
        let settings = try cardsWindowQueueSettings(activeHours: activeHours)
        let line = CardsWindowState.HowFast.Line.forFile(holding: file.cardCount, comingIn: cards.cardCount) {
            .fichaDeck(cardCount: $0)
        }
        return CardsWindowState.HowFast(
            about: [file.deck.name], fromFile: .fichaDeck(file.deck), emoji: file.emoji, line: line,
            amongDecks: listed, cards: cards.inReviews, settings: settings, now: now, calendar: calendar)
    }

    /// How fast? as it opens about `folder`, one of Ficha's folders, before
    /// its decks not added come in, among `listed`, the decks the user has,
    /// with the queue the Cards window reads with `activeHours`: its first
    /// deck's emoji, "Flores · 3 decks · 90 cards", counting the cards that
    /// would come in, one deck after another, or, once they all repeat the
    /// user's, "You already have all 90 cards", counting its decks' files'
    /// (ADR 0053), and each pace's finish date, the folder's last deck's in
    /// the queue (#645); with the decks `listed` doesn't hold, which Start
    /// keeps in the folder's order (`decksComingInNew`).
    func howFast(adding folder: CardsWindowState.FichaFolder, amongDecks listed: [Deck], activeHours: ActiveHours)
        throws(EngineError) -> CardsWindowState.HowFast
    {
        let cards = try cardsForHowFast(adding: folder.decks.map(\.file))
        let settings = try cardsWindowQueueSettings(activeHours: activeHours)
        let line = CardsWindowState.HowFast.Line.forFile(holding: folder.cardCount, comingIn: cards.cardCount) {
            .fichaFolder(name: folder.name, deckCount: folder.decks.count, cardCount: $0)
        }
        let names = folder.decks.map(\.deck.name)
        var howFast = CardsWindowState.HowFast(
            about: names, fromFile: .fichaFolder(name: folder.name, decks: folder.decks.map(\.deck)),
            emoji: folder.emoji, line: line, amongDecks: listed, cards: cards.inReviews, settings: settings, now: now,
            calendar: calendar)
        howFast.decksComingInNew = names.filter { name in !listed.contains { $0.name == name } }
        return howFast
    }

    /// What How fast? reads of the cards for `files`, decks' `.ficha` files,
    /// one of Ficha's decks or another, or a folder's decks, before they come
    /// in, one after another, in one read: those in the user's reviews, as
    /// the planners take them, with the files' cards as they'd come in now,
    /// as `addDeck(_:)` imports each, but for those that repeat one of the
    /// user's, or a card of a file before, which it skips; and how many come
    /// in.
    func cardsForHowFast(adding files: [DeckFile]) throws(EngineError)
        -> (inReviews: CardsInReviews, cardCount: Int)
    {
        let now = time.now
        return try read { db in
            let coming = try cardsComingIn(files.map(\.preview), at: now, in: db)
            return (inReviews: try cardsThatShowUp(in: db, adding: coming).inReviews, cardCount: coming.count)
        }
    }
}
