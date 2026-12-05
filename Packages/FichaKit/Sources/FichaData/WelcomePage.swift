import FichaCore
import Foundation

// The Welcome page's state (ADR 0035, ADR 0041, ADR 0044, ADR 0052, ADR 0053,
// #467, #597, #638, #640, #641, ADR 0055, #651, ADR 0056, #664): the page opens on an animation of Ficha at
// work, which the app draws, under which it says welcome, what Ficha is and
// how it works; its Next goes on to what each answer does, a card hopping
// along the spans the scheduler gives a new card at a new install's settings
// (`WelcomeAnswers`), with Back to the animation; its Next goes on to Ficha's decks, which it says come with
// Ficha while it offers one, first by folder, each folder with its decks'
// emoji and how many decks and cards it brings, then, once one is chosen,
// the folder's decks, each with its emoji, name and description, to pick one
// (#651), with Back to the folders; or a deck of one's own, from the
// folders, which asks for its name, with the New Deck sheet's
// checks (`CardsWindowState.NewDeckEntry`). A deck whose cards become the
// user's while the page is open, as iCloud brings them from another device,
// leaves the decks it offers, picked or not, and the decks step names it
// under them: at once on the animation and the decks, and, from How fast?,
// once Back returns to the decks. Each of Ficha's decks has Preview…, which
// shows the deck in the page, in place of the decks step, with all its cards
// and its first chosen, as the Cards window shows one not added
// (`FichaDeckPreview`, #598), until its Done, which picks and adds nothing,
// or its Pick This Deck, which picks it and adds nothing either; then How
// fast?, for the deck picked, as the Cards window asks it (`HowFast.swift`):
// for one of Ficha's decks before it comes in, as after its Add Deck…
// (`CardsWindowFichaDecks.swift`), and for the user's own with the paces
// alone, which the Cards window's New Deck… no longer asks (#662); then
// whether Ficha opens at login, as `AppOpening` asks it. Its button adds the deck picked through the import
// of Ficha's deck files (`Engine.addFichaDeck(_:)`), or makes the user's own
// deck with no card, saves the pace chosen, and puts the deck first when Put
// it first is ticked, as How fast?'s Start does
// (`Engine.startHowFast(_:)`). After the user's own deck, that ends the page,
// naming the deck the Cards window opens on; after one of Ficha's decks, the
// page goes on to Shall we begin?, when a review now brings the deck's first
// new card, whose Show Me a Card ends it for the app to open the review panel
// on a review now that starts with that card, in place of the Cards window,
// and whose Later ends it as the user's own deck does. When a review now
// brings none of the deck's cards, as when the user already met today's new
// cards on another device, or another deck goes first in the queue, the page
// ends there, as Later ends it. When the page doesn't ask whether Ficha opens
// at login, How fast?'s Next does that question's work, with no question.
// Skip passes the decks step with no deck and no pace, straight to whether
// Ficha opens at login, or to the page's end when it doesn't ask.

/// The Welcome page, as the app draws it (`App/WelcomePage.swift`): which
/// step it's on, what it offers and what the user picked, and, once it ended,
/// whether the app opens the review panel on a review now, or the Cards
/// window, and on which deck.
public struct WelcomePageState: Sendable {
    /// The page's steps, in their order: the animation, what each answer
    /// does, the decks, How fast? for the deck picked, whether Ficha opens
    /// at login, and Shall we begin? after one of Ficha's decks. Skip goes
    /// from the decks to whether Ficha opens at login; there's no Back but
    /// what each answer does', How fast?'s and a folder's decks'.
    public enum Step: Sendable, Equatable {
        /// The first step (#597): an animation of Ficha at work, a card
        /// dropping from its menu-bar icon and answered, with welcome, what
        /// Ficha is and how it works (#638), where to look for the icon, and
        /// Next.
        case intro
        /// The second step (ADR 0056, #664): what each answer does, a card
        /// hopping along a line of time as each button lights, with Back to
        /// the animation and Next.
        case answers
        /// The decks step, in two levels (#651): first "What do you want to
        /// remember?", that Ficha's decks come with it, while it offers one
        /// (#638), the folders of Ficha's decks, those decks that became the
        /// user's while the page was open, under them (#641), Make my own
        /// deck, and Skip; then, once a folder is chosen (`openFolder`), its
        /// decks, with Back; or, in its place while `preview` holds one, the
        /// preview of one of the folder's decks (#640).
        case start
        /// How fast?, for the deck picked.
        case howFast
        /// Whether Ficha opens at login, which the page shows only when it
        /// asks (`AppOpening.asks`), or, when it doesn't, to try again once
        /// getting the deck ready failed, with Continue alone.
        case openAtLogin
        /// The last step, once one of Ficha's decks was added and a review
        /// now brings its first new card (#597): "Shall we begin?", with Show
        /// Me a Card, which ends the page for a review now that starts with
        /// that card, and Later.
        case shallWeBegin
    }

