import FichaData
import SwiftUI

/// New Deck…, in the menu of the sidebar's Your Decks title: it asks for a
/// new deck's name, in the New Deck sheet, and Create makes the deck, as the
/// sidebar's New Deck… button (`SidebarFoot`) and ⇧⌘N do.
struct NewDeckItem: View {
    @Binding var state: CardsWindowState

    var body: some View {
        Button {
            state.askToMakeDeck()
        } label: {
            Text(
                "New Deck…",
                comment: """
                    An item of the menu of the Your Decks title in the Cards window's sidebar: it asks for a new \
                    deck's name, and Create makes the deck.
                    """)
        }
    }
}

/// New Folder…, in the menu of the sidebar's Your Decks title: it asks for a
/// new folder's name and its first deck's, in the New Folder sheet, and OK
/// makes the deck in the folder, as the sidebar's New Folder… button does
/// (ADR 0052).
struct NewFolderItem: View {
    @Binding var state: CardsWindowState

    var body: some View {
        Button {
            state.askToMakeFolder()
        } label: {
            Text(
                "New Folder…",
                comment: """
                    An item of the menu of the Your Decks title in the Cards window's sidebar: it asks for a new \
                    folder's name and its first deck's, and OK makes the deck in the folder.
                    """)
        }
    }
}

/// The foot of the Cards window's sidebar, always in sight below its
/// sections, whatever they list, no deck too: the New Deck… and New Folder…
/// buttons side by side, a plus and its name, as at the foot of Finder's and
/// Mail's sidebars (#606), and a folder with a plus, as Finder draws New
/// Folder, its name in its help (ADR 0052); and under them a row Open Deck…,
/// with ⌘O shown as a menu item shows its shortcut (#660). They do what New
/// Deck…, New Folder… and Open Deck… in the Your Decks title's menu do, ⇧⌘N
/// presses New Deck…, as it does Finder's New Folder, since a deck is what
/// Lucas makes most, and ⌘O is the window's own (`OpenDeck.swift`).
struct SidebarFoot: View {
    @Binding var state: CardsWindowState

    var body: some View {
        // A line above it and the bar's material behind it, so the decks
        // the list scrolls under it don't show through.
        VStack(spacing: 0) {
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    button
                    folderButton
                }
                openDeckButton
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(.bar)
    }

