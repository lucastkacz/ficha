import FichaCore
import Foundation

// The Welcome page's state (ADR 0035, ADR 0041, ADR 0044, #467): the page
// offers Ficha's decks, each with its emoji, name and description, or a deck
// of one's own, which asks for its name, with the New Deck sheet's checks
// (`CardsWindowState.NewDeckEntry`). Each of Ficha's decks has Preview…,
// which opens a sheet over the first step with all its cards, as the Cards
// window shows one not added (`FichaDeckPreview`, #598), until its Done,
// picking and adding nothing; then How fast?, for the deck picked, as
// the Cards window asks it (`HowFast.swift`): for one of Ficha's decks before
// it comes in, as after its Add Deck… (`CardsWindowFichaDecks.swift`), and for
// the user's own with the paces alone, as after New Deck…'s OK; then whether
// Ficha opens at login, as `AppOpening` asks it. Its last button adds the
// deck picked through the import of Ficha's deck files
// (`Engine.addFichaDeck(_:)`), or makes the user's own deck with no card,
// saves the pace chosen, and puts the deck first when Put it first is
// ticked, as How fast?'s Start does (`Engine.startHowFast(_:)`), and names
// the deck the Cards window opens on, the user's own. Skip passes the first
// step with no deck and no pace, straight to whether Ficha opens at login,
// or to the page's end when it doesn't ask.

/// The Welcome page, as the app draws it (`App/WelcomePage.swift`): which
/// step it's on, what it offers and what the user picked, and, once its last
/// button ends it, or Skip when it doesn't ask, the deck the Cards window
/// opens on.
public struct WelcomePageState: Sendable {
    /// The page's steps, in their order.
    public enum Step: Sendable, Equatable {
        /// The first step (#597): an animation of Ficha at work, a card
        /// dropping from its menu-bar icon and answered, with where to look
        /// for the icon, and Next. Stub of the tests first: the page doesn't
        /// open on it yet.
        case intro
        /// "What do you want to remember?": Ficha's decks, Make my own deck,
        /// and Skip.
        case start
        /// How fast?, for the deck picked.
        case howFast
        /// Whether Ficha opens at login, which the page shows only when it
        /// asks (`AppOpening.asks`), or, when it doesn't, to try again once
        /// getting the deck ready failed, with Continue alone.
        case openAtLogin
        /// The last step, once one of Ficha's decks was added (#597): "Shall
        /// we begin?", with Show Me a Card, which ends the page on a review
        /// now, and Later. Stub of the tests first: the page doesn't go to
        /// it yet.
        case shallWeBegin
    }

    /// What the user picked on the page's first step.
    public enum Pick: Sendable, Equatable {
        /// One of Ficha's decks.
        case fichaDeck(FichaDeck)
        /// Make my own deck, whose name the page asks for.
        case ownDeck
    }

    /// The engine the page's last button adds or makes the deck with.
    let engine: Engine
    /// The app's active hours, which How fast?'s finish dates count with.
    let activeHours: ActiveHours
    /// Whether Ficha opens at login, as the page asks it, which its last
    /// button answers.
    public internal(set) var opening: AppOpening
    /// The step the page is on.
    public internal(set) var step: Step = .start
    /// Ficha's decks the page offers, as the app read them from its bundle,
    /// in `FichaDeck`'s order, each with its emoji, name and description:
    /// those the user hasn't added, as another device may have, and none
    /// whose file couldn't be read.
    public internal(set) var fichaDecks: [FichaDeckFile] = []
    /// The Preview sheet over the first step (#598): one of Ficha's decks
    /// the page offers, seen whole, with the card chosen in it, or nil while
    /// it's closed.
    public internal(set) var preview: FichaDeckPreview?
    /// What the user picked, or nil until they pick.
    public internal(set) var pick: Pick?
    /// What the name field of the user's own deck holds.
    public internal(set) var ownDeckName = ""
    /// How fast?, for the deck picked, once Next left the first step: it
    /// stays as Back goes back, and Next makes it again, for the deck picked
    /// then, keeping the pace chosen.
    public internal(set) var howFast: CardsWindowState.HowFast?
    /// Whether the page's last button ended it, or Skip when it doesn't ask.
    public internal(set) var isOver = false
    /// The deck the Cards window opens on once the page ends, by its whole
    /// name: the user's own deck, once the page made it; nil otherwise.
    public internal(set) var deckToOpenOn: String?
    /// The one of Ficha's decks the page added, which Shall we begin? names:
    /// "Your first card from <deck> is ready."; nil while it added none.
    /// Stub of the tests first: for now it's never set.
    public internal(set) var addedFichaDeck: FichaDeck?
    /// Whether the page ended with Show Me a Card, for the app to open the
    /// review panel on a review now, in place of the Cards window (#597).
    /// Stub of the tests first: for now it's never set.
    public internal(set) var startsReviewNow = false
    /// Why Next or the last button couldn't read How fast?, or add or make
    /// the deck, which the page says until the user closes it, or nil.
    public internal(set) var failure: EngineError?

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