    /// A folder of Ficha's decks, as the decks step offers it, first,
    /// before its decks (#651): its name and its decks the page offers.
    public struct Folder: Sendable, Equatable {
        /// The folder's name, as each of its decks names it
        /// (`FichaDeck.folder`): "Flores".
        public let name: String
        /// Its decks the page offers, those the user hasn't added, in
        /// `FichaDeck`'s order.
        public let decks: [FichaDeckFile]

        /// Each of its decks' emoji, in their order, those with one, which
        /// its tile shows.
        public var emojis: [String] {
            decks.compactMap(\.emoji)
        }

        /// How many cards its decks bring, all of them, which its tile says
        /// after how many decks: "3 decks · 90 cards".
        public var cardCount: Int {
            decks.map(\.cardCount).reduce(0, +)
        }
    }

    /// What the user picked on the page's decks step.
    public enum Pick: Sendable, Equatable {
        /// One of Ficha's decks.
        case fichaDeck(FichaDeck)
        /// Make my own deck, whose name the page asks for.
        case ownDeck
    }

    /// The engine the login step's buttons add or make the deck with.
    let engine: Engine
    /// The app's settings: How fast?'s finish dates count with their active
    /// hours, and Shall we begin? asks a review now with them, and the pace
    /// the page saved, for the added deck's first new card.
    let settings: ReviewSettings
    /// Whether Ficha opens at login, as the page asks it, which the login
    /// step's buttons answer.
    public internal(set) var opening: AppOpening
    /// The step on what each answer does, with the spans the scheduler
    /// gives a new card at a new install's settings (ADR 0056, #664), or
    /// nil when they couldn't be worked out, and the page passes the step.
    public internal(set) var answers: WelcomeAnswers?
    /// The step the page is on, from its animation.
    public internal(set) var step: Step = .intro
    /// Ficha's decks the page offers, as the app read them from its bundle,
    /// in `FichaDeck`'s order, each with its emoji, name and description:
    /// those the user hasn't added, as another device may have, also while
    /// the page is open, as it offers them again on its animation, what each
    /// answer does and its decks (`cardsChanged()`) and once Back returns to them (`goBack()`),
    /// and none whose file couldn't be read.
    public internal(set) var fichaDecks: [FichaDeckFile] = []
    /// The folder whose decks the decks step shows, in place of the folders,
    /// by its name, or nil while it shows the folders (#651).
    public internal(set) var openFolder: String?
    /// The preview, which the page shows in place of the decks step, at the
    /// page's size (#598, #640): one of Ficha's decks the page offers, seen
    /// whole, with the card chosen in it, or nil while it's closed.
    public internal(set) var preview: FichaDeckPreview?
    /// Ficha's decks the page offered until their cards became the user's
    /// while it was open, as iCloud brings them (#641), in `FichaDeck`'s
    /// order, each once, which the decks step names under its tiles, those
    /// of the folder open while one is (`namedAlreadyYours`): "You already
    /// have Flores de florería."
    public internal(set) var alreadyYours: [FichaDeck] = []
    /// Ficha's decks as the app read them from its bundle, every file it
    /// could read, in `FichaDeck`'s order, which `cardsChanged()` offers
    /// again as the user's cards change, and `goBack()` as Back returns to
    /// the decks: none until it gives them (`offerFichaDecks(_:)`).
    var fichaDeckFiles: [FichaDeckFile] = []
    /// What the user picked, or nil until they pick.
    public internal(set) var pick: Pick?
    /// What the name field of the user's own deck holds.
    public internal(set) var ownDeckName = ""
    /// How fast?, for the deck picked, once Next left the decks step: it
    /// stays as Back goes back, and Next makes it again, for the deck picked
    /// then, keeping the pace chosen.
    public internal(set) var howFast: CardsWindowState.HowFast?
    /// Whether the page ended: once the login step's buttons, or How fast?'s
    /// Next or Continue or Skip when it doesn't ask, made the user's own deck
    /// or added none, or added one of Ficha's decks whose first new card a
    /// review now doesn't bring, or once Shall we begin?'s buttons were
    /// pressed.
    public internal(set) var isOver = false
    /// The deck the Cards window opens on once the page ends, by its whole
    /// name: the user's own deck, once the page made it; nil otherwise.
    public internal(set) var deckToOpenOn: String?
    /// The one of Ficha's decks the page added, which Shall we begin? names:
    /// "Your first card from <deck> is ready."; nil while it added none.
    public internal(set) var addedFichaDeck: FichaDeck?
    /// The added deck's first new card, by id and the way it shows, as a
    /// review now brings it once the deck was added, which Shall we begin?
    /// offers and Show Me a Card brings first (#597); nil while the page
    /// added none of Ficha's decks, and when a review now brings none of its
    /// cards.
    public internal(set) var firstCard: CardWay?
    /// Whether the page ended with Show Me a Card, for the app to open the
    /// review panel on a review now that starts with `firstCard`, in place
    /// of the Cards window (#597).
    public internal(set) var startsReviewNow = false
    /// Why Next or the login step's buttons couldn't read How fast?, or add
    /// or make the deck, which the page says until the user closes it, or
    /// nil.
    public internal(set) var failure: EngineError?

