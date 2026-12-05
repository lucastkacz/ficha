import FichaCore
import Foundation

// How fast? (ADR 0034, #491): a sheet over the Cards window, as a deck with
// cards comes in, that asks how fast new cards come, for every deck
// together, which it says under its title (#662), and where the deck goes in
// the queue new cards come from. It opens after Add Deck… on one of Ficha's
// decks, before it comes in, and after Add All… on one of Ficha's folders,
// before its decks come in, for them all, with one finish date, the last
// deck's (#645, `CardsWindowFichaDecks.swift`), and after Open Deck… or
// Finder opened a deck's `.ficha`, before it comes in
// (`CardsWindowOpenDeck.swift`). A deck the New Deck or New Folder sheet
// makes, with no card, asks none: the New Deck sheet says where it goes in
// the queue itself, with Put it first (ADR 0055, `CardsWindowDecks.swift`).
// Each pace's finish date, where the deck is and with the deck first, is
// FichaCore's, as the queue counts it (`DeckQueue.swift`), with the settings
// the window reads the queue with. Start adds one of Ficha's decks, a
// folder's decks in its order, or the deck of a `.ficha`, saves the pace as
// `ficha pace` does, and puts the deck first as `ficha deck queue --first`
// does, a folder's decks in its order, when Put it first is ticked; Cancel
// changes nothing, so one of Ficha's decks, a folder's, or a `.ficha`'s,
// isn't added. The Welcome page
// asks it too, as a step of its own, for one of Ficha's decks or a deck of
// the user's own, and its login step's buttons start it, or How fast?'s
// Next or Continue when the page doesn't ask (`WelcomePage.swift`).

extension CardsWindowState {
    /// How fast?, while the window asks it: the deck it asks about, the three
    /// paces, each with its new cards a day and, when the deck has new cards,
    /// when they're all met, and where the deck goes in the queue.
    public struct HowFast: Sendable, Equatable {
        /// What How fast? asks about.
        public enum Subject: Sendable, Equatable {
            /// A new deck with no card, by its whole name, or Default by
            /// `Deck.defaultName`: the Welcome page's deck of the user's
            /// own, before the page makes it.
            case deck(String)
            /// One of Ficha's decks, after its Add Deck…, before it comes in
            /// (#458): its cards counted as they'd come in now, those that
            /// repeat none of the user's, into the deck of theirs by its
            /// name at its place in the queue, or else last, and Start adds
            /// it.
            case fichaDeck(FichaDeck)
            /// The deck a `.ficha` holds, after Open Deck… or Finder opened
            /// it, before it comes in (#554): its cards counted as for one
            /// of Ficha's decks, into the deck its `deck.json` names, and
            /// Start adds it.
            case deckFile(DeckFile)
            /// One of Ficha's folders, by its name, after its Add All…,
            /// with its decks the user hasn't added, in `FichaDeck`'s order,
            /// before they come in (#645): their cards counted as they'd
            /// come in, one deck after another, and Start adds them all, in
            /// that order, each into the folder.
            case fichaFolder(name: String, decks: [FichaDeck])
        }

        /// What the line under the deck's name says.
        public enum Line: Sendable, Equatable {
            /// "No cards yet": the Welcome page's deck of the user's own.
            case noCards
            /// "40 cards · one of Ficha's decks": one of Ficha's decks, with a
            /// count of its cards, never 0: in How fast?, those that would
            /// come in, those of its file that repeat none of the user's
            /// (#458), while some would, and `allYours` once none would
            /// (#641); and under the deck's name in the Cards window, before
            /// its Add Deck…, every card its file holds
            /// (`FichaDeckFile.cardCount`).
            case fichaDeck(cardCount: Int)
            /// "12 cards · from Capitales.ficha": the deck of a `.ficha`,
            /// with a count of the cards that would come in, as for one of
            /// Ficha's decks, never 0, and the file's name.
            case deckFile(cardCount: Int, fileName: String)
            /// "You already have all 30 cards" (#641): one of Ficha's decks,
            /// the deck of a `.ficha`, or one of Ficha's folders (#645), none
            /// of whose cards would come in, since they all repeat the
            /// user's, as when iCloud brought them from another device, with
            /// the count of the files' cards, in place of "0 cards".
            case allYours(cardCount: Int)
            /// "Flores · 3 decks · 90 cards" (#645): one of Ficha's folders,
            /// with how many of its decks the user hasn't added, and how
            /// many cards would come in from them, never 0.
            case fichaFolder(name: String, deckCount: Int, cardCount: Int)
        }

