import FichaCore
import Foundation

// The Cards window's two views (ADR 0060, ADR 0062): the Cards view, a
// deck's or a folder's cards, and the Statistics view, Statistics of what
// the sidebar chose. No switch in the toolbar turns between them: the
// button in the bar above a deck's or a folder's cards does, which reads
// Statistics in the Cards view, and Cards in the Statistics view, and ⌘1
// and ⌘2 do too (#698). With the Statistics view, the sidebar lists All
// Decks first, every card once, with a bar of its own whose button reads
// Cards, and not Ficha's decks the user hasn't added; a folder sums its
// decks, and a deck counts its own; the toolbar offers no search field and
// no New Card. Turning to it keeps the deck or the folder chosen, and
// chooses All Decks otherwise; turning back from All Decks returns to what
// was chosen before it. The menu bar's Cards… opens the window on the Cards
// view; it has no Statistics…. A deck's and a folder's menus hold
// Statistics…, which does what the bar's button does, and reads Cards…
// while the Statistics view shows that deck or folder. The bar's name is a
// path whose parts but the last lead up a level, to the folder and, in the
// Statistics view, to All Decks (#699). The card chosen in Statistics shows
// as the Cards view shows its own, with its actions, and a double click on
// its row, or Return, goes to it in the Cards view, in its deck (#688).

extension CardsWindowState {
    /// A view of the window, which the bar's button and ⌘1 and ⌘2 turn
    /// between.
    public enum WindowView: Sendable, Hashable, CaseIterable {
        /// A deck's or a folder's cards, as a grid, and the card chosen.
        case cards
        /// Statistics of what the sidebar chose: four numbers, the calendar,
        /// Hardest cards, Show All's list, and the card chosen.
        case statistics
    }

    /// What the window's toolbar holds, beyond the sidebar's button.
    public enum ToolbarItem: Sendable, Hashable {
        /// New Card, which opens the card form.
        case newCard
        /// The search field, which narrows the grid.
        case search
    }

    /// A card in a deck, which a double click on its row in Statistics shows
    /// in the Cards view.
    public struct CardToOpen: Sendable, Equatable {
        /// The deck, by its whole name, or `Deck.defaultName` for Default.
        public let deck: String
        public let cardID: Int64

        public init(deck: String, cardID: Int64) {
            self.deck = deck
            self.cardID = cardID
        }
    }

    /// What the toolbar holds in the view shown: New Card and the search
    /// field with the cards alone, and nothing in Statistics.
    public var toolbarItems: [ToolbarItem] {
        switch view {
        case .cards: [.newCard, .search]
        case .statistics: []
        }
    }

    /// The view the bar's button leads to, which it reads: Statistics, in
    /// green, in the Cards view, and Cards, in blue, in the Statistics view,
    /// in a deck's bar, a folder's and All Decks' (#698).
    public var barButton: WindowView {
        view == .cards ? .statistics : .cards
    }

    /// Whether the Statistics view shows All Decks' bar, its name and the
    /// Cards button alone: while the sidebar chose All Decks.
    public var showsAllDecksBar: Bool {
        view == .statistics && sidebarItem == .allDecks
    }

    /// The view the Statistics… item of the menus of `group`, a deck or a
    /// folder, leads to, which its words name: Cards… while the Statistics
    /// view shows that deck or folder, and Statistics… otherwise.
    public func viewLeadsTo(from group: CardGroup) -> WindowView {
        view == .statistics && sidebarItem == .cards(group) ? .cards : .statistics
    }

    /// Turns the view, as ⌘1 and ⌘2 do, to `view`, while nothing is
    /// edited: Statistics keeps the deck or the folder chosen, and chooses
    /// All Decks otherwise; Cards, from All Decks, chooses again what was
    /// chosen before it. The window reads again.
    public mutating func show(_ view: WindowView) {
        guard view != self.view, editing == nil else { return }
        self.view = view
        switch view {
        case .statistics:
            switch sidebarItem {
            case .cards(.deck)?, .cards(.folder)?:
                break
            default:
                chosenBeforeAllDecks = sidebarItem
                sidebarItem = .allDecks
            }
        case .cards:
            if sidebarItem == .allDecks {
                sidebarItem = chosenBeforeAllDecks
            }
        }
        // Description…'s field shows above the cards alone.
        describedDeckName = nil
        readAgain()
    }

    /// Opens the window on the Cards view, as the menu bar's Cards… asks,
    /// the window opening or already open.
    public mutating func openFromMenu() {
        show(.cards)
    }