    /// Whether the Cards window opens once the page ended: as `AppOpening`
    /// says, unless Show Me a Card ended it, since the review panel opens on
    /// a review now then, and the first card is the point (#597).
    public var opensCardsWindow: Bool {
        opening.opensCardsWindow && !startsReviewNow
    }

    /// Whether How fast?'s Next ends the page, for the app to call it
    /// Continue: when the page doesn't ask whether Ficha opens at login, and
    /// no Shall we begin? follows, since none of Ficha's decks is picked.
    public var howFastEndsThePage: Bool {
        guard step == .howFast, !opening.asks else { return false }
        if case .fichaDeck = pick {
            return false
        }
        return true
    }

    /// Whether the decks step says, under "What do you want to remember?",
    /// that the decks come with Ficha, ready to start (#638): while the page
    /// offers one of Ficha's decks.
    public var saysDecksComeWithFicha: Bool {
        !fichaDecks.isEmpty
    }

    /// The folders of Ficha's decks the decks step offers first (#651), in
    /// `FichaDeck`'s order, each with its decks the page offers, and none
    /// whose decks the user all has.
    public var folders: [Folder] {
        var names: [String] = []
        for file in fichaDecks where !names.contains(file.deck.folder) {
            names.append(file.deck.folder)
        }
        return names.map { name in Folder(name: name, decks: fichaDecks.filter { $0.deck.folder == name }) }
    }

    /// The folder open on the decks step, as `folders` has it, or nil while
    /// the step shows the folders.
    public var folder: Folder? {
        guard let openFolder else { return nil }
        return folders.first { $0.name == openFolder }
    }

    /// Ficha's decks the decks step names under its tiles, those whose cards
    /// became the user's while the page was open: all of `alreadyYours`
    /// with the folders, and those of the open folder with its decks.
    public var namedAlreadyYours: [FichaDeck] {
        guard let openFolder else { return alreadyYours }
        return alreadyYours.filter { $0.folder == openFolder }
    }

    /// Whether the page asks for the name of the user's own deck: once Make
    /// my own deck is picked.
    public var asksForOwnDeckName: Bool {
        pick == .ownDeck
    }