    /// Open Deck…, a row under New Deck…, with ⌘O at its trailing side, as a
    /// menu item shows its shortcut: the window's hidden button presses it.
    private var openDeckButton: some View {
        Button {
            state.askToOpenDeck()
        } label: {
            HStack(spacing: 8) {
                Label {
                    OpenDeckItem.title
                } icon: {
                    Image(systemName: "square.and.arrow.down")
                }
                Spacer(minLength: 8)
                Text(
                    "⌘O",
                    comment: """
                        Open Deck…'s shortcut, shown as a menu item shows it, at the trailing side of its row at the \
                        foot of the Cards window's sidebar.
                        """
                )
                .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
    }

    private var folderButton: some View {
        Button {
            state.askToMakeFolder()
        } label: {
            Image(systemName: "folder.badge.plus")
                .accessibilityLabel(Self.newFolder)
        }
        .buttonStyle(.borderless)
        .help(Self.newFolder)
    }

    /// New Folder…'s name, which its help and VoiceOver say.
    private static var newFolder: Text {
        Text(
            "New Folder…",
            comment: """
                A button at the foot of the Cards window's sidebar, beside New Deck…, a folder with a plus: it asks \
                for a new folder's name and its first deck's, and OK makes the deck in the folder.
                """)
    }

    private var button: some View {
        Button {
            state.askToMakeDeck()
        } label: {
            Label {
                Text(
                    "New Deck…",
                    comment: """
                        A button at the foot of the Cards window's sidebar, always in sight, on ⇧⌘N: it asks for a \
                        new deck's name, and Create makes the deck.
                        """)
            } icon: {
                Image(systemName: "plus")
            }
        }
        .buttonStyle(.borderless)
        .keyboardShortcut("n", modifiers: [.command, .shift])
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Open Deck…, beside New Deck… in the menu of the sidebar's Your Decks
/// title, on ⌘O, beside New Card while the user has no cards, and a row at
/// the sidebar's foot (`SidebarFoot`, #660): it opens an open panel for a
/// deck's `.ficha`, and the deck it holds comes in after How fast? (ADR 0044,
/// `CardsWindowOpenDeck.swift`).
struct OpenDeckItem: View {
    @Binding var state: CardsWindowState

    var body: some View {
        Button {
            state.askToOpenDeck()
        } label: {
            Self.title
        }
    }

    /// Its title, the same wherever it shows.
    static var title: Text {
        Text(
            "Open Deck…",
            comment: """
                An item of the menu of the Your Decks title in the Cards window's sidebar, on ⌘O, a row at the \
                sidebar's foot, and a button of the window while the user has no cards: it opens an open panel for \
                a deck's .ficha file, and asks how fast new cards come before the deck comes in.
                """)
    }
}

/// The items of the menu of the sidebar's Your Decks title, as the state
/// lists them (`CardsWindowState.yourDecksTitleMenu`): New Deck…, New
/// Folder… and Open Deck…, which act on no deck, so no deck's menu holds
/// them.
struct YourDecksTitleMenuItems: View {
    @Binding var state: CardsWindowState

    var body: some View {
        ForEach(CardsWindowState.yourDecksTitleMenu, id: \.self) { item in
            switch item {
            case .newDeck: NewDeckItem(state: $state)
            case .newFolder: NewFolderItem(state: $state)
            case .openDeck: OpenDeckItem(state: $state)
            }
        }
    }
}

/// The items of a deck's menu, the same in the context menu of its row in
/// the sidebar's Your Decks section and in the Actions menu above the grid
/// while the sidebar chose it, as the state lists them (`DeckMenu.items`):
/// only what acts on that deck (#606). Set Aside, ticked while the deck is
/// set aside (ADR 0024), as `DeckBar`'s Set Aside button, or Put Back, does
/// (#665); Rename…, which opens the rename sheet on the deck's
/// whole name; Move to Folder ▸, with None and the folders Your Decks lists,
/// the deck's ticked (ADR 0052); Color, with None and Finder's seven colors,
/// each
/// with a swatch, the deck's own ticked; Emoji…, which opens the emoji sheet;
/// Description…, which edits the deck's description in place above its cards
/// (`DeckBar`); Import Cards…, which opens Import Cards…'s sheet on the deck
/// (`ImportCardsSheet.swift`, #674); Share Deck…, off while the deck holds no
/// card, which opens macOS's Share menu on its `.ficha` (`ShareDeck.swift`);
/// Statistics…, which does what `DeckBar`'s button does, showing the
/// Statistics view on the deck, and reads Cards… while that view shows it,
/// leading back to the Cards view (ADR 0060, ADR 0062); and
/// Delete…, which asks first. Default's has no Rename…, Move to Folder ▸ or
/// Delete…. Dividers part Set Aside, the deck's name and looks, Import
/// Cards…, Share Deck… and Statistics…, and Delete…. Each calls the state,
/// which reads the decks as they are when Lucas chooses it.
struct DeckMenuItems: View {
    let menu: CardsWindowState.DeckMenu
    @Binding var state: CardsWindowState

    var body: some View {
        ForEach(Array(menu.items.enumerated()), id: \.element) { index, item in
            if index > 0, menu.items[index - 1].group != item.group {
                Divider()
            }
            control(for: item)
        }
    }

    /// The item `item` of the menu.
    @ViewBuilder
    private func control(for item: CardsWindowState.DeckMenuItem) -> some View {
        switch item {
        case .setAside:
            Toggle(
                isOn: Binding(
                    get: { menu.isSetAsideTicked }, set: { _ in state.chooseSetAside(onDeck: menu.deck.name) })
            ) {
                Text(
                    "Set Aside",
                    comment: """
                        An item of a deck's menu in the Cards window, on its row in the sidebar or in the Actions menu \
                        above the grid, ticked while the deck is set aside: its cards are out of Lucas's reviews for \
                        now.
                        """)
            }
        case .rename:
            Button {
                state.askToRenameDeck(menu.deck.name)
            } label: {
                Text(
                    "Rename…",
                    comment: """
                        An item of a deck's menu in the Cards window, on its row in the sidebar or in the Actions menu \
                        above the grid: it asks for the deck's whole name, which can put it in a folder too.
                        """)
            }
        case .moveToFolder:
            Menu {
                ForEach(menu.folderItems, id: \.folder) { item in
                    if let folder = item.folder {
                        Toggle(isOn: movesToFolder(item)) {
                            Label {
                                Text(verbatim: folder)
                            } icon: {
                                Image(systemName: CardGroup.folder(folder).symbol)
                            }
                        }
                    } else {
                        Toggle(isOn: movesToFolder(item)) {
                            Text(
                                "None",
                                comment: """
                                    The first item of the Move to Folder submenu of a deck's menu in the Cards window: \
                                    it takes the deck out of its folder, ticked while it's in none.
                                    """)
                        }
                        if menu.folderItems.count > 1 {
                            Divider()
                        }
                    }
                }
            } label: {
                Text(
                    "Move to Folder",
                    comment: """
                        A submenu of a deck's menu in the Cards window, on its row in the sidebar or in the Actions \
                        menu above the grid: None and the user's folders, the deck's ticked, to move it to another.
                        """)
            }
        case .color:
            Menu {
                ForEach(menu.colorItems, id: \.color) { item in
                    Toggle(isOn: ticked(item)) {
                        ColorItemLabel(color: item.color)
                    }
                }
            } label: {
                Text(
                    "Color",
                    comment: """
                        A submenu of a deck's menu in the Cards window, on its row in the sidebar or in the Actions \
                        menu above the grid: the deck's own color, which no other deck shows.
                        """)
            }
        case .emoji:
            Button {
                state.askForEmoji(onDeck: menu.deck.name)
            } label: {
                Text(
                    "Emoji…",
                    comment: """
                        An item of a deck's menu in the Cards window, on its row in the sidebar or in the Actions menu \
                        above the grid: it asks for the deck's emoji.
                        """)
            }
        case .description:
            Button {
                state.askForDescription(onDeck: menu.deck.name)
            } label: {
                Text(
                    "Description…",
                    comment: """
                        An item of a deck's menu in the Cards window, on its row in the sidebar or in the Actions menu \
                        above the grid: it edits the deck's description, one or two lines on what it holds, in place \
                        above its cards.
                        """)
            }
        case .importCards:
            ImportCardsItem(deck: menu.deck.name, state: $state)
        case .shareDeck:
            Button {
                _ = state.shareDeck(menu.deck.name)
            } label: {
                Text(
                    "Share Deck…",
                    comment: """
                        An item of a deck's menu in the Cards window, on its row in the sidebar or in the Actions menu \
                        above the grid: it opens macOS's Share menu with the deck's .ficha file, which ends in Save to \
                        File….
                        """)
            }
            .disabled(!menu.canShare)
        case .statistics:
            ViewItem(group: .deck(menu.deck.name), state: $state)
        case .delete:
            Button {
                state.askToDeleteDeck(menu.deck.name)
            } label: {
                Text(
                    "Delete…",
                    comment: """
                        An item of a deck's menu in the Cards window, on its row in the sidebar or in the Actions menu \
                        above the grid: it asks whether to delete the deck, with its cards in no other deck.
                        """)
            }
        }
    }

    /// Whether the Color submenu's item `item` is ticked, and choosing it
    /// gives the deck its color.
    private func ticked(_ item: CardsWindowState.ColorItem) -> Binding<Bool> {
        Binding(get: { item.isTicked }, set: { _ in state.chooseColor(item.color, onDeck: menu.deck.name) })
    }

    /// Whether the Move to Folder submenu's `item` is ticked, as the state
    /// says, and choosing it moves the deck into its folder, or out of any
    /// for None.
    private func movesToFolder(_ item: CardsWindowState.FolderItem) -> Binding<Bool> {
        Binding(get: { item.isTicked }, set: { _ in _ = state.moveDeck(menu.deck.name, toFolder: item.folder) })
    }
}

/// Import Cards… (#674): in a deck's menu, and beside New Card in the place
/// of a deck with no cards, it opens Import Cards…'s sheet on the deck
/// (`ImportCardsSheet.swift`).
struct ImportCardsItem: View {
    /// The deck, by its whole name, or Default by `Deck.defaultName`.
    let deck: String
    @Binding var state: CardsWindowState

    var body: some View {
        Button {
            state.askToImportCards(intoDeck: deck)
        } label: {
            Text(
                "Import Cards…",
                comment: """
                    An item of a deck's menu in the Cards window, on its row in the sidebar or in the Actions menu \
                    above the grid, and a button beside New Card while the deck has no cards: it opens a sheet that \
                    brings cards into the deck from a CSV, TSV or text file, or from pasted text.
                    """)
        }
    }
}

extension CardsWindowState.DeckMenuItem {
    /// The group of a deck's menu the item is in, which dividers part: Set
    /// Aside; Rename…, Move to Folder ▸ and the deck's looks; Import Cards…,
    /// Share Deck… and Statistics…; Delete….
    fileprivate var group: Int {
        switch self {
        case .setAside: 0
        case .rename, .moveToFolder, .color, .emoji, .description: 1
        case .importCards, .shareDeck, .statistics: 2
        case .delete: 3
        }
    }
}

/// The bar above the grid while the sidebar chose a deck, Default too: the
/// deck's whole name, after its emoji and its symbol in its color, and under it
/// where the deck stands, as the state says it (`DeckMenu.standing`): "In your
/// reviews", after a green dot, or "Set aside", in gray (#665), and after it,
/// small, when its next card comes, as the state says it
/// (`chosenDeckNextCard`): "Next card due now", "Next card today", "Next card
/// today at 3:00 PM", "Next card on Thu, Dec 24", with the year when it isn't
/// this one's, or "New cards wait their turn" (#691, ADR 0059). The name is
/// a path that leads up a level, to the deck's folder and, in the Statistics
/// view, to All Decks (`BarPathName`, #699). Beside them, three buttons (#690,
/// ADR 0060, ADR 0062): Statistics, green, which shows the Statistics view of
/// the deck, and in that view, in its place, Cards, blue, which leads back to
/// the Cards view (`StatisticsBarButton`); Set Aside, red, which does what the
/// deck's menu's Set Aside does, and, while the deck is set aside, is Put Back,
/// prominent and blue; and the Actions menu, gray, which holds the deck's menu,
/// as its row's context menu in the sidebar does. The bar stays above the
/// deck's Statistics, as above its cards, and where its name and the buttons
/// don't fit side by side, as at a large size, the buttons go under the name.
/// Under them, the deck's description, as the state says it, or the field
/// Description… opens in its place (ADR 0044), and, while the deck is set
/// aside, a line that says Ficha doesn't show its cards and keeps their
/// progress, with cards or none. Share Deck…'s Share menu opens from the
/// Actions menu. It's the keyboard's way to that menu and to the buttons: the
/// arrow keys choose the deck in the sidebar, Tab goes on to the name's links,
/// to Statistics, or Cards, to Set Aside, or Put Back, and to the Actions menu while Keyboard navigation is on
/// in System Settings, and Space presses a button or opens the menu.
struct DeckBar: View {
    let menu: CardsWindowState.DeckMenu
    @Binding var state: CardsWindowState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Side by side while the name and its lines fit whole beside the
            // buttons, and the buttons under them otherwise.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    title
                    Spacer()
                    buttons
                }
                VStack(alignment: .leading, spacing: 6) {
                    title
                    HStack(spacing: 8) {
                        buttons
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            if let deck = state.describedDeck, deck.name == menu.deck.name {
                DescriptionField(deck: deck, state: $state)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            } else if let description = state.chosenDeckDescription {
                TextAsItReads(description)
                    .scaledFont(.callout)
                    // As the description of one of Ficha's decks: no limit
                    // made the window taller than its frame.
                    .lineLimit(4)
                    .textSelection(.enabled)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }
            if menu.standing == .setAside {
                Label {
                    Text(
                        "Set aside. Ficha doesn't show these cards. Their progress is kept.",
                        comment: """
                            A line above a deck's cards in the Cards window, while the deck is set aside: its cards \
                            are out of the user's reviews, and keep their progress until the user puts the deck back.
                            """)
                } icon: {
                    Image(systemName: "eye.slash")
                }
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
            Divider()
        }
        .background(.bar)
    }

    /// The deck's name, a path that leads up, after its emoji and its
    /// symbol, and under it where it stands and when its next card comes.
    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            BarPathName(state: $state, emoji: menu.deck.shownEmoji) {
                menu.deck.symbol
            }
            standingAndNextCard
                .scaledFont(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Statistics, or Cards, Set Aside or Put Back, and the Actions menu, at
    /// the app's size.
    @ViewBuilder
    private var buttons: some View {
        StatisticsBarButton(state: $state)
        setAsideButton
        Menu {
            DeckMenuItems(menu: menu, state: $state)
        } label: {
            Text(
                "Actions",
                comment: """
                    A menu button of the Cards window, above the grid while the sidebar chose a deck or a folder: \
                    its menu, as on its row in the sidebar.
                    """
            )
            .scaledFont(.body)
        }
        .fixedSize()
        // Share Deck…'s Share menu opens from the Actions menu.
        .sharingDecks($state)
    }

    /// Where the deck stands, under its name, and after it, while the state
    /// says when its next card comes, the line that says it: on one line
    /// while both fit the bar's width, and otherwise the line under where the
    /// deck stands, so neither is cut.
    @ViewBuilder
    private var standingAndNextCard: some View {
        if let next = state.chosenDeckNextCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    standing
                    // A dot between where the deck stands and its next card,
                    // decoration, since VoiceOver reads them apart.
                    Circle()
                        .fill(.secondary)
                        .scaledFrame(width: 3, height: 3)
                        .accessibilityHidden(true)
                    Text(next.words)
                }
                VStack(alignment: .leading, spacing: 2) {
                    standing
                    Text(next.words)
                }
            }
        } else {
            standing
        }
    }

    /// Where the deck stands, under its name: "In your reviews", after a
    /// green dot, which is decoration, since the words say it, or "Set
    /// aside", in gray.
    @ViewBuilder
    private var standing: some View {
        switch menu.standing {
        case .inReviews:
            HStack(spacing: 4) {
                Circle()
                    .fill(.green)
                    .scaledFrame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(
                    "In your reviews",
                    comment: """
                        Under a deck's name above its cards in the Cards window, after a green dot: the deck's cards \
                        show up in the user's reviews.
                        """)
            }
        case .setAside:
            Text(
                "Set aside",
                comment: """
                    Under a deck's name above its cards in the Cards window, in gray: the user set the deck aside, \
                    out of their reviews until they put it back.
                    """)
        }
    }

    /// Set Aside, tinted red, beside the Actions menu, which does what the
    /// deck's menu's Set Aside does, through the same call, so the menu stays
    /// ticked in step; while the deck is set aside, Put Back, prominent and
    /// blue. Red is Lucas's own, though setting a deck aside deletes nothing
    /// (ADR 0060).
    @ViewBuilder
    private var setAsideButton: some View {
        switch menu.standing {
        case .inReviews:
            Button {
                state.chooseSetAside(onDeck: menu.deck.name)
            } label: {
                Text(
                    "Set Aside",
                    comment: """
                        A button beside the Actions menu above a deck's cards in the Cards window, as the deck's \
                        menu's Set Aside: it takes the deck's cards out of the user's reviews, keeping their progress.
                        """)
            }
            .buttonStyle(TintedBarButtonStyle(color: .red))
            .fixedSize()
        case .setAside:
            Button {
                state.chooseSetAside(onDeck: menu.deck.name)
            } label: {
                Text(
                    "Put Back",
                    comment: """
                        A button beside the Actions menu above a deck's cards in the Cards window, while the deck is \
                        set aside: it puts the deck's cards back in the user's reviews.
                        """
                )
                .scaledFont(.body)
            }
            .buttonStyle(.borderedProminent)
            .fixedSize()
        }
    }
}

/// The button that leads between the Cards window's two views, in the bar
/// above a deck's or a folder's cards, before its other buttons, and alone in
/// All Decks' bar (#690, #698, ADR 0060, ADR 0062), as the state reads it
/// (`CardsWindowState.barButton`): in the Cards view, Statistics, green
/// (`TintedBarButtonStyle`), which shows the Statistics view of the deck or
/// the folder; in the Statistics view, in the same place, Cards, tinted with
/// the system's blue, never filled, so it reads apart from Put Back,
/// prominent and blue, beside it, which leads back to the Cards view of the
/// deck or the folder chosen, or, from All Decks, of what was chosen before
/// it (`CardsWindowState.pressBarButton()`). Its tooltip names its key, ⌘2
/// or ⌘1, and VoiceOver names it by what it reads.
struct StatisticsBarButton: View {
    @Binding var state: CardsWindowState

    var body: some View {
        switch state.barButton {
        case .statistics:
            Button {
                state.pressBarButton()
            } label: {
                Text(
                    "Statistics",
                    comment: """
                        A button above a deck's or a folder's cards in the Cards window, tinted green: it shows \
                        Statistics of that deck or folder.
                        """)
            }
            .buttonStyle(TintedBarButtonStyle(color: .green))
            .fixedSize()
            .help(
                Text(
                    "Statistics (⌘2)",
                    comment: "The tooltip of the Statistics button above a deck's or a folder's cards, with its key."))
        case .cards:
            Button {
                state.pressBarButton()
            } label: {
                Text(
                    "Cards",
                    comment: """
                        A button above a deck's, a folder's or All Decks' Statistics in the Cards window, tinted \
                        blue, where Statistics is above their cards: it leads back to the cards.
                        """)
            }
            .buttonStyle(TintedBarButtonStyle(color: .blue))
            .fixedSize()
            .help(
                Text(
                    "Cards (⌘1)",
                    comment: "The tooltip of the Cards button above Statistics in the Cards window, with its key."))
        }
    }
}

/// The Statistics… item of a deck's or a folder's menu, on its row in the
/// sidebar and in the Actions menu above the grid, which does what the
/// bar's button does: Statistics…, which shows the Statistics view of the
/// deck or the folder `group`, and Cards…, which leads back to the Cards
/// view, while the Statistics view shows it (`viewLeadsTo(from:)`, #698).
struct ViewItem: View {
    let group: CardGroup
    @Binding var state: CardsWindowState

    var body: some View {
        Button {
            state.turnView(of: group)
        } label: {
            switch state.viewLeadsTo(from: group) {
            case .statistics:
                Text(
                    "Statistics…",
                    comment: """
                        An item of a deck's or a folder's menu in the Cards window, on its row in the sidebar or in \
                        the Actions menu above the grid: it shows Statistics of that deck or folder, as the \
                        Statistics button above its cards does.
                        """)
            case .cards:
                Text(
                    "Cards…",
                    comment: """
                        An item of a deck's or a folder's menu in the Cards window, in place of Statistics… while \
                        the window shows that deck's or folder's Statistics: it leads back to its cards, as the \
                        Cards button above its Statistics does.
                        """)
            }
        }
    }
}

/// The name in the bar above a deck's or a folder's cards, or in All Decks'
/// bar, after `icon` and `emoji`, when there's one, as a path whose parts but
/// the last are links, as the state gives it (`CardsWindowState.barPath`,
/// #699, ADR 0062): "All Decks › Ciencias › Naturales" in the Statistics
/// view, "Ciencias › Naturales" in the Cards view. A link, in the accent
/// color, chooses its row in the sidebar, as the state says, keeping the
/// view; it always shows whole, and the last part, as the name was before,
/// cuts in its middle, with the whole path in its tooltip. Each link is a
/// button: Tab reaches it while Keyboard navigation is on in System Settings,
/// Space presses it, and VoiceOver names it by where it leads, "Show
/// Ciencias". Built in the bar's own SwiftUI, not `NSPathControl`, which
/// Apple's guidelines give for a file's path (provisional).
struct BarPathName<Icon: View>: View {
    @Binding var state: CardsWindowState
    /// The deck's emoji, before the path, or nil for none.
    let emoji: String?
    let icon: Icon

    init(state: Binding<CardsWindowState>, emoji: String? = nil, @ViewBuilder icon: () -> Icon) {
        _state = state
        self.emoji = emoji
        self.icon = icon()
    }

    var body: some View {
        let steps = state.barPath
        let whole = steps.map(\.part.name).joined(separator: " › ")
        Label {
            HStack(spacing: 0) {
                if let emoji {
                    Text(verbatim: "\(emoji) ")
                        .fixedSize()
                }
                ForEach(steps, id: \.self) { step in
                    if let row = step.leadsTo {
                        Button {
                            state.chooseInBar(row)
                        } label: {
                            Text(verbatim: step.part.name)
                        }
                        .buttonStyle(.link)
                        .fixedSize()
                        .accessibilityLabel(
                            Text(
                                "Show \(step.part.name)",
                                comment: """
                                    What VoiceOver says of a link in the name above a deck's or a folder's cards, or \
                                    their Statistics, which leads up a level: “Show Ciencias”, “Show All Decks”.
                                    """))
                        // A separator between the parts, as text.
                        Text(verbatim: " › ")
                            .fixedSize()
                            .accessibilityHidden(true)
                    } else {
                        Text(verbatim: step.part.name)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
        } icon: {
            icon
        }
        // Its whole name, which a narrow pane may cut short.
        .help(Text(verbatim: emoji.map { "\($0) \(whole)" } ?? whole))
    }
}

extension CardsWindowState.BarPathPart {
    /// What the part says in the bar's path: All Decks, a folder's name, a
    /// deck's name past its folder, or Default's name as the app shows it.
    var name: String {
        switch self {
        case .allDecks:
            String(
                localized: "All Decks",
                comment: """
                    The first part of the name above a deck's or a folder's Statistics in the Cards window, a link \
                    to the numbers of every card, and All Decks' own name above its Statistics.
                    """)
        case .folder(let folder):
            folder
        case .deck(let deck):
            deck == Deck.defaultName ? Deck.shownName(deck) : Deck.titleInFolder(of: deck)
        }
    }
}

/// All Decks' bar, above its Statistics (#698, ADR 0062): its name, after
/// its symbol, and the Cards button alone, which leads back to the Cards view
/// of what was chosen before All Decks, or of nothing. Without it, All Decks
/// would have no way out but ⌘1.
struct AllDecksBar: View {
    @Binding var state: CardsWindowState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                BarPathName(state: $state) {
                    Image(systemName: "square.stack")
                }
                Spacer()
                StatisticsBarButton(state: $state)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            Divider()
        }
        .background(.bar)
    }
}

/// A button of the bar above a deck's or a folder's cards in its color
/// (ADR 0060), Lucas's own: its words in the color on a faint wash of it, at
/// the app's size, in light and dark alike and whether the window is in
/// front or not, which the system's tinted bordered buttons don't keep on
/// macOS. Pressed, it darkens.
struct TintedBarButtonStyle: ButtonStyle {
    let color: Color
    @Environment(\.appSize) private var appSize
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let corner = CGFloat(appSize.scaled(6))
        configuration.label
            .scaledFont(.body)
            .foregroundStyle(color)
            .padding(.horizontal, CGFloat(appSize.scaled(8)))
            .padding(.vertical, CGFloat(appSize.scaled(3)))
            .background(color.opacity(0.15), in: .rect(cornerRadius: corner))
            .overlay {
                if configuration.isPressed {
                    RoundedRectangle(cornerRadius: corner).fill(.black.opacity(0.15))
                }
            }
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(.rect(cornerRadius: corner))
    }
}

/// The field Description… opens in place of a deck's description, above its
/// cards, as the desktop mock draws it: one or two lines, starting with the
/// deck's own description, with Cancel, on Escape, and Done, on Return, which
/// gives the deck what the field holds, trimmed, or none when it's blank. A
/// description longer than `Deck.longestDescription` keeps Done off, and the
/// field says why under it. `CardsWindowState` decides what Done takes.
private struct DescriptionField: View {
    let deck: Deck
    @Binding var state: CardsWindowState
    @State private var text: String
    @FocusState private var isFocused: Bool

    init(deck: Deck, state: Binding<CardsWindowState>) {
        self.deck = deck
        _state = state
        _text = State(initialValue: deck.description ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField(
                String(
                    localized: "Description",
                    comment: """
                        The field Description… opens above a deck's cards in the Cards window: its label, and what \
                        it shows while it's empty.
                        """),
                text: $text, axis: .vertical
            )
            .lineLimit(2...4)
            .textFieldStyle(.roundedBorder)
            .alignedAsItReads(text)
            .focused($isFocused)
            .onSubmit(submit)
            if let refusal {
                Text(refusal.localizedDescription)
                    .scaledFont(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel") {
                    state.cancelDescription()
                }
                .keyboardShortcut(.cancelAction)
                Button {
                    submit()
                } label: {
                    Text(
                        "Done",
                        comment: """
                            The button under the field of a deck's description in the Cards window, which gives the \
                            deck what the field holds.
                            """)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(refusal != nil)
            }
        }
        .onAppear {
            isFocused = true
        }
    }

    /// Why Done refuses what the field holds, while it does.
    private var refusal: EngineError? {
        state.descriptionRefusal(text)
    }

    /// Gives the deck what the field holds, unless Done refuses it.
    private func submit() {
        guard refusal == nil else { return }
        state.chooseDescription(text)
    }
}

extension DeckNextCard {
    /// When a deck's next card comes, in words, as the bar above its cards
    /// says it, small, after where the deck stands (#691): each line one
    /// string, with its time or day put in, a day as a card's detail writes
    /// it, "Back on Thu, Dec 24" (`CardRow.Wording.Back.dayFormat`).
    fileprivate var words: LocalizedStringResource {
        switch self {
        case .dueNow:
            LocalizedStringResource(
                "Next card due now",
                comment: """
                    Above a deck's cards in the Cards window, small, after “In your reviews”: one of the deck's \
                    cards is due, as the orange dot on its tile says.
                    """)
        case .newCardToday:
            LocalizedStringResource(
                "Next card today",
                comment: """
                    Above a deck's cards in the Cards window, small, after “In your reviews”: new cards come from \
                    this deck now, and today still brings one of them. Today is Ficha's day, which runs until 4:00 \
                    the next morning, or the hour the user set.
                    """)
        case .today(let time):
            LocalizedStringResource(
                "Next card today at \(time.formatted(date: .omitted, time: .shortened))",
                comment: """
                    Above a deck's cards in the Cards window, small, after “In your reviews”: the soonest of the \
                    deck's cards the user met is due later today, at this time, like “Next card today at 3:00 PM”. \
                    Today is Ficha's day, which runs until 4:00 the next morning, or the hour the user set.
                    """)
        case .on(let day, let inThisYear):
            LocalizedStringResource(
                "Next card on \(day.formatted(CardRow.Wording.Back.dayFormat(inThisYear: inThisYear)))",
                comment: """
                    Above a deck's cards in the Cards window, small, after “In your reviews”: the deck's next card \
                    comes on a later day, by its weekday, month and day, and its year when it isn't this year, like \
                    “Next card on Thu, Dec 24” or “Next card on Fri, Jan 21, 2028”. The day is Ficha's, which starts \
                    at 4:00, or the hour the user set.
                    """)
        case .newCardsWaitTheirTurn:
            LocalizedStringResource(
                "New cards wait their turn",
                comment: """
                    Above a deck's cards in the Cards window, small, after “In your reviews”: the deck's cards in \
                    the user's reviews are new, and new cards come from another deck first, one deck at a time.
                    """)
        }
    }
}