    /// Presses the button of the bar shown, as `barButton` reads it: in a
    /// deck's or a folder's, as its menus' Statistics… does
    /// (`turnView(of:)`), and in All Decks', back to the Cards view.
    public mutating func pressBarButton() {
        switch sidebarItem {
        case .cards(let group)?: turnView(of: group)
        case .allDecks?: show(.cards)
        default: break
        }
    }

    /// Chooses the Statistics… item of the menus of `group`, a deck or a
    /// folder, or its bar's button: the sidebar chooses it, and the window
    /// turns to the Statistics view, or back to the Cards view while the
    /// Statistics view shows that deck or folder already.
    public mutating func turnView(of group: CardGroup) {
        guard viewLeadsTo(from: group) == .statistics else {
            show(.cards)
            return
        }
        choose(.cards(group))
        show(.statistics)
    }

    /// Chooses the card with the id `cardID` in Statistics, or none when
    /// it's nil, or when what's picked doesn't hold it, as a click on a row
    /// of Hardest cards or Show All's list does: the detail shows it as the
    /// Cards view shows its own, with its actions (#688).
    public mutating func chooseInStatistics(_ cardID: CardRow.ID?) {
        chosenInStatistics = cardID.flatMap { statistics.line(of: $0)?.id }
        readReviewLog()
    }

    /// Moves the choice in Hardest cards to the next card, `forward`, or the
    /// one before, as the arrow keys do there: to the first while none of
    /// them is chosen, and staying at either end.
    public mutating func moveChoiceInHardest(forward: Bool) {
        let hardest = statistics.hardest
        guard !hardest.isEmpty else { return }
        guard let chosen = chosenInStatistics, let place = hardest.firstIndex(where: { $0.id == chosen }) else {
            chooseInStatistics(hardest[0].id)
            return
        }
        let next = min(max(place + (forward ? 1 : -1), 0), hardest.count - 1)
        chooseInStatistics(hardest[next].id)
    }

    /// The card a double click on the row of the card with the id `cardID`
    /// in Statistics shows in the Cards view: in the deck picked, while the
    /// card is in it, and in its home deck in All Decks or a folder; nil
    /// while what's picked doesn't hold it.
    public func cardToOpen(_ cardID: CardRow.ID) -> CardToOpen? {
        guard let line = statistics.line(of: cardID) else { return nil }
        if case .deck(let deck) = statistics.picked, line.card.decks.contains(deck) {
            return CardToOpen(deck: deck, cardID: cardID)
        }
        return CardToOpen(deck: line.card.deck, cardID: cardID)
    }

    /// Goes to the card with the id `cardID` in the Cards view, as a double
    /// click on its row in Statistics, or Return on it, does: the window
    /// turns to the Cards view, the sidebar chooses the deck `cardToOpen(_:)` says,
    /// and the grid selects the card and scrolls to it.
    public mutating func openInCards(_ cardID: CardRow.ID) {
        guard let card = cardToOpen(cardID), editing == nil else { return }
        show(.cards)
        showCard(card.cardID, inDeck: card.deck)
    }

    /// Puts Statistics' calendar's ring on the day that starts at `day`, as
    /// a click on it does.
    public mutating func ringInStatistics(_ day: Date) {
        statistics.ring(day)
    }

    /// Puts Statistics' calendar's ring where the arrow keys start, unless
    /// it's on a day, as the calendar does when it takes the keyboard.
    public mutating func startStatisticsRing() {
        statistics.startRing()
    }

    /// Moves Statistics' calendar's ring, as an arrow key does there.
    public mutating func moveStatisticsRing(_ move: ReviewCalendar.Move) {
        statistics.moveRing(move)
    }

    /// Show All in Statistics, or its Back, when `shows` is false: the card
    /// chosen stays chosen.
    public mutating func showAllInStatistics(_ shows: Bool) {
        statistics.showAll(shows)
    }

    /// Steps Statistics' calendar a year forward, or back when `forward` is
    /// false, as its buttons do, while that one is on.
    public mutating func stepStatisticsYear(forward: Bool) {
        statistics.stepYear(forward: forward)
    }

    /// Reads Statistics of what the sidebar chose, while the Statistics view
    /// shows, with the window's own read, and lets go of the card chosen there
    /// once what's picked no longer holds it.
    mutating func readStatistics() {
        guard view == .statistics else {
            chosenInStatistics = nil
            return
        }
        switch sidebarItem {
        case .cards(.deck(let deck))?: statistics.pick(.deck(deck))
        case .cards(.folder(let folder))?: statistics.pick(.folder(folder))
        default: statistics.pick(.allDecks)
        }
        if let chosen = chosenInStatistics, statistics.line(of: chosen) == nil {
            chosenInStatistics = nil
        }
    }
}