    /// What the name field of the user's own deck makes of its text, with
    /// the New Deck sheet's checks (`CardsWindowState.NewDeckEntry`): nil
    /// while the page doesn't ask for it.
    public var ownDeckEntry: CardsWindowState.NewDeckEntry? {
        guard asksForOwnDeckName else { return nil }
        return CardsWindowState.NewDeckEntry(checking: ownDeckName)
    }

    /// Whether Next is on, on the decks step: once one of Ficha's decks is
    /// picked, or a name the checks take is typed for the user's own deck.
    public var canGoOn: Bool {
        switch pick {
        case .fichaDeck:
            return true
        case .ownDeck:
            guard case .name? = ownDeckEntry else { return false }
            return true
        case nil:
            return false
        }
    }

    /// Takes Ficha's decks as the app read them from its bundle
    /// (`Engine.readFichaDeck(_:at:)`), each deck's file or why it couldn't
    /// be read, keeps the files it could read, which `cardsChanged()` and
    /// `goBack()` offer again, and offers those the user hasn't added, in
    /// `FichaDeck`'s order: none whose file couldn't be read, such as one
    /// missing from a damaged copy of the app, which the log says, as the
    /// Cards window leaves it out. When the engine can't tell which are
    /// added, it offers them all, since adding one twice adds nothing, and
    /// says why. A deck picked that it no longer offers is no longer picked,
    /// and its preview closes.
    public mutating func offerFichaDecks(_ read: [FichaDeck: Result<FichaDeckFile, EngineError>]) {
        fichaDeckFiles = FichaDeck.files(in: read).files
        do throws(EngineError) {
            fichaDecks = try engine.fichaDecks(among: fichaDeckFiles)
        } catch {
            fichaDecks = fichaDeckFiles
            failure = error
        }
        dropWhatItNoLongerOffers()
    }

    /// Offers Ficha's decks again once the user's cards changed while the
    /// page is on its animation, what each answer does or its decks, as when iCloud brings them
    /// from another device (#641), as `offerAgain()` does. On How fast? and
    /// after, it does nothing, so How fast? and the pick stay as they were
    /// while it's open, since adding a deck twice adds nothing: the import
    /// skips the cards that repeat the user's. Back offers the decks again
    /// (`goBack()`).
    public mutating func cardsChanged() {
        guard step == .intro || step == .answers || step == .start else { return }
        offerAgain()
    }

    /// Offers Ficha's decks again among the files `offerFichaDecks(_:)` kept,
    /// as it offers them: a deck whose cards became the user's leaves the
    /// tiles, picked or not, so it's no longer picked and its preview
    /// closes, and `alreadyYours` names it, until it's offered again, as
    /// once its cards were all deleted on the other device (ADR 0053, #641).
    /// When the engine can't tell which are added, it keeps what it offers,
    /// and the log says why, with no alert, since the user asked for
    /// nothing.
    private mutating func offerAgain() {
        let offered: [FichaDeckFile]
        do throws(EngineError) {
            offered = try engine.fichaDecks(among: fichaDeckFiles)
        } catch {
            logger.error(
                """
                Couldn't tell which of Ficha's decks the user has, to offer them again, so the Welcome page offers \
                the same: \(String(describing: error), privacy: .public)
                """)
            return
        }
        let isOffered = { (deck: FichaDeck) in offered.contains { $0.deck == deck } }
        let named = alreadyYours + fichaDecks.map(\.deck).filter { !isOffered($0) }
        alreadyYours = FichaDeck.allCases.filter { named.contains($0) && !isOffered($0) }
        fichaDecks = offered
        dropWhatItNoLongerOffers()
    }

    /// Unpicks the one of Ficha's decks picked, and closes the preview of
    /// one, once the page no longer offers it, and the folder open once it
    /// offers none of its decks, back to the folders, which name them
    /// (#651).
    private mutating func dropWhatItNoLongerOffers() {
        if let openFolder, !fichaDecks.contains(where: { $0.deck.folder == openFolder }) {
            self.openFolder = nil
        }
        if case .fichaDeck(let deck) = pick, !fichaDecks.contains(where: { $0.deck == deck }) {
            pick = nil
        }
        if let deck = preview?.deck, !fichaDecks.contains(where: { $0.deck == deck }) {
            preview = nil
        }
    }

