import FichaCore
import Foundation

// The Welcome page's state (ADR 0035, ADR 0041, ADR 0044, #467): the page
// offers Ficha's decks, each with its emoji, name and description, or a deck
// of one's own, which asks for its name; then How fast?, for the deck
// picked; then whether Ficha opens at login, as `AppOpening` asks it. Its
// last button adds the deck picked through the import of Ficha's deck files
// (`Engine.addFichaDeck(_:)`), or makes the user's own deck with no card,
// saves the pace chosen as `ficha pace` does, and names the deck the Cards
// window opens on, the user's own.
//
// A stub for #467's tests first round: its operations do nothing, and it
// reads, offers and makes nothing, so the Welcome page's tests fail until
// the code round builds it, reusing How fast?'s paces and finish dates
// (`HowFast.swift`).

/// The Welcome page, as the app draws it (`App/WelcomePage.swift`): which
/// step it's on, what it offers and what the user picked, and, once its last
/// button ends it, the deck the Cards window opens on.
///
/// A stub for #467.
public struct WelcomePageState: Sendable {
    /// The page's steps, in their order.
    public enum Step: Sendable, Equatable {
        /// "What do you want to remember?": Ficha's decks, and Make my own
        /// deck.
        case start
        /// How fast?, for the deck picked.
        case howFast
        /// Whether Ficha opens at login, or only Continue when the page
        /// doesn't ask (`AppOpening.asks`).
        case openAtLogin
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
    /// in `FichaDeck`'s order, each with its emoji, name and description.
    public internal(set) var fichaDecks: [FichaDeckFile] = []
    /// What the user picked, or nil until they pick.
    public internal(set) var pick: Pick?
    /// What the name field of the user's own deck holds.
    public internal(set) var ownDeckName = ""
    /// How fast?, on its step, for the deck picked.
    public internal(set) var howFast: CardsWindowState.HowFast?
    /// Whether the page's last button ended it.
    public internal(set) var isOver = false
    /// The deck the Cards window opens on once the page ends, by its whole
    /// name: the user's own deck, once the page made it; nil otherwise.
    public internal(set) var deckToOpenOn: String?
    /// Why the last button couldn't add or make the deck, or nil.
    public internal(set) var failure: EngineError?

    /// Whether the page asks for the name of the user's own deck: once Make
    /// my own deck is picked.
    public var asksForOwnDeckName: Bool {
        false
    }

    /// What the name field of the user's own deck makes of its text, with
    /// the New Deck sheet's checks (`CardsWindowState.NewDeckEntry`): nil
    /// while the page doesn't ask for it.
    public var ownDeckEntry: CardsWindowState.NewDeckEntry? {
        nil
    }

    /// Whether Next is on, on the first step: once one of Ficha's decks is
    /// picked, or a name the checks take is typed for the user's own deck.
    public var canGoOn: Bool {
        false
    }

    /// Picks `deck`, one of Ficha's decks the page offers.
    public mutating func pickFichaDeck(_ deck: FichaDeck) {}

    /// Picks Make my own deck, which asks for its name.
    public mutating func pickOwnDeck() {}

    /// Takes what the name field of the user's own deck holds.
    public mutating func nameOwnDeck(_ text: String) {}

    /// Next: goes on to the next step, How fast? after the first, while
    /// it's on.
    public mutating func goOn() {}

    /// Back: goes back to the step before, keeping what was picked.
    public mutating func goBack() {}

    /// Chooses `pace` in How fast?'s radio group, which the last button
    /// saves.
    public mutating func chooseHowFastPace(_ pace: Pace) {}

    /// The page's last button, Open at Login, Not Now or Continue: answers
    /// whether Ficha opens at login, adds the deck picked or makes the user's
    /// own, saves the pace chosen and ends the page, or records why it
    /// couldn't.
    public mutating func answer(_ answer: AppOpening.Answer) {}
}

extension Engine {
    /// Opens the Welcome page as `opening` shows it, with Ficha's decks as
    /// the app read them from its bundle (`readFichaDeck(_:at:)`), and
    /// `activeHours`, the app's, which How fast? counts with.
    ///
    /// A stub for #467: it offers no deck.
    public func openWelcomePage(
        _ opening: AppOpening, fichaDecks: [FichaDeck: Result<FichaDeckFile, EngineError>], activeHours: ActiveHours
    ) -> WelcomePageState {
        WelcomePageState(engine: self, activeHours: activeHours, opening: opening)
    }
}