        /// A pace, as How fast? offers it, in its radio group.
        public struct PaceOption: Sendable, Equatable {
            /// The pace, whose new cards a day the option says: "2 new a
            /// day".
            public let pace: Pace
            /// When the deck's new cards are all met at this pace, where it
            /// goes in the queue as Put it first says, as
            /// `ReviewSettings.queue(of:now:calendar:)` gives it once the
            /// deck is there: nil when the deck has no new card.
            public let finish: FinishDate?
            /// How the sheet says `finish`: "all met by mid-December".
            public let wording: FinishDate.Wording?
        }

        /// What it asks about.
        public let subject: Subject
        /// The decks it asks about, as the sidebar lists them, with their
        /// emoji, in the queue's order, which the sheet names at its top:
        /// none for one of Ficha's decks, or a `.ficha`'s, which the sheet
        /// names as it is.
        public let decks: [Deck]
        /// The emoji the sheet shows before the name of one of Ficha's
        /// decks, or a `.ficha`'s, which `decks` doesn't list: the one its
        /// file holds, which the deck takes as it comes in new, or the
        /// user's own deck's, which keeps its own; nil for none, and for the
        /// decks the user has, whose emoji `decks` holds.
        public let emoji: String?
        /// What the line under the deck's name says.
        public let line: Line
        /// The pace Start saves, ticked in the radio group: the user's as
        /// the sheet opens, or Steady while their new cards a day are no
        /// pace, until they choose another.
        public internal(set) var pace: Pace
        /// The decks with new cards ahead of the deck, or of a folder's
        /// first deck, but for the folder's own, in the queue, in its order, the first the one the user is meeting
        /// now: "Goes after Arte, which you're meeting now." Put it first
        /// puts the deck ahead of them all, and they wait until it's all met:
        /// "Goes first: Arte waits until you've met it all."
        public let decksAhead: [String]
        /// Whether Put it first is ticked: unticked as the sheet opens.
        public internal(set) var putsFirst: Bool
        /// Chill, Steady and Faster, each with when the deck's new cards are
        /// all met at it where the deck is in the queue, as the sheet opens.
        let pacesWhereItIs: [PaceOption]
        /// The same, once the deck is first in the queue, as Put it first
        /// would put it.
        let pacesFirst: [PaceOption]
        /// The decks of one of Ficha's folders the sidebar didn't list as
        /// How fast? opened, by their whole names, in the folder's order,
        /// which Start keeps in that order at the end of the queue while Put
        /// it first is unticked, since decks that come in at one time would
        /// go by name (#645), Start again after one of them couldn't come in
        /// too: none for anything else.
        var decksComingInNew: [String] = []

        /// Whether the sheet says where the deck goes in the queue, and
        /// offers Put it first beside it: while some deck with new cards is
        /// ahead of it, as `decksAhead` says.
        public var offersPutItFirst: Bool {
            !decksAhead.isEmpty
        }

        /// Whether the sheet says, under its title, that the pace is one for
        /// all the user's decks, and that changing it here changes it for
        /// all of them (#662): always, whether or not the user has other
        /// decks, so that no one takes the pace for the deck's own.
        public var saysOnePaceForAllDecks: Bool {
            true
        }

        /// Chill, Steady and Faster, in that order, each with when the deck's
        /// new cards are all met at it, where the deck goes as Put it first
        /// says.
        public var paces: [PaceOption] {
            putsFirst ? pacesFirst : pacesWhereItIs
        }
    }

    /// How fast?, while the window asks it.
    public var howFast: HowFast? {
        guard case .howFast(let howFast) = question else { return nil }
        return howFast
    }

    /// Chooses `pace` in How fast?'s radio group, which Start saves.
    public mutating func chooseHowFastPace(_ pace: Pace) {
        guard case .howFast(var howFast) = question else { return }
        howFast.choose(pace)
        question = .howFast(howFast)
    }

    /// Ticks How fast?'s Put it first, or unticks it when `isFirst` is
    /// false, while it's offered: the paces then say when the deck's new
    /// cards are all met with the deck first in the queue.
    public mutating func putHowFastFirst(_ isFirst: Bool) {
        guard case .howFast(var howFast) = question else { return }
        howFast.putFirst(isFirst)
        question = .howFast(howFast)
    }