    /// A folder's tile, on the decks step's folders: shows the folder's
    /// decks, in place of the folders (#651), while no folder is open. A
    /// pick of the user's own deck is dropped, since Make my own deck stays
    /// with the folders and Next is off until a deck of the folder is
    /// picked; the name typed is kept.
    public mutating func chooseFolder(_ name: String) {
        guard step == .start, openFolder == nil, folders.contains(where: { $0.name == name }) else { return }
        openFolder = name
        if pick == .ownDeck {
            pick = nil
        }
    }

    /// Picks `deck`, one of Ficha's decks the page offers, in the folder
    /// open (#651).
    public mutating func pickFichaDeck(_ deck: FichaDeck) {
        guard step == .start, openFolder == deck.folder, fichaDecks.contains(where: { $0.deck == deck }) else {
            return
        }
        pick = .fichaDeck(deck)
    }

    /// Ticks Make my own deck, which picks it and asks for its name, or
    /// unticks it when `isOn` is false, which leaves nothing picked while it
    /// was, and keeps the name typed.
    /// Make my own deck stays with the folders (#651): with a folder open,
    /// it does nothing.
    public mutating func chooseOwnDeck(_ isOn: Bool) {
        guard step == .start, openFolder == nil else { return }
        if isOn {
            pick = .ownDeck
        } else if pick == .ownDeck {
            pick = nil
        }
    }

    /// Takes what the name field of the user's own deck holds.
    public mutating func nameOwnDeck(_ text: String) {
        ownDeckName = text
    }

    /// Next: goes on to the next step: what each answer does after the
    /// animation, or the decks when the page passes that step, as when its
    /// spans couldn't be worked out; the decks after what each answer does; How
    /// fast? after the decks, while it's on, once it read How fast? for the
    /// deck picked, or records why it couldn't and stays; and whether Ficha
    /// opens at login after How fast?, or, when the page doesn't ask, does
    /// that step's work from How fast?, as its Continue would, so it never
    /// shows a step with nothing to ask: it gets the deck ready, then ends
    /// the page, or goes on to Shall we begin? after one of Ficha's decks
    /// whose first card a review now brings.
    public mutating func goOn() {
        switch step {
        case .intro:
            step = answers == nil ? .start : .answers
        case .answers:
            step = .start
        case .start:
            guard canGoOn, let asked = howFastForThePick() else { return }
            var chosen = asked
            if let pace = howFast?.pace {
                chosen.choose(pace)
            }
            howFast = chosen
            step = .howFast
        case .howFast:
            step = .openAtLogin
            if !opening.asks {
                answer(.continued)
            }
        case .openAtLogin, .shallWeBegin:
            return
        }
    }

    /// Skip, on the decks step: passes the page without a deck, adding or
    /// making none and saving no pace, as for someone whose cards come from
    /// another device. It goes straight to whether Ficha opens at login, or,
    /// when the page doesn't ask, ends it, as Continue would, with no deck
    /// for the Cards window to open on and no Shall we begin?.
    public mutating func skip() {
        guard step == .start, openFolder == nil, !isOver else { return }
        pick = nil
        howFast = nil
        step = .openAtLogin
        if !opening.asks {
            answer(.continued)
        }
    }

    /// Back, on How fast?: goes back to the decks step, on the folder it
    /// left (#651), and offers Ficha's decks again there, as a change to the
    /// user's cards does (`offerAgain()`), keeping what was picked while the
    /// page still offers it: a deck whose cards became the user's while How
    /// fast? was open leaves the tiles, is no longer picked, and the decks
    /// step names it (#641), and a folder left with none goes back to the
    /// folders. On a folder's decks, with no preview open, Back goes back to
    /// the folders, with nothing picked (#651). On what each answer does,
    /// Back goes back to the animation (#664). The other steps have no Back.
    public mutating func goBack() {
        switch step {
        case .answers:
            step = .intro
        case .howFast:
            step = .start
            offerAgain()
        case .start where openFolder != nil && preview == nil:
            openFolder = nil
            pick = nil
        default:
            return
        }
    }