    /// Whether Next is on, on the first step: once one of Ficha's decks is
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
    /// be read, and offers those the user hasn't added, in `FichaDeck`'s
    /// order: none whose file couldn't be read, such as one missing from a
    /// damaged copy of the app, which the log says, as the Cards window
    /// leaves it out. When the engine can't tell which are added, it offers
    /// them all, since adding one twice adds nothing, and says why. A deck
    /// picked that it no longer offers is no longer picked.
    public mutating func offerFichaDecks(_ read: [FichaDeck: Result<FichaDeckFile, EngineError>]) {
        let files = FichaDeck.files(in: read).files
        do throws(EngineError) {
            fichaDecks = try engine.fichaDecks(among: files)
        } catch {
            fichaDecks = files
            failure = error
        }
        if case .fichaDeck(let deck) = pick, !fichaDecks.contains(where: { $0.deck == deck }) {
            pick = nil
        }
        if let deck = preview?.deck, !fichaDecks.contains(where: { $0.deck == deck }) {
            preview = nil
        }
    }

    /// Picks `deck`, one of Ficha's decks the page offers.
    public mutating func pickFichaDeck(_ deck: FichaDeck) {
        guard step == .start, fichaDecks.contains(where: { $0.deck == deck }) else { return }
        pick = .fichaDeck(deck)
    }

    /// Ticks Make my own deck, which picks it and asks for its name, or
    /// unticks it when `isOn` is false, which leaves nothing picked while it
    /// was, and keeps the name typed.
    public mutating func chooseOwnDeck(_ isOn: Bool) {
        guard step == .start else { return }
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

    /// Next: goes on to the next step, How fast? after the first, while
    /// it's on, once it read How fast? for the deck picked, or records why
    /// it couldn't and stays; and the last step after How fast?, or, when the
    /// page doesn't ask whether Ficha opens at login, ends it from How fast?,
    /// as Continue, so it never shows a last step with nothing to ask.
    public mutating func goOn() {
        switch step {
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
        case .intro, .openAtLogin, .shallWeBegin:
            // Stub of the tests first: the intro's Next will go on to the
            // first step's decks (#597).
            return
        }
    }

    /// Skip, on the first step: passes the page without a deck, adding or
    /// making none and saving no pace, as for someone whose cards come from
    /// another device. It goes straight to whether Ficha opens at login, or,
    /// when the page doesn't ask, ends it, as Continue would, with no deck
    /// for the Cards window to open on.
    public mutating func skip() {
        guard step == .start, !isOver else { return }
        pick = nil
        howFast = nil
        step = .openAtLogin
        if !opening.asks {
            answer(.continued)
        }
    }

    /// Back, on How fast?: goes back to the first step, keeping what was
    /// picked. The other steps have no Back.
    public mutating func goBack() {
        guard step == .howFast else { return }
        step = .start
    }

    /// Chooses `pace` in How fast?'s radio group, which the last button
    /// saves.
    public mutating func chooseHowFastPace(_ pace: Pace) {
        howFast?.choose(pace)
    }

    /// Ticks How fast?'s Put it first, or unticks it when `isFirst` is
    /// false, while it's offered, which the last button does.
    public mutating func putHowFastFirst(_ isFirst: Bool) {
        howFast?.putFirst(isFirst)
    }

    /// The page's last button, Open at Login, Not Now or Continue, on the
    /// last step: adds the deck picked or makes the user's own, saves the
    /// pace chosen, and puts the deck first when Put it first is ticked, as
    /// How fast?'s Start does; then answers whether Ficha opens at login and
    /// ends the page, naming the user's own deck for the Cards window to
    /// open on. Once Skip passed the first step, with nothing picked, it
    /// only answers and ends the page. When the engine can't, it records why,
    /// answers nothing and stays, for the button to try again, which adds or
    /// makes nothing twice.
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
        deckToOpenOn = made
        isOver = true
    }

