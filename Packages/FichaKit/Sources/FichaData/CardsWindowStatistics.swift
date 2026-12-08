import FichaCore
import Foundation

// The Cards window's two views (ADR 0060): a switch in its toolbar, Cards or
// Statistics, ⌘1 and ⌘2, shows a deck's or a folder's cards, or Statistics of
// what the sidebar chose (#689). With Statistics on, the sidebar lists All
// Decks first, every card once, and not Ficha's decks the user hasn't added;
// a folder sums its decks, and a deck counts its own; the toolbar offers no
// search field and no New Card. Turning it on keeps the deck or the folder
// chosen, and chooses All Decks otherwise; turning back from All Decks
// returns to what was chosen before it. The menu's Statistics… opens the
// window on Statistics and All Decks, and its Cards… on the cards. A deck's
// bar and a folder's hold a Statistics button, and their menus Statistics…,
// which turn the switch to Statistics on that deck or folder, and back to
// Cards when it's on (#690). The card chosen in Statistics shows as the Cards
// view shows its own, with its actions, and a double click on its row, or
// Return, goes to it in the Cards view, in its deck (#688).

extension CardsWindowState {
    /// A view of the window, as the switch in its toolbar shows it.
    public enum WindowView: Sendable, Hashable, CaseIterable {
        /// A deck's or a folder's cards, as a grid, and the card chosen.
        case cards
        /// Statistics of what the sidebar chose: four numbers, the calendar,
        /// Hardest cards, Show All's list, and the card chosen.
        case statistics
    }

    /// What the window's toolbar holds, beyond the sidebar's button.
    public enum ToolbarItem: Sendable, Hashable {
        /// The switch, Cards or Statistics.
        case viewSwitch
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

    /// What the toolbar holds in the view the switch shows: the switch, and,
    /// with the cards alone, New Card and the search field.
    public var toolbarItems: [ToolbarItem] {
        switch view {
        case .cards: [.viewSwitch, .newCard, .search]
        case .statistics: [.viewSwitch]
        }
    }

    /// Whether the Statistics button in the bar above a deck's or a folder's
    /// cards shows on: while the switch is on Statistics.
    public var isStatisticsButtonOn: Bool {
        view == .statistics
    }

    /// Turns the switch to `view`, as a click on it, ⌘1 or ⌘2 do, while
    /// nothing is edited: Statistics keeps the deck or the folder chosen, and
    /// chooses All Decks otherwise; Cards, from All Decks, chooses again
    /// what was chosen before it. The window reads again.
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

    /// Opens the window on `view`, as the menu bar's Cards… and Statistics…
    /// ask, the window opening or already open: Statistics on All Decks and
    /// this year, and the cards as the switch turns back to them.
    public mutating func openFromMenu(_ view: WindowView) {
        show(view)
        guard view == .statistics, self.view == .statistics else { return }
        choose(.allDecks)
        statistics.showThisYear()
    }

    /// Chooses Statistics in the bar above the cards of `group`, a deck or a
    /// folder, or Statistics… in its menu: the sidebar chooses it, and the
    /// switch turns to Statistics, or back to Cards while it's on Statistics
    /// of that deck or folder already.
    public mutating func chooseStatistics(of group: CardGroup) {
        if view == .statistics, sidebarItem == .cards(group) {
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
    /// click on its row in Statistics, or Return on it, does: the switch
    /// turns to Cards, the sidebar chooses the deck `cardToOpen(_:)` says,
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

    /// Reads Statistics of what the sidebar chose, while the switch is on
    /// it, with the window's own read, and lets go of the card chosen there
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

// Stubs for #698's and #699's tests first, which the code replaces.
extension CardsWindowState {
    /// A part of the path the bar's name shows (#699).
    public enum BarPathPart: Sendable, Hashable {
        case allDecks
        case folder(String)
        case deck(String)
    }

    /// A part of the bar's path, and the row it chooses, or nil for none.
    public struct BarPathStep: Sendable, Hashable {
        public let part: BarPathPart
        public let leadsTo: SidebarItem?

        public init(part: BarPathPart, leadsTo: SidebarItem?) {
            self.part = part
            self.leadsTo = leadsTo
        }
    }

    public var barButton: WindowView { .statistics }
    public var showsAllDecksBar: Bool { false }
    public func viewLeadsTo(from group: CardGroup) -> WindowView { .statistics }
    public mutating func pressBarButton() {}
    public mutating func openFromMenu() {}
    public var barPath: [BarPathStep] { [] }
    public mutating func chooseInBar(_ item: SidebarItem) {}
}