    /// Chooses `pace` in How fast?'s radio group, which the login step's
    /// buttons save.
    public mutating func chooseHowFastPace(_ pace: Pace) {
        howFast?.choose(pace)
    }

    /// Ticks How fast?'s Put it first, or unticks it when `isFirst` is
    /// false, while it's offered, which the login step's buttons do.
    public mutating func putHowFastFirst(_ isFirst: Bool) {
        howFast?.putFirst(isFirst)
    }

    /// The login step's buttons, Open at Login, Not Now or Continue: adds the
    /// deck picked or makes the user's own, saves the pace chosen, and puts
    /// the deck first when Put it first is ticked, as How fast?'s Start
    /// does; then answers whether Ficha opens at login. After one of Ficha's
    /// decks, it goes on to Shall we begin?, which names the deck, when a
    /// review now brings the deck's first new card (`firstCard`); otherwise
    /// it ends the page, as Later would, or, after the user's own deck,
    /// naming it for the Cards window to open on. Once Skip passed the decks
    /// step, with nothing picked, it only answers and ends the page. When the
    /// engine can't, it records why, answers nothing and stays, for the
    /// button to try again, which adds or makes nothing twice.
    public mutating func answer(_ answer: AppOpening.Answer) {
        guard step == .openAtLogin, !isOver else { return }
        let made: String?
        do throws(EngineError) {
            made = try addOrMakeThePick()
            if let howFast {
                try engine.startHowFast(howFast)
            }
        } catch {
            failure = error
            return
        }
        opening.answer(answer)
        if case .fichaDeck(let deck) = pick {
            addedFichaDeck = deck
            firstCard = firstNewCard(of: deck)
            if firstCard != nil {
                step = .shallWeBegin
                return
            }
        }
        deckToOpenOn = made
        isOver = true
    }

    /// Show Me a Card, on Shall we begin?: ends the page with
    /// `startsReviewNow`, for the app to open the review panel on a review
    /// now that starts with `firstCard`, the added deck's first new card,
    /// also while other cards are due, in place of the Cards window (#597).
    public mutating func showMeACard() {
        guard step == .shallWeBegin, !isOver else { return }
        startsReviewNow = true
        isOver = true
    }

    /// Later, on Shall we begin?: ends the page, for the app to go on as
    /// after the user's own deck, with the Cards window when `AppOpening`
    /// says it opens, and the deck's first card in its first appearance.
    public mutating func later() {
        guard step == .shallWeBegin, !isOver else { return }
        isOver = true
    }

    /// Preview…, on a tile of the decks step: opens the preview on `deck`,
    /// one of Ficha's decks the page offers in the folder open (#651), in
    /// place of the folder's decks, with the deck's first card chosen, so
    /// the card's side of the preview is never empty (#640), picking and
    /// adding nothing.
    public mutating func previewFichaDeck(_ deck: FichaDeck) {
        guard step == .start, openFolder == deck.folder, let file = fichaDecks.first(where: { $0.deck == deck })
        else { return }
        var opened = FichaDeckPreview(file)
        opened.choose(0)
        preview = opened
    }

    /// Chooses the card at `index` in the preview's deck, which the preview
    /// shows whole.
    public mutating func choosePreviewCard(_ index: Int) {
        preview?.choose(index)
    }

    /// Chooses the card an arrow key goes to in the preview's grid, its
    /// tiles laid out `tilesPerRow` a row, or its first card while none is
    /// chosen.
    public mutating func movePreviewChoice(_ move: CardsWindowState.TileMove, tilesPerRow: Int) {
        preview?.move(move, tilesPerRow: tilesPerRow)
    }

    /// The preview's Done: closes it, back on the folder's decks, which it
    /// opened from, with the pick as it was.
    public mutating func closePreview() {
        preview = nil
    }

    /// The preview's Pick This Deck (#640): picks the deck it shows, in
    /// place of what was picked, as `pickFichaDeck(_:)` does, and closes it,
    /// back on the folder's decks, adding nothing.
    public mutating func pickPreviewedDeck() {
        guard let deck = preview?.deck else { return }
        pickFichaDeck(deck)
        closePreview()
    }