    /// Chooses Start in How fast?: for one of Ficha's decks, or a `.ficha`'s,
    /// adds it first (`Engine.addFichaDeck(_:)`, `Engine.addDeck(_:)`), and
    /// the sidebar then chooses the deck; for one of Ficha's folders, adds
    /// each of its decks, in its order, each into the folder, and the
    /// sidebar then chooses the folder in Your Decks (#645);
    /// saves the pace chosen, when it changed, through
    /// `Engine.saveProgressSettings(_:changedFrom:)`, as `ficha pace` does,
    /// puts the deck first through `Engine.moveInQueue(deck:to:)`, as `ficha
    /// deck queue --first` does, or the folder's decks, in its order, when
    /// Put it first is ticked, else keeps the folder's decks in its order at
    /// the end of the queue, and reads the cards again; or records why it
    /// couldn't and goes on asking. One of Ficha's decks, or a `.ficha`'s,
    /// that came in stays in, a folder's too when one of its decks couldn't,
    /// so Start again adds nothing more.
    public mutating func startHowFast() {
        guard case .howFast(let howFast) = question else { return }
        switch howFast.subject {
        case .deck:
            break
        case .fichaDeck(let deck):
            guard addFichaDeck(deck) else { return }
        case .deckFile(let file):
            guard addDeckFile(file) else { return }
        case .fichaFolder(let name, let decks):
            guard addFichaDecks(decks, into: name) else {
                // Those that came in stay in, which the window lists.
                readAgain()
                return
            }
        }
        let done = perform(.startHowFast) { engine throws(EngineError) in
            try engine.startHowFast(howFast)
        }
        if done {
            question = nil
            readAgain()
            askForTheFichaDeckAskedToAdd()
        } else if howFast.subject.comesFromAFile {
            // It came in all the same, which the window lists.
            readAgain()
        }
    }
}

extension CardsWindowState.HowFast.Subject {
    /// Whether it's a deck that comes in from a file once Start adds it: one
    /// of Ficha's decks, or a `.ficha`'s.
    var comesFromAFile: Bool {
        switch self {
        case .deck: false
        case .fichaDeck, .deckFile, .fichaFolder: true
        }
    }

    /// The decks Put it first puts first, by their whole names, in the
    /// order they go: the deck it asks about, or a folder's decks, in its
    /// order.
    var decksPutFirst: [String] {
        switch self {
        case .deck(let deck): [deck]
        case .fichaDeck(let deck): [deck.name]
        case .deckFile(let file): [file.deck]
        case .fichaFolder(_, let decks): decks.map(\.name)
        }
    }
}

extension CardsWindowState.HowFast.Line {
    /// The line under the name of the deck of a file, one of Ficha's decks
    /// or a `.ficha`'s, that holds `fileCardCount` cards, of which `comingIn`
    /// would come in: `counting` that many, while some would; or, once none
    /// would, since they all repeat the user's, "You already have all 30
    /// cards", with the file's count, so that How fast? never says "0 cards"
    /// (#641).
    static func forFile(holding fileCardCount: Int, comingIn: Int, counting: (Int) -> Self) -> Self {
        // A guard, not a path: a deck's file with no cards is refused before
        // How fast? asks, as damaged (`Engine.readDeckFile(at:)`,
        // `DeckFileProblem.damagedDeckFile`), and Ficha's decks all hold
        // cards, so a file here holds some.
        guard comingIn == 0, fileCardCount > 0 else { return counting(comingIn) }
        return .allYours(cardCount: fileCardCount)
    }
}

extension CardsWindowState.HowFast {
    /// Chooses `pace` in the radio group, which Start saves.
    mutating func choose(_ pace: Pace) {
        self.pace = pace
    }

    /// Ticks Put it first, or unticks it when `isFirst` is false, while it's
    /// offered.
    mutating func putFirst(_ isFirst: Bool) {
        guard offersPutItFirst else { return }
        putsFirst = isFirst
    }