    /// Show Me a Card, on Shall we begin?: will end the page with
    /// `startsReviewNow`, for the app to open the review panel on a review
    /// now, which brings the added deck's first new card (#597). Stub of the
    /// tests first: for now it does nothing.
    public mutating func showMeACard() {}

    /// Later, on Shall we begin?: will end the page as its last button did
    /// before Shall we begin? (#597). Stub of the tests first: for now it
    /// does nothing.
    public mutating func later() {}

    /// Preview…, on a tile of the first step: opens the sheet on `deck`, one
    /// of Ficha's decks the page offers, with no card chosen, picking and
    /// adding nothing.
    public mutating func previewFichaDeck(_ deck: FichaDeck) {
        guard step == .start, let file = fichaDecks.first(where: { $0.deck == deck }) else { return }
        preview = FichaDeckPreview(file)
    }

    /// Chooses the card at `index` in the Preview sheet's deck, which the
    /// sheet shows whole.
    public mutating func choosePreviewCard(_ index: Int) {
        preview?.choose(index)
    }

    /// Chooses the card an arrow key goes to in the Preview sheet's grid,
    /// its tiles laid out `tilesPerRow` a row, or its first card while none
    /// is chosen.
    public mutating func movePreviewChoice(_ move: CardsWindowState.TileMove, tilesPerRow: Int) {
        preview?.move(move, tilesPerRow: tilesPerRow)
    }

    /// The Preview sheet's Done: closes it, back on the first step, which it
    /// opened from, with the pick as it was.
    public mutating func closePreview() {
        preview = nil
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
                    throw EngineError.fichaDeckMissing(deck.name)
                }
                return try engine.howFast(adding: file, amongDecks: decks, activeHours: activeHours)
            case .ownDeck:
                guard case .name(let name)? = ownDeckEntry else { return nil }
                return try engine.howFast(aboutNewDeck: name, amongDecks: decks, activeHours: activeHours)
            case nil:
                return nil
            }
        } catch {
            failure = error
            return nil
        }
    }

    /// Adds the one of Ficha's decks picked, or makes the user's own deck
    /// with no card, whose whole name it returns; nil for one of Ficha's.
    private func addOrMakeThePick() throws(EngineError) -> String? {
        switch pick {
        case .fichaDeck(let deck):
            guard let file = fichaDecks.first(where: { $0.deck == deck }) else {
                throw EngineError.fichaDeckMissing(deck.name)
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
    /// Opens the Welcome page as `opening` shows it, on its first step, with
    /// Ficha's decks as the app read them from its bundle
    /// (`readFichaDeck(_:at:)`), as `WelcomePageState.offerFichaDecks(_:)`
    /// takes them, none while it hasn't read them yet, and `activeHours`,
    /// the app's, which How fast? counts with.
    public func openWelcomePage(
        _ opening: AppOpening, fichaDecks: [FichaDeck: Result<FichaDeckFile, EngineError>], activeHours: ActiveHours
    ) -> WelcomePageState {
        var page = WelcomePageState(engine: self, activeHours: activeHours, opening: opening)
        page.offerFichaDecks(fichaDecks)
        return page
    }
}