    /// Closes what the page says went wrong.
    public mutating func dismissFailure() {
        failure = nil
    }

    /// How fast? for the deck picked, as the Cards window asks it: for one
    /// of Ficha's decks before it comes in, or for the user's own deck, by
    /// its whole name, with the paces alone;
    /// or nil once it recorded why it couldn't read it.
    private mutating func howFastForThePick() -> CardsWindowState.HowFast? {
        do throws(EngineError) {
            let decks = try engine.decks()
            switch pick {
            case .fichaDeck(let deck):
                guard let file = fichaDecks.first(where: { $0.deck == deck }) else {
                    throw EngineError.fichaDeckMissing(deck.shownName)
                }
                return try engine.howFast(adding: file, amongDecks: decks, activeHours: settings.activeHours)
            case .ownDeck:
                guard case .name(let name)? = ownDeckEntry else { return nil }
                return try engine.howFast(aboutNewDeck: name, amongDecks: decks, activeHours: settings.activeHours)
            case nil:
                return nil
            }
        } catch {
            failure = error
            return nil
        }
    }

    /// The first new card of `deck`, the one of Ficha's decks the page just
    /// added, by id and the way it shows, as a review now brings it at the
    /// engine's time, with the app's settings and the pace the page saved
    /// (`Engine.reviewNow(_:startingWith:)`); nil when a review now brings
    /// none of its cards: when today's new cards were met, as on another
    /// device, when another deck goes first in the queue new cards come
    /// from, or when due cards leave no room for a new one. When it can't be
    /// read, nil, and the log says why: the page then ends as Later ends it.
    private func firstNewCard(of deck: FichaDeck) -> CardWay? {
        do throws(EngineError) {
            var reviewing = settings
            reviewing.progress = try engine.progressSettings()
            for case .new(let card, let way) in try engine.reviewNow(reviewing) where card.deck == deck.name {
                return CardWay(cardID: card.id, way: way)
            }
            return nil
        } catch {
            logger.error(
                """
                Couldn't read the first card of \(deck.name, privacy: .public) for Shall we begin?: \
                \(String(describing: error), privacy: .public)
                """)
            return nil
        }
    }

    /// Adds the one of Ficha's decks picked, or makes the user's own deck
    /// with no card, whose whole name it returns; nil for one of Ficha's.
    private func addOrMakeThePick() throws(EngineError) -> String? {
        switch pick {
        case .fichaDeck(let deck):
            guard let file = fichaDecks.first(where: { $0.deck == deck }) else {
                throw EngineError.fichaDeckMissing(deck.shownName)
            }
            try engine.addFichaDeck(file)
            return nil
        case .ownDeck:
            return try engine.makeDeck(named: ownDeckName)
        case nil:
            return nil
        }
    }
}

extension Engine {
    /// Opens the Welcome page as `opening` shows it, on its animation, with
    /// the step on what each answer does worked out from the spans the
    /// scheduler gives a new card at a new install's settings
    /// (`WelcomeAnswers`), or, when it can't work them out, none, which the
    /// log says and the page passes; with Ficha's decks as the app read them from its bundle
    /// (`readFichaDeck(_:at:)`), as `WelcomePageState.offerFichaDecks(_:)`
    /// takes them, none while it hasn't read them yet, and `settings`, the
    /// app's, whose active hours How fast? counts with, and with which Shall
    /// we begin? asks a review now for the added deck's first new card.
    public func openWelcomePage(
        _ opening: AppOpening, fichaDecks: [FichaDeck: Result<FichaDeckFile, EngineError>], settings: ReviewSettings
    ) -> WelcomePageState {
        var page = WelcomePageState(engine: self, settings: settings, opening: opening)
        do throws(SchedulingError) {
            page.answers = try WelcomeAnswers(scheduler: .newInstall)
        } catch {
            logger.error(
                """
                Couldn't work out the spans of the Welcome page's step on what each answer does, so the page passes \
                it: \(String(describing: error), privacy: .public)
                """)
        }
        page.offerFichaDecks(fichaDecks)
        return page
    }
}