    /// How fast? as it opens about `names`, decks among `listed`, those the
    /// sidebar lists, or about `file`, one of Ficha's decks or a `.ficha`'s,
    /// by its name alone, as `names`' one deck, or one of Ficha's folders,
    /// with its decks' names in its order as `names`, before they come in,
    /// with `emoji` before it, with `line` under their names, out of `cards`,
    /// the cards in the user's reviews, with those of `file` as they'd come
    /// in, at `now`, by `calendar`, the engine's, with `settings`' pace and
    /// Ficha's other settings: at the user's pace, or Steady while it's
    /// none, with Put it first unticked, and each pace's finish date, of the
    /// deck, or of the last of the decks in the queue, where they are and
    /// with them first, in `names`' order. The decks ahead are those with
    /// new cards ahead of the first of `names`, in their order, that the
    /// queue lists, but for `names` themselves.
    init(
        about names: [String], fromFile file: Subject? = nil, emoji: String? = nil, line: Line,
        amongDecks listed: [Deck], cards: CardsInReviews, settings: ReviewSettings, now: Date, calendar: Calendar
    ) {
        let queue = settings.queue(of: cards, now: now, calendar: calendar).map(\.deck)
        let inQueueOrder = queue.filter(names.contains) + names.filter { !queue.contains($0) }
        let paces = { (first: Bool) -> [PaceOption] in
            Pace.allCases.map { pace in
                var paced = settings
                paced.newCardsPerDay = pace.newCardsPerDay
                let finish = paced.finishDate(ofTheLastOf: names, first: first, in: cards, now: now, calendar: calendar)
                let wording = finish?.wording(now: now, dayStartsAtHour: settings.dayStartsAtHour, calendar: calendar)
                return PaceOption(pace: pace, finish: finish, wording: wording)
            }
        }
        // The decks ahead of the deck where it is, as FichaCore's queue
        // puts it, or of a folder's first deck there, but for the folder's.
        var decksAhead: [String] = []
        if let place = names.lazy.compactMap({ queue.firstIndex(of: $0) }).first {
            decksAhead = queue[..<place].filter { !names.contains($0) }
        }
        var subject = Subject.deck(names[0])
        var decks = inQueueOrder.compactMap { name in listed.first { $0.name == name } }
        if let file {
            subject = file
            decks = []
        }
        self.init(
            subject: subject, decks: decks, emoji: file == nil ? nil : emoji, line: line,
            pace: Pace(newCardsPerDay: settings.newCardsPerDay) ?? .steady, decksAhead: decksAhead, putsFirst: false,
            pacesWhereItIs: paces(false), pacesFirst: paces(true))
    }
}

extension Engine {
    /// What How fast? reads of the cards: those in the user's reviews, as
    /// the planners take them.
    fileprivate func cardsForHowFast() throws(EngineError) -> CardsInReviews {
        try read { db in try cardsThatShowUp(in: db).inReviews }
    }

    /// How fast? as it opens about `name`, a new deck with no card, by its
    /// whole name, or Default by `Deck.defaultName`, among `listed`, the
    /// decks the user has, with
    /// the queue the Cards window reads with `activeHours`: "No cards yet",
    /// and the paces alone. For the Welcome page's deck of one's own, before
    /// the page makes it (`WelcomePage.swift`); the Cards window's New Deck…
    /// asks none (#662).
    func howFast(aboutNewDeck name: String, amongDecks listed: [Deck], activeHours: ActiveHours)
        throws(EngineError) -> CardsWindowState.HowFast
    {
        let cards = try cardsForHowFast()
        let settings = try cardsWindowQueueSettings(activeHours: activeHours)
        return CardsWindowState.HowFast(
            about: [name], line: .noCards, amongDecks: listed, cards: cards, settings: settings, now: now,
            calendar: calendar)
    }

    /// How fast?'s Start, once the deck it asks about is in, or a folder's
    /// decks: saves the pace chosen as `ficha pace` does
    /// (`saveProgressSettings(_:changedFrom:)`), and puts the deck first as
    /// `ficha deck queue --first` does (`moveInQueue(deck:to:)`), or the
    /// folder's decks first in its order, as that would for each, the last
    /// first (`moveInQueue(decks:first:)`), when Put it first is ticked; else
    /// it puts the folder's decks that came in new (`decksComingInNew`)
    /// last in its order, since decks that came in at once would go by name
    /// (#645). The Cards window's Start does it, and so does the Welcome
    /// page's answer to whether Ficha opens at login (`WelcomePage.swift`).
    func startHowFast(_ howFast: CardsWindowState.HowFast) throws(EngineError) {
        let old = try progressSettings()
        var paced = old
        paced.newCardsPerDay = howFast.pace.newCardsPerDay
        try saveProgressSettings(paced, changedFrom: old)
        let decks = howFast.subject.decksPutFirst
        if howFast.putsFirst, decks.count == 1 {
            try moveInQueue(deck: decks[0], to: .first)
        } else if howFast.putsFirst {
            try moveInQueue(decks: decks, first: true)
        } else if !howFast.decksComingInNew.isEmpty {
            try moveInQueue(decks: howFast.decksComingInNew, first: false)
        }
    }
}
