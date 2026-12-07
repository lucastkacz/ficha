import FichaCore
import FichaData
import SwiftUI

/// The Cards window's content, in three panes as Mail lays out its own: a
/// sidebar to choose a deck, a folder or one of Ficha's decks, a grid of the chosen cards
/// as tiles (`CardGrid.swift`), flagged ones with their flag, narrowed by the
/// toolbar's search field, and the selected card whole beside it, with what
/// Lucas can do with it at its foot. The window opens on the deck the Welcome
/// page made, the user's own (`AppModel.deckToOpenCardsOn`), when it made one;
/// else on the first deck of the queue new cards come from, the one Lucas is
/// meeting, or else on the first deck Your Decks lists, and on nothing while
/// it lists none. A switch in its toolbar's center, Cards or Statistics, ⌘1
/// and ⌘2, shows these panes or Statistics of what the sidebar chose in the
/// grid's and the detail's place (ADR 0060, `StatisticsView`), where the
/// sidebar lists All Decks first and not Ficha's decks; the menu bar's
/// Statistics… opens the window there (`AppModel.cardsWindowView`), and a
/// double click on a card there comes back here, on its deck with the card
/// selected. The sidebar's Your Decks section lists every deck, and
/// the folders that hold decks, one level, in the order the state lists
/// them (`CardsWindowDecks.swift`, ADR 0052): Default first while it holds
/// cards or is set aside, then the decks with cards in Lucas's reviews in
/// the order of the queue new cards come from, one met in full at its place,
/// then the rest alphabetically, and those set aside last, a folder where its
/// first deck would be, with its decks under a disclosure triangle; each deck
/// with how many of its cards are due, grayed while it's set aside, with its
/// own emoji and color, and with a line under its title, in up to two lines,
/// of how far it is and when it's all met (#491); a deck's context menu, and
/// the Actions menu above the grid while the sidebar chose it
/// (`DeckMenu.swift`), set it aside, give it a color and an emoji, rename it,
/// in the rename sheet (`RenameSheet.swift`), which can put it in a folder
/// too, move it to a folder or out of one, and delete it, with its cards in no other deck,
/// asking first. A folder's context menu, and the Actions menu above the grid
/// while the sidebar chose it, rename it, in the rename sheet, and delete it,
/// asking first, which leaves its decks out of any folder, deleting none. A
/// card shows its decks alone, those it's in when it's in more than one:
/// the database keeps its tags and its type, which the window shows nowhere
/// (#538). Change Deck… moves the selected cards to the deck Lucas picks in
/// its sheet, or names there with New Deck… (`ChangeDeckSheet.swift`), and so
/// does dragging them onto a deck in the sidebar; Add to Deck… puts them in
/// that deck too, in the sheet's add mode, and so does dragging them with ⌥;
/// Remove from This Deck takes them out of the deck the sidebar shows, while
/// each is in another (#622). A deck dragged onto a folder, or a deck in one, goes into
/// that folder, or onto the Your Decks title out of any (`SidebarDrops.swift`).
/// The card form and the editor have a Deck field, whose New Deck… names a deck
/// in the New Deck sheet (`NewDeckSheet.swift`), which the New Deck… button at
/// the sidebar's foot, ⇧⌘N, and New Deck… in the Your Decks title's menu open
/// too, to make the deck; New Folder…, beside it and in that menu, asks for a
/// folder's name and its first deck's in the New Folder sheet, to make the deck
/// in the folder; Open Deck…, a row under them, on ⌘O and in that menu too,
/// opens a deck's `.ficha` (#660); a deck's menu holds only what acts on that
/// deck (#606). A deck or a folder with no card offers New Card in the grid's
/// place, on that deck or the folder's first (#660). As a
/// deck comes in, made there or from a file, How fast? asks for the pace and
/// where the deck goes in the queue new cards come from (`HowFastSheet.swift`).
/// The sidebar's Ficha's Decks section, after Your Decks, lists the decks that
/// come with Ficha that Lucas hasn't added, under their folders, as Your Decks
/// draws his, each with how many cards it brings, which the window reads from
/// the app as it opens: a folder chosen shows its decks as tiles in the grid's
/// place, with Add All…, which asks How fast? for them all (#645); one deck
/// chosen shows in the grid's place, with Add Deck…, which asks How fast? before Start adds it, and
/// all its cards as tiles under it, whose chosen one shows whole, front and
/// back, in the detail's (#458, #598, `FichaDeckPreviewViews.swift`). Open
/// Deck…, in the Your Decks title's menu, on ⌘O, and beside New Card while
/// Lucas has no cards, opens an open panel for a deck's `.ficha`, and one
/// opened in Finder opens the window on it: the deck it holds comes in, with
/// its emoji and description, after How fast?, and a deck Lucas has takes only
/// the cards it lacks (ADR 0044, `OpenDeck.swift`). A deck's description shows
/// above its cards, and one of Ficha's in the grid's place; Description… in a
/// deck's menu edits it in place, and Share Deck… opens macOS's Share menu on
/// the deck's `.ficha`, ending in Save to File… (`DeckMenu.swift`,
/// `ShareDeck.swift`); Statistics in its bar, or Statistics… in its menu, a
/// folder's too, turns the switch to Statistics on it (`App/Statistics/`). The
/// grid lists the cards in the order they came in. He edits a card right there,
/// in fields that take the detail's place while the sidebar and the grid wait.
/// He selects several tiles with ⌘ or Shift, as in the Finder, or all of them
/// with Select All, ⌘A, and then the detail says how many, with what he can do
/// with all of them. New Card in the toolbar, or ⌘N, with the Cards view alone,
/// opens the card form, a sheet of its own (`CardFormSheet.swift`).
/// `CardsWindowState` decides what the window lists, shows, offers and asks,
/// and what happens when Lucas acts, and the view draws it. It reads the cards
/// again whenever the engine says they changed, from the app or the `ficha`
/// CLI, when Lucas changes the scheduling settings or the active hours, and
/// every minute, since cards come due as time passes, or at once when Ficha
/// Dev's debug menu moves the time.
struct CardsView: View {
    let model: AppModel
    /// What the sidebar chose, what Lucas looks for and selected, and so what
    /// the grid lists, the detail shows and its actions offer, and what he
    /// edits, what the window asks and what failed.
    @State private var state: CardsWindowState
    @FocusState private var isSearchFocused: Bool
    /// Whether the grid has the keyboard, which it
    /// gets back once Lucas saves or cancels an edit, for him to go on with
    /// the arrow keys.
    @FocusState private var isListingFocused: Bool
    /// Plays the sound the window says plays, in the form, the editor or the
    /// detail.
    @State private var player = SoundPlayer()
    /// The app's one size, which the window's root sets (`SizedCardsView`).
    @Environment(\.appSize) private var appSize

    /// The content for the user's cards in `model`, opening with `state` when
    /// it's given, as `make render` opens it partway through a question, and
    /// otherwise on the deck the state opens on, once it reads the cards.
    init(model: AppModel, state: CardsWindowState? = nil) {
        self.model = model
        _state = State(initialValue: state ?? model.openCardsWindow())
    }

    var body: some View {
        askingAboutDecks(panes)
            .creatingCards($state, failure: failure(overSheet: true))
            .changeDeckSheet($state, failure: failure(overSheet: true))
            .howFastSheet($state, failure: failure(overSheet: true))
            .importCardsSheet($state, failure: failure(overSheet: true))
            .openingDecks($state, model: model)
            // The card form's opens over the form.
            .newDeckSheet(for: .editor, $state)
            .sheet(item: Binding(get: { cardToFlag }, set: { if $0 == nil { state.cancelQuestion() } })) { row in
                FlagSheet(card: row.card, failure: failure(overSheet: true)) { note in
                    state.flag(note: note)
                }
            }
            // Each button acts on what its dialog presents, which SwiftUI
            // hands it: closing the dialog may drop the state's question
            // before the button acts.
            .confirmationDialog(
                cardsToDelete.map { deletionTitle(for: $0) } ?? Text(verbatim: ""),
                isPresented: Binding(get: { cardsToDelete != nil }, set: { if !$0 { state.cancelQuestion() } }),
                titleVisibility: .visible,
                presenting: cardsToDelete
            ) { rows in
                Button(role: .destructive) {
                    state.delete(rows)
                } label: {
                    Text("Delete", comment: "The button that deletes the cards the Cards window asks about.")
                }
            } message: { rows in
                deletionMessage(for: rows)
            }
            .failureAlert(failure(overSheet: false))
            .task {
                // Listening before reading, so no change falls in between.
                let changes = model.changes()
                readCards()
                for await _ in changes {
                    readCards()
                }
            }
            .task {
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(for: .seconds(60))
                    } catch {
                        return
                    }
                    readCards()
                }
            }
            .task {
                // Away from the main actor, since reading them takes a while:
                // nil when `make render` gives the window its own.
                if let read = await model.readFichaDecks() {
                    state.offerFichaDecks(read)
                }
            }
            // The review panel's "You've met them all" asks for one of
            // Ficha's decks as it opens the window, or while it's open.
            .onChange(of: model.fichaDeckToAdd, initial: true) {
                if let deck = model.fichaDeckToAdd {
                    model.fichaDeckToAdd = nil
                    state.askToAddFichaDeck(deck)
                }
            }
            // The menu bar's Cards… or Statistics…, as it opens the window,
            // or while it's open (ADR 0060), before the Welcome page's deck,
            // which the Cards view then shows.
            .onChange(of: model.cardsWindowView, initial: true) {
                if let view = model.cardsWindowView {
                    model.cardsWindowView = nil
                    state.openFromMenu(view)
                }
            }
            // The deck the Welcome page made, as it opens the window, or
            // while it's open.
            .onChange(of: model.deckToOpenCardsOn, initial: true) {
                if let deck = model.deckToOpenCardsOn {
                    model.deckToOpenCardsOn = nil
                    state.choose(.cards(.deck(deck)))
                }
            }
            .onChange(of: model.settings.scheduler) {
                readCards()
            }
            .onChange(of: model.settings.activeHours) {
                readCards()
            }
            .onChange(of: model.debugTools?.timeShift) {
                readCards()
            }
            .onChange(of: state.playingSound) {
                play(state.playingSound)
            }
            // This Mac's own, for the next window to start a new card there.
            .onChange(of: state.lastDeckAddedTo) {
                Preferences.lastDeckAddedTo = state.lastDeckAddedTo
            }
            // This Mac's own too, for the next window's card in Statistics.
            .onChange(of: state.statisticsCardPlace) {
                Preferences.statisticsCardWidths = state.statisticsCardPlace.given
            }
            // The color panel the formatting bar opened goes as an edit of a
            // card's text ends or another starts (#643).
            .onChange(of: state.textEdits) {
                TextColorWell.closeColorPanel()
            }
            .onDisappear {
                player.stop()
                TextColorWell.closeColorPanel()
            }
    }

    /// The window's panes, as the switch in its toolbar's center shows them
    /// (ADR 0060): the Cards view's three, or the Statistics view's two, the
    /// sidebar and Statistics across the grid's and the detail's place. Both
    /// draw at the app's one size, which the window's root sets and ⌘+, ⌘−
    /// and ⌘0 change from any window (`SizeKeys`, ADR 0056). The window's
    /// title stays Cards.
    private var panes: some View {
        Group {
            switch state.view {
            case .cards: cardsPanes
            case .statistics: statisticsPanes
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                viewSwitch
            }
        }
        .background {
            viewKeys
        }
        .navigationTitle(String(localized: "Cards", comment: "The Cards window's title."))
    }

    /// The switch in the toolbar's center, Cards or Statistics, a segmented
    /// control, with ⌘1 and ⌘2, which turn it while nothing is edited, as
    /// the state says (#689).
    private var viewSwitch: some View {
        Picker(selection: Binding(get: { state.view }, set: { state.show($0) })) {
            Text("Cards", comment: "The first segment of the Cards window's switch, in its toolbar: the cards.")
                .tag(CardsWindowState.WindowView.cards)
            Text(
                "Statistics",
                comment: """
                    The second segment of the Cards window's switch, in its toolbar: Statistics of what the sidebar \
                    chose.
                    """
            )
            .tag(CardsWindowState.WindowView.statistics)
        } label: {
            Text(
                "View",
                comment: "What VoiceOver names the Cards window's switch, Cards or Statistics, in its toolbar.")
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(
            Text(
                "Cards (⌘1) or Statistics (⌘2)",
                comment: "The tooltip of the Cards window's switch, in its toolbar, with its keys."))
    }

    /// ⌘1 and ⌘2, which turn the switch to Cards and to Statistics, as hidden
    /// buttons, as ⌘F and ⌘N are: the app has no main menu, whose View menu
    /// would hold them.
    private var viewKeys: some View {
        Group {
            Button {
                state.show(.cards)
            } label: {
                Text("Cards", comment: "A hidden button of the Cards window: ⌘1, which turns its switch to Cards.")
            }
            .keyboardShortcut("1")
            Button {
                state.show(.statistics)
            } label: {
                Text(
                    "Statistics",
                    comment: "A hidden button of the Cards window: ⌘2, which turns its switch to Statistics.")
            }
            .keyboardShortcut("2")
        }
        .hidden()
    }

    /// The Cards view's three panes, with the toolbar's search field and ⌘F.
    /// A pane's ideal width counts only as the window first opens, and only
    /// for a pane whose content is there by then, which is why the window opens with
    /// the cards already read (`AppModel.openCardsWindow()`): the middle pane
    /// opens wide enough for three tiles a row. The sidebar opens wide enough
    /// for the sample decks' names to read whole beside their counts, after
    /// their emoji, two levels down too, like Idiomas › Español ›
    /// Rioplatense. The sidebar's ideal and widest widths grow with the app's
    /// size, as its names do; the panes' least widths stay, so they fit in
    /// the window's within its screen at every size, and the other two
    /// panes' ideal widths too, so the three fit side by side as it opens
    /// on a laptop's screen at 200%.
    private var cardsPanes: some View {
        NavigationSplitView {
            sidebarPane
        } content: {
            middlePane
                .navigationSplitViewColumnWidth(min: 380, ideal: 440)
                .waiting(while: state.editing != nil)
        } detail: {
            detail
                .navigationSplitViewColumnWidth(min: 300, ideal: 380)
        }
        .searchable(text: searchText, placement: .toolbar)
        .searchFocused($isSearchFocused)
        .background {
            // ⌘F puts Lucas in the search field, as in Mail and Finder. The
            // search field doesn't take it on its own.
            Button {
                isSearchFocused = true
            } label: {
                Text("Find", comment: "A hidden button of the Cards window: ⌘F, which goes to the search field.")
            }
            .keyboardShortcut("f")
            .hidden()
        }
    }

    /// The Statistics view's two panes (ADR 0060): the sidebar, and
    /// Statistics of what it chose across the grid's and the detail's place,
    /// under the bar of the deck or the folder chosen, with the card chosen
    /// there shown as the Cards view's detail shows its own
    /// (`StatisticsView`). No search field, and no ⌘F.
    private var statisticsPanes: some View {
        NavigationSplitView {
            sidebarPane
        } detail: {
            StatisticsView(state: $state) {
                if let menu = state.chosenDeckMenu {
                    DeckBar(menu: menu, state: $state)
                } else if let menu = state.chosenFolderMenu {
                    FolderBar(menu: menu, state: $state)
                }
            } detail: {
                detail
            }
            .navigationSplitViewColumnWidth(min: 600, ideal: 860)
        }
    }

    /// The sidebar, at its widths, waiting while a card is edited.
    private var sidebarPane: some View {
        sidebar
            .navigationSplitViewColumnWidth(min: 160, ideal: scaled(260), max: scaled(280))
            .waiting(while: state.editing != nil)
    }

    /// `points`, a width at 100%, at the app's size.
    private func scaled(_ points: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(points))
    }

    /// `content` with Delete…'s question about a deck, which says what
    /// deleting it does, on this Mac and on Lucas's other devices, since the
    /// Cards window has no undo, and Delete Folder…'s about a folder. Each
    /// button acts on what its dialog presents.
    private func askingAboutDecks(_ content: some View) -> some View {
        content
            .confirmationDialog(
                folderToDelete.map {
                    Text(
                        "Delete the folder “\($0.name)”?",
                        comment: "The title of the Cards window's question before it deletes a folder, with its name.")
                } ?? Text(verbatim: ""),
                isPresented: Binding(get: { folderToDelete != nil }, set: { if !$0 { state.cancelQuestion() } }),
                titleVisibility: .visible,
                presenting: folderToDelete
            ) { folder in
                Button(role: .destructive) {
                    state.deleteFolder(folder.name)
                } label: {
                    Text(
                        "Delete Folder",
                        comment: "The button that deletes the folder the Cards window asks about, keeping its decks.")
                }
            } message: { folder in
                Text(
                    """
                    Its \(folder.decks.count) decks stay, with their cards, out of any folder, here and on your other \
                    devices.
                    """,
                    comment: """
                        Under the title of the Cards window's question before it deletes a folder: its decks, counted \
                        on this Mac, stay, each under its name past the folder.
                        """)
            }
            .confirmationDialog(
                deckToDelete.map {
                    Text(
                        "Delete the deck “\(Deck.shownName($0.deck))”?",
                        comment:
                            "The title of the Cards window's question before it deletes a deck, with its whole name."
                    )
                } ?? Text(verbatim: ""),
                isPresented: Binding(get: { deckToDelete != nil }, set: { if !$0 { state.cancelQuestion() } }),
                titleVisibility: .visible,
                presenting: deckToDelete
            ) { deletion in
                Button(role: .destructive) {
                    state.deleteDeck(deletion)
                } label: {
                    Text("Delete", comment: "The button that deletes the deck the Cards window asks about.")
                }
            } message: { deletion in
                Text(verbatim: deckDeletionMessage(for: deletion))
            }
    }

    /// The deck the window asks whether to delete, with what that deletes on
    /// this Mac, while it asks.
    private var deckToDelete: DeckDeletion? {
        guard case .deleteDeck(let deletion) = state.question else { return nil }
        return deletion
    }

    /// The folder the window asks whether to delete, as the sidebar lists
    /// it, while it asks.
    private var folderToDelete: CardsWindowState.FolderRow? {
        guard case .deleteFolder(let folder) = state.question else { return nil }
        return folder
    }

    /// What the question before Lucas deletes the deck of `deletion` says
    /// under its title, a sentence for each thing it does: the cards in it
    /// alone, counted on this Mac, which go here and on his other devices,
    /// whether or not they sync, as he decided on 2026-10-31
    /// (`DeckChanges.swift`); those in another deck too, which stay there,
    /// when there are any (#622); and that it can't be
    /// undone, though the daily backups hold them. The sentences follow one
    /// another as the String Catalog joins them (`joinedSentences(_:)`).
    private func deckDeletionMessage(for deletion: DeckDeletion) -> String {
        var sentences: [String] = []
        sentences.append(
            String(
                localized:
                    "\(deletion.cards) cards go too, with their review logs, here and on your other devices.",
                comment: """
                    In the Cards window's question before it deletes a deck: the cards in it and in no other deck, \
                    counted on this Mac, and never those of another deck in its folder.
                    """))
        if deletion.saysWhatStays {
            sentences.append(
                String(
                    localized: "\(deletion.staying) cards stay, each in another of its decks.",
                    comment: """
                        In the Cards window's question before it deletes a deck: the cards in it that are in another \
                        deck too, counted on this Mac, which stay there.
                        """))
        }
        sentences.append(
            String(
                localized: "You can't undo this, but the daily backups, in Settings › Advanced, hold what it deletes.",
                comment: "The last sentence of the Cards window's question before it deletes a deck."))
        return joinedSentences(sentences)
    }

    /// `sentences`, which the question before Lucas deletes a deck says
    /// under its title, one after another, as the String Catalog's
    /// `deletion.next-sentence` joins them, with a space. Each sentence after
    /// the first comes with what goes before it, rather than the whole
    /// question so far going into the next join: Foundation wraps a text it
    /// puts into another in Unicode's directional isolates, and an isolate
    /// holding only isolates reads left to right, which put Arabic's
    /// sentences in the wrong order.
    private func joinedSentences(_ sentences: [String]) -> String {
        sentences.reduce(into: "") { text, sentence in
            text +=
                text.isEmpty
                ? sentence
                : String(
                    localized: "deletion.next-sentence", defaultValue: " \(sentence)",
                    comment: """
                        A sentence of the Cards window's question before it deletes a deck, after the one before it: \
                        with what the language writes between two sentences, a space in English.
                        """)
        }
    }

    /// Reads Lucas's cards, as they are now, with the scheduling settings and
    /// the active hours he set.
    private func readCards() {
        state.read(with: model.settings.scheduler, activeHours: model.settings.activeHours)
    }

    /// Plays `playing`, the sound the window says plays, from the start, or
    /// stops the one that played when it's nil.
    private func play(_ playing: PlayingSound?) {
        guard let playing, case .success(let sound)? = state.sounds[playing.name] else {
            player.stop()
            return
        }
        player.play(sound.data) {
            state.soundEnded(playing)
        }
    }

    /// The card the window asks Lucas to flag, while the flag sheet asks for
    /// his note.
    private var cardToFlag: CardRow? {
        guard case .flag(let row) = state.question else { return nil }
        return row
    }

    /// The deck the window asks which emoji to give, while the emoji sheet
    /// asks.
    private var deckForEmoji: Deck? {
        guard case .deckEmoji(let deck) = state.question else { return nil }
        return deck
    }

    /// The deck or the folder the window asks which name to give, while the
    /// rename sheet asks.
    private var toRename: RenameSheet.Renamed? {
        switch state.question {
        case .renameDeck(let deck)?: .deck(deck)
        case .renameFolder(let folder)?: .folder(folder)
        default: nil
        }
    }

    /// The cards the window asks whether to delete, while it asks.
    private var cardsToDelete: [CardRow]? {
        guard case .delete(let rows) = state.question else { return nil }
        return rows
    }

    /// Where an alert says what failed: over the window, or over one of its
    /// sheets.
    private enum AlertPlace {
        case window
        case sheet
    }

    /// Where the alert shows now: over the flag sheet, the emoji sheet, the
    /// rename sheet, the Change Deck sheet, the card form,
    /// How fast?, Import Cards…'s sheet, or the New Deck or New Folder sheet
    /// the sidebar opened while one is open, since the window's own alert can't show over its
    /// sheet; and over the window otherwise.
    private var alertPlace: AlertPlace {
        let isSheetOpen =
            cardToFlag != nil || deckForEmoji != nil || toRename != nil || state.deckChange != nil
            || state.cardForm != nil || state.question == .makeDeck || state.question == .makeFolder
            || state.howFast != nil || state.importSheet != nil
        return isSheetOpen ? .sheet : .window
    }

    /// What Lucas did that couldn't be saved, as an alert says it, which
    /// closing it clears, for the alert over a sheet, or over the window, as
    /// `overSheet` says.
    private func failure(overSheet: Bool) -> Binding<Failure?> {
        failure(over: overSheet ? .sheet : .window)
    }

    /// What Lucas did that couldn't be saved, as the alert at `place` says
    /// it while the alert shows there, which closing it clears.
    private func failure(over place: AlertPlace) -> Binding<Failure?> {
        Binding {
            guard place == alertPlace else { return nil }
            return state.failure.map(alert(for:))
        } set: {
            if $0 == nil {
                state.dismissFailure()
            }
        }
    }

    /// What the alert says when `failure` happened: what Lucas did that
    /// couldn't be saved, and why, in the window's words.
    private func alert(for failure: CardsWindowState.Failure) -> Failure {
        let error = failure.error
        switch failure.action {
        case .saveCard:
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't save the card", comment: "An alert's title in the Cards window."),
                message: error.messageInCardsWindow(actingOn: 1))
        case .addCard:
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't add the card", comment: "An alert's title over the Cards window's card form."),
                error: error)
        case .putImage:
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't add the image",
                    comment: "An alert's title in the Cards window, after dragging or pasting onto a side of a card."),
                error: error)
        case .putSound:
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't add the sound",
                    comment:
                        "An alert's title in the Cards window, after dragging or pasting a file onto a side's sound."
                ),
                error: error)
        case .flag:
            return Failure(title: "Couldn't flag the card", message: error.messageInCardsWindow(actingOn: 1))
        case .setCardsAside(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't set \(count) cards aside",
                    comment: "An alert's title in the Cards window, after Set Aside."),
                message: error.messageInCardsWindow(actingOn: count))
        case .putCardsBack(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't put \(count) cards back",
                    comment: "An alert's title in the Cards window, after Put Back."),
                message: error.messageInCardsWindow(actingOn: count))
        case .turnOnBothWays(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't turn on Both ways for \(count) cards",
                    comment: "An alert's title in the Cards window, after Turn On Both Ways on several cards."),
                message: error.messageInCardsWindow(actingOn: count))
        case .turnOffBothWays(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't turn off Both ways for \(count) cards",
                    comment: "An alert's title in the Cards window, after Turn Off Both Ways on several cards."),
                message: error.messageInCardsWindow(actingOn: count))
        case .delete(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't delete \(count) cards", comment: "An alert's title in the Cards window."),
                message: error.messageInCardsWindow(actingOn: count))
        case .changeDeck(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't move \(count) cards to another deck",
                    comment: "An alert's title in the Cards window's Change Deck sheet, after Move."),
                message: error.messageInCardsWindow(actingOn: count))
        case .addToDeck(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't add \(count) cards to another deck",
                    comment: """
                        An alert's title in the Cards window, after Add in the Add to Deck sheet, or dragging cards \
                        onto a deck with Option held.
                        """),
                message: error.messageInCardsWindow(actingOn: count))
        case .removeFromThisDeck(let count):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't remove \(count) cards from this deck",
                    comment: "An alert's title in the Cards window, after Remove from This Deck."),
                message: error.messageInCardsWindow(actingOn: count))
        case .setAside(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't set “\(Deck.shownName(deck))” aside",
                    comment: "An alert's title in the Cards window, after Set Aside in a deck's menu, with the deck."),
                error: error)
        case .stopSettingAside(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't untick Set Aside on “\(Deck.shownName(deck))”",
                    comment: """
                        An alert's title in the Cards window, after choosing a ticked Set Aside in a deck's menu, \
                        with the deck.
                        """),
                error: error)
        case .setDeckColor(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't change the color of “\(Deck.shownName(deck))”",
                    comment: "An alert's title in the Cards window, after a color in a deck's menu, with the deck."),
                error: error)
        case .setDeckEmoji(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't change the emoji of “\(Deck.shownName(deck))”",
                    comment: "An alert's title in the Cards window's emoji sheet, after OK, with the deck."),
                error: error)
        case .renameDeck(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't rename “\(Deck.shownName(deck))”",
                    comment:
                        "An alert's title in the Cards window's rename sheet, after OK, with the deck's whole name."),
                error: error)
        case .moveDeck(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't move “\(Deck.shownName(deck))”",
                    comment: """
                        An alert's title in the Cards window, after Move to Folder in a deck's menu, or dragging a \
                        deck in the sidebar onto a folder, a deck in one or the Your Decks section's title, with the \
                        deck's whole name.
                        """),
                error: error)
        case .renameFolder(let folder):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't rename the folder “\(folder)”",
                    comment: "An alert's title in the Cards window's rename sheet, after OK, with the folder's name."),
                error: error)
        case .deleteFolder(let folder):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't delete the folder “\(folder)”",
                    comment: """
                        An alert's title in the Cards window, after Delete Folder… in a folder's menu and its \
                        question, with the folder's name.
                        """),
                error: error)
        case .makeFolder:
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't make the folder",
                    comment: """
                        An alert's title in the Cards window's New Folder sheet, after New Folder… in the sidebar \
                        and OK.
                        """),
                error: error)
        case .deleteDeck(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't delete “\(Deck.shownName(deck))”",
                    comment: """
                        An alert's title in the Cards window, after Delete… in a deck's menu or its question, with \
                        the deck's whole name.
                        """),
                error: error)
        case .makeDeck:
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't make the deck",
                    comment: """
                        An alert's title in the Cards window's New Deck sheet, after New Deck… in the sidebar and \
                        Create, which may put the deck first in the queue.
                        """),
                error: error)
        case .startHowFast:
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't save the pace or the deck's place in the queue",
                    comment: """
                        An alert's title over How fast?, the Cards window's sheet as a deck or one of Ficha's folders \
                        comes in, on Start.
                        """),
                error: error)
        case .addFichaDeck(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't add “\(deck.shownName)”",
                    comment: """
                        An alert's title in the Cards window, after Add Deck… or How fast?'s Start on one of Ficha's \
                        decks, with its name.
                        """),
                error: error)
        case .addFichaFolder(let folder):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't add the folder “\(folder)”",
                    comment: """
                        An alert's title in the Cards window, after Add All… on one of Ficha's folders, with its \
                        name.
                        """),
                error: error)
        case .readFichaDeck(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't read Ficha's deck “\(deck.shownName)”",
                    comment: """
                        An alert's title in the Cards window as it opens, when the file of one of the decks that \
                        come with Ficha couldn't be read, with the deck's name.
                        """),
                error: error)
        case .openDeck(let fileName):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't open “\(fileName)”",
                    comment: """
                        An alert's title in the Cards window, after Open Deck… or a file opened from Finder, or \
                        How fast?'s Start on the deck of a deck's .ficha file, with the file's name.
                        """),
                error: error)
        case .importCards(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't import cards into “\(Deck.shownName(deck))”",
                    comment: """
                        An alert's title over the Cards window's Import Cards… sheet, after its Import button, with \
                        the deck.
                        """),
                error: error)
        case .setDeckDescription(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't change the description of “\(Deck.shownName(deck))”",
                    comment: """
                        An alert's title in the Cards window, after Done in the field of a deck's description, with \
                        the deck.
                        """),
                error: error)
        case .shareDeck(let deck):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't share “\(Deck.shownName(deck))”",
                    comment: "An alert's title in the Cards window, after Share Deck… in a deck's menu, with the deck."
                ),
                error: error)
        case .saveSharedDeck(let fileName):
            return Failure(
                title: LocalizedStringResource(
                    "Couldn't save “\(fileName)”",
                    comment: """
                        An alert's title in the Cards window, after Save to File… in the Share menu of Share Deck… and \
                        Save in its save panel, with the file's name.
                        """),
                error: error)
        }
    }

    /// What Lucas chooses from, in the sections the state lists, in its
    /// order. One is chosen at a time: the deck the state opens on as the
    /// window opens, and none while Your Decks lists none. The New Deck…
    /// and New Folder… buttons sit at its foot, with Open Deck… under them
    /// (`SidebarFoot`), in sight however far the list scrolls and whatever
    /// it lists, no deck too, and their sheets hang here, with the sidebar's
    /// other sheets.
    private var sidebar: some View {
        List(selection: chosenItem) {
            ForEach(state.sidebarSections) { section in
                sidebarSection(section)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SidebarFoot(state: $state)
        }
        .sheet(isPresented: Binding(get: { deckForEmoji != nil }, set: { if !$0 { state.cancelQuestion() } })) {
            if let deck = deckForEmoji {
                EmojiSheet(deck: deck, failure: failure(overSheet: true)) { text in
                    state.emojiEntry(text)
                } choose: { text in
                    state.chooseEmoji(text)
                }
            }
        }
        .sheet(isPresented: Binding(get: { toRename != nil }, set: { if !$0 { state.cancelQuestion() } })) {
            if let toRename {
                RenameSheet(toRename, failure: failure(overSheet: true)) { text in
                    state.renameEntry(text)
                } choose: { text in
                    state.chooseNewName(text)
                }
            }
        }
        .makeDeckSheet($state, failure: failure(overSheet: true))
        .makeFolderSheet($state, failure: failure(overSheet: true))
    }

    /// The sidebar's section `section`: the decks, in folders or in none,
    /// each folder open or closed as Lucas left it, each deck with how many
    /// of its cards are due; or Ficha's decks he hasn't added, under their
    /// folders, drawn as his are, each with how many cards it brings.
    @ViewBuilder
    private func sidebarSection(_ section: CardsWindowState.SidebarSection) -> some View {
        switch section {
        case .allDecks:
            Section {
                Label {
                    Text(
                        "All Decks",
                        comment: """
                            The first row of the Cards window's sidebar while its switch is on Statistics: the \
                            numbers of every card, each once.
                            """)
                } icon: {
                    Image(systemName: "square.stack")
                }
                .tag(SidebarItem.allDecks)
            }
        case .decks(let rows):
            Section {
                ForEach(rows) { row in
                    switch row {
                    case .deck(let deck): DeckRowView(row: deck, state: $state)
                    case .folder(let folder): FolderBranch(folder: folder, state: $state)
                    }
                }
            } header: {
                Text(
                    "Your Decks",
                    comment: "A section of the Cards window's sidebar: the user's decks, in folders or in none."
                )
                // A deck dropped here leaves its folder.
                .takingSidebarDrops { dragged, _ in state.dropOnDecksTitle(dragged) }
                .contextMenu {
                    YourDecksTitleMenuItems(state: $state)
                }
            }
        case .fichaDecks(let folders):
            Section {
                ForEach(folders) { folder in
                    FichaFolderBranch(folder: folder, state: $state)
                }
            } header: {
                Text(
                    "Ficha's Decks",
                    comment: """
                        A section of the Cards window's sidebar, after Your Decks: the decks that come with Ficha, \
                        which the user hasn't added.
                        """)
            }
        }
    }

    /// The sidebar's selection: what it chose, which Lucas can change but not
    /// clear.
    private var chosenItem: Binding<SidebarItem?> {
        Binding {
            state.sidebarItem
        } set: {
            if let item = $0 {
                state.choose(item)
            }
        }
    }

    /// The search field's text: what Lucas looks for.
    private var searchText: Binding<String> {
        Binding {
            state.search
        } set: {
            state.search(for: $0)
        }
    }

    /// What the middle pane says when `group`, or the search in it, brings
    /// no cards: a search's own words, or that the deck or folder has none,
    /// with "Add its first card." and New Card while the state offers it,
    /// which opens the card form on that deck, or on the folder's first
    /// (#660), and, for a deck, Import Cards… beside it (#674).
    @ViewBuilder
    private func noCards(in group: CardGroup) -> some View {
        if state.hasSearch {
            ContentUnavailableView.search(text: state.search)
        } else if state.offersNewCardInPlace {
            ContentUnavailableView {
                Label(group.emptyTitle, systemImage: group.symbol)
            } description: {
                Text(
                    "Add its first card.",
                    comment: """
                        In the Cards window, under the words that say a deck or a folder has no cards, above its New \
                        Card button.
                        """)
            } actions: {
                Button {
                    state.openNewCardFormInPlace()
                } label: {
                    Text(
                        "New Card",
                        comment: """
                            A button where the Cards window lists a deck's or a folder's cards, while it has none: it \
                            opens the card form on that deck, or on the folder's first.
                            """)
                }
                .buttonStyle(.borderedProminent)
                if state.offersImportCardsInPlace, case .deck(let deck) = group {
                    ImportCardsItem(deck: deck, state: $state)
                }
            }
        } else {
            ContentUnavailableView(group.emptyTitle, systemImage: group.symbol)
        }
    }

    /// What the middle pane says while the sidebar chose nothing, since Your
    /// Decks lists no deck: that the cards show up here, with New Card,
    /// and Open Deck… in plain sight, which do what the toolbar's,
    /// ⌘O and the Your Decks title's menu do, while the state offers them.
    @ViewBuilder
    private var nothingChosen: some View {
        if state.hasSearch {
            ContentUnavailableView.search(text: state.search)
        } else {
            ContentUnavailableView {
                Label(
                    String(
                        localized: "No cards",
                        comment: "In the Cards window, while it has no deck to show, since the user has no cards."),
                    systemImage: "rectangle.portrait.on.rectangle.portrait")
            } description: {
                Text(
                    "The cards you create with New Card show up here, each in its deck.",
                    comment: "In the Cards window, while it has no deck to show, since the user has no cards.")
            } actions: {
                if state.offersFirstCards {
                    Button {
                        state.openNewCardForm()
                    } label: {
                        Text("New Card", comment: "A button in the Cards window while the user has no cards.")
                    }
                    .buttonStyle(.borderedProminent)
                    OpenDeckItem(state: $state)
                }
            }
        }
    }

    /// What the middle pane lists: what the state lists, or the one of
    /// Ficha's decks or folders the sidebar chose, in its place.
    @ViewBuilder
    private var middlePane: some View {
        if let file = state.shownFichaDeck, let preview = state.fichaDeckPreview {
            fichaDeck(file, preview)
        } else if let folder = state.shownFichaFolder {
            fichaFolder(folder)
        } else {
            listing
        }
    }

    /// One of Ficha's folders, in the grid's place while the sidebar chose
    /// it (#645): Finder's folder symbol and its name, with how many of its
    /// decks the user hasn't added and the cards they hold under them, Add
    /// All… while two or more are left, on Return while the search field
    /// doesn't have it, which asks How fast? for them before they come in,
    /// and its decks as tiles, buttons that Tab reaches, each choosing its
    /// deck in the sidebar, where it's seen whole and added alone.
    private func fichaFolder(_ folder: CardsWindowState.FichaFolder) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: CardGroup.folder(folder.name).symbol)
                        .scaledFont(size: 28)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: folder.name)
                            .scaledFont(.title3, weight: .semibold)
                        Text(
                            "\(folder.decks.count) decks · \(folder.cardCount) cards",
                            comment: """
                                In the Cards window while its sidebar chose one of Ficha's folders, under its name: \
                                how many of its decks the user hasn't added, and how many cards they hold.
                                """
                        )
                        .foregroundStyle(.secondary)
                    }
                }
                if folder.offersAddAll {
                    Button {
                        state.askToAddFichaFolder()
                    } label: {
                        Text(
                            "Add All…",
                            comment: """
                                A button of the Cards window, beside one of Ficha's folders with two or more decks \
                                the user hasn't added: it asks how fast new cards come, and Start adds them all.
                                """)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(isSearchFocused ? nil : .defaultAction)
                    .help(
                        Text(
                            "Add All… (↩)",
                            comment: """
                                The tooltip of the Cards window's button that adds all the decks of one of Ficha's \
                                folders.
                                """))
                }
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: scaled(160)), spacing: 12)], alignment: .leading, spacing: 12
                ) {
                    ForEach(folder.decks, id: \.deck) { file in
                        FichaDeckTile(file: file) {
                            state.choose(.fichaDeck(file.deck))
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    /// One of Ficha's decks, in the grid's place while the sidebar chose it,
    /// as the mock draws it (#598): its head, and under it all its cards, as
    /// tiles at the app's size, which a click chooses for the
    /// detail to show whole, scrolling together.
    private func fichaDeck(_ file: FichaDeckFile, _ preview: FichaDeckPreview) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                fichaDeckHead(file)
                FichaDeckGrid(preview: preview) { index in
                    state.chooseFichaDeckCard(index)
                } move: { move, tilesPerRow in
                    state.moveFichaDeckChoice(move, tilesPerRow: tilesPerRow)
                }
                .padding([.horizontal, .bottom], 16)
            }
        }
    }

    /// The head of one of Ficha's decks, above its cards: its emoji and
    /// name, with "40 cards · one of Ficha's decks" under them, its
    /// description, as its `deck.json` holds it (ADR 0044), and Add Deck…,
    /// on Return while the search field doesn't have it, which asks How
    /// fast? for the deck before it comes in.
    private func fichaDeckHead(_ file: FichaDeckFile) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                if let emoji = file.emoji {
                    Text(verbatim: emoji)
                        .scaledFont(size: 32)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: file.deck.shownName)
                        .scaledFont(.title3, weight: .semibold)
                    Text(verbatim: CardsWindowState.HowFast.Line.fichaDeck(cardCount: file.cardCount).text)
                        .foregroundStyle(.secondary)
                }
            }
            if let description = file.description {
                TextAsItReads(description)
                    .scaledFont(.callout)
                    // Up to the lines a description's 160 characters take:
                    // a text that sizes its own height, and no limit, asks
                    // the window for one line per letter at the narrow width
                    // its least size is measured at, which made the window
                    // taller than its frame, cut at its top.
                    .lineLimit(4)
                    .textSelection(.enabled)
                    .frame(maxWidth: scaled(470), alignment: .leading)
            }
            Button {
                state.askToAddFichaDeck()
            } label: {
                Text(
                    "Add Deck…",
                    comment: """
                        A button of the Cards window, beside one of Ficha's decks the user hasn't added: it asks how \
                        fast new cards come, and Start adds the deck.
                        """)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(isSearchFocused ? nil : .defaultAction)
            .help(
                Text(
                    "Add Deck… (↩)",
                    comment: "The tooltip of the Cards window's button that adds one of Ficha's decks."))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    /// What the middle pane lists, as the state lists it: the cards of the
    /// deck the sidebar chose, or of the decks of the folder it chose, in the
    /// grid, under the bar with the deck's or the folder's Actions menu.
    @ViewBuilder
    private var listing: some View {
        switch state.listing {
        case .success(.cards(let rows)):
            VStack(spacing: 0) {
                if let menu = state.chosenDeckMenu {
                    DeckBar(menu: menu, state: $state)
                } else if let menu = state.chosenFolderMenu {
                    FolderBar(menu: menu, state: $state)
                }
                if !rows.isEmpty {
                    // The grid's tiles, and the deck's bar above them, at
                    // the app's one size, as the whole window is (ADR 0056).
                    CardGrid(state: $state, isFocused: $isListingFocused)
                } else if case .cards(let group)? = state.sidebarItem {
                    noCards(in: group)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    nothingChosen
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        case .failure(let error):
            ContentUnavailableView {
                Label("Couldn't load your cards", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.localizedDescription)
            }
        case nil:
            EmptyView()
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch state.editing {
        case .card(let card):
            CardEditor(
                card: card, images: state.editedImages, shownImages: state.images, sounds: state.editedSounds,
                bothWays: state.editedBothWays, deck: state.editedDeck, formatting: state.editedFormatting,
                decks: state.deckFieldChoices(.editor), canSave: state.canSaveCard, isSearching: isSearchFocused
            ) { dropped, side in
                state.putImageInEditor(dropped, on: side)
            } removeImage: { side in
                state.removeImageFromEditor(on: side)
            } soundWell: { side in
                SoundWell(
                    sound: state.editedSounds[side], sounds: state.sounds,
                    isComingIn: state.isSoundComingInEditor(on: side), isPlaying: state.isPlaying(at: .editor(side))
                ) {
                    state.playOrStopSound(at: .editor(side))
                } put: { file in
                    convert(state.putSoundInEditor(file, on: side), for: $state)
                } remove: {
                    state.removeSoundFromEditor(on: side)
                }
            } setBothWays: { bothWays in
                state.setBothWaysInEditor(bothWays)
            } setDeck: { deck in
                state.setDeckInEditor(deck)
            } setFormatting: { formatting, side in
                state.setFormattingInEditor(formatting, on: side)
            } newDeck: {
                state.askForNewDeck(in: .editor)
            } save: { content in
                state.saveCard(content)
                focusListingOnceEditEnds()
            } cancel: {
                state.cancelEditing()
                focusListingOnceEditEnds()
            }
        case nil:
            Group {
                switch state.detail {
                case .cards(let rows):
                    selectionSummary(rows)
                case .card(let row, let reviewLog):
                    CardDetail(
                        row: row, wording: state.wording(of: row), images: state.images, now: state.now,
                        reviewLog: reviewLog, reviewLogKey: state.reviewLogKey, reviewLogPart: state.reviewLogPart,
                        showMoreOfReviewLog: { state.showMoreOfReviewLog() },
                        showReviewLogOf: { state.showReviewLog(of: $0) },
                        isDetailsOpen: Binding(get: { state.isDetailsOpen }, set: { state.setDetailsOpen($0) })
                    ) { side in
                        SoundControls(
                            sound: row.card.sound(on: side).flatMap { state.sounds[$0] },
                            isPlaying: state.isPlaying(at: .detail(cardID: row.id, side))
                        ) {
                            state.playOrStopSound(at: .detail(cardID: row.id, side))
                        }
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        actionBar
                    }
                case .noCardSelected:
                    if let card = state.fichaDeckPreview?.chosenCard {
                        FichaDeckCardView(card: card) { name in
                            state.images[name]
                        }
                    } else {
                        ContentUnavailableView("No card selected", systemImage: "rectangle.on.rectangle")
                    }
                }
            }
        }
    }

    /// Gives the grid the keyboard back once Lucas's
    /// edit ended, saved or not. A save that failed goes on with the edit,
    /// and the keyboard stays in its fields.
    private func focusListingOnceEditEnds() {
        if state.editing == nil {
            isListingFocused = true
        }
    }

    /// Edit, which turns the detail of the selected card into fields: ⌘L.
    private var editButton: some View {
        Button(
            String(
                localized: "Edit",
                comment:
                    "A button of the Cards window that turns the card's detail into fields to edit it."
            )
        ) {
            state.startEditing()
        }
        .keyboardShortcut("l", modifiers: .command)
        .help(
            Text(
                "Edit (⌘L)", comment: "The tooltip of the Cards window's button that edits the card."))
    }

    /// What Lucas can do with the card the detail shows, at
    /// its foot, always in sight, in a second line when the detail is too
    /// narrow for all of them in one, as in German.
    private var actionBar: some View {
        ActionBar {
            WrappingRow {
                actionButtons
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// What the detail says when Lucas selected several cards: how many, with
    /// what he can do with all of them, one button under another, since four
    /// in a row don't fit the detail.
    private func selectionSummary(_ rows: [CardRow]) -> some View {
        ContentUnavailableView {
            Label(
                String(
                    localized: "\(rows.count) cards selected",
                    comment: "In the Cards window's detail, when Lucas selected several cards in the grid."),
                systemImage: "rectangle.stack")
        } actions: {
            VStack {
                actionButtons
            }
        }
    }

    /// A button for each thing Lucas can do with what the detail shows, as
    /// the state offers them: Edit, Flag…, Set Aside or Put Back, Turn On or
    /// Turn Off Both Ways, Change Deck…, Add to Deck…, Remove from This Deck
    /// and Delete…, in that order. Each button
    /// calls the state, which reads the
    /// selection as it is when Lucas acts, never as the button had it: SwiftUI
    /// keeps the action a keyboard shortcut had when its button first showed,
    /// so ⌘E would set aside the cards selected back then.
    @ViewBuilder
    private var actionButtons: some View {
        let actions = state.actions
        if actions.contains(.edit) {
            editButton
        }
        if actions.contains(.flag) {
            flagButton
        }
        if actions.contains(.setAside) {
            setAsideButton
        }
        if actions.contains(.putBack) {
            putBackButton
        }
        if actions.contains(.turnOnBothWays) {
            turnOnBothWaysButton
        }
        if actions.contains(.turnOffBothWays) {
            turnOffBothWaysButton
        }
        if actions.contains(.changeDeck) {
            changeDeckButton
        }
        if actions.contains(.addToDeck) {
            addToDeckButton
        }
        if actions.contains(.removeFromThisDeck) {
            removeFromThisDeckButton
        }
        if actions.contains(.delete) {
            deleteButton
        }
    }

    /// Flag…, which asks for Lucas's note on what to fix in the selected
    /// card.
    private var flagButton: some View {
        Button(
            String(
                localized: "Flag…",
                comment: "A button of the Cards window that flags the card, asking for a note on what to fix."
            )
        ) {
            state.askToFlag()
        }
        .keyboardShortcut("l", modifiers: [.command, .shift])
        .help(Text("Flag… (⇧⌘L)", comment: "The tooltip of the Cards window's button that flags the card."))
    }

    /// Delete…, which asks whether to delete the selected cards for good:
    /// ⌘⌫. While Lucas is in the search field, ⌘⌫ is the field's, as in any
    /// text field: it deletes what he typed.
    private var deleteButton: some View {
        Button(
            String(
                localized: "Delete…",
                comment: "A button of the Cards window that deletes the selected cards for good, asking first."
            )
        ) {
            state.askToDelete()
        }
        .keyboardShortcut(isSearchFocused ? nil : KeyboardShortcut(.deleteKey, modifiers: .command))
        .help(Text("Delete… (⌘⌫)", comment: "The tooltip of the Cards window's button that deletes the cards."))
    }

    /// Set Aside, which takes the selected cards out of Lucas's reviews until
    /// he puts them back, each still in its deck's grid: ⌘E, as Put Back,
    /// since the two never show together (#539).
    private var setAsideButton: some View {
        Button(
            String(
                localized: "Set Aside",
                comment: "A button of the Cards window that sets the selected cards aside, until Lucas puts them back."
            )
        ) {
            state.setAside()
        }
        .keyboardShortcut("e", modifiers: .command)
        .help(Text("Set Aside (⌘E)", comment: "The tooltip of the Cards window's button that sets the cards aside."))
    }

    /// Put Back, which puts each selected card back where it was: ⌘E, as Set
    /// Aside.
    private var putBackButton: some View {
        Button(
            String(
                localized: "Put Back",
                comment: "A button of the Cards window that puts the selected cards back: each goes back where it was."
            )
        ) {
            state.putBack()
        }
        .keyboardShortcut("e", modifiers: .command)
        .help(Text("Put Back (⌘E)", comment: "The tooltip of the Cards window's button that puts the cards back."))
    }

    /// Turn On Both Ways, which has the selected cards also reviewed back
    /// first: ⌘B, as Turn Off Both Ways, since the two never show together.
    private var turnOnBothWaysButton: some View {
        Button(
            String(
                localized: "Turn On Both Ways",
                comment:
                    "A button of the Cards window that has the selected cards also reviewed back first: their back, then their front."
            )
        ) {
            state.turnOnBothWays()
        }
        .keyboardShortcut("b", modifiers: .command)
        .help(
            Text(
                "Turn On Both Ways (⌘B)",
                comment: "The tooltip of the Cards window's button that turns Both ways on for the cards."))
    }

    /// Turn Off Both Ways, which has the selected cards reviewed front first
    /// alone again: ⌘B, as Turn On Both Ways.
    private var turnOffBothWaysButton: some View {
        Button(
            String(
                localized: "Turn Off Both Ways",
                comment:
                    "A button of the Cards window that has the selected cards reviewed front first only, no longer back first too."
            )
        ) {
            state.turnOffBothWays()
        }
        .keyboardShortcut("b", modifiers: .command)
        .help(
            Text(
                "Turn Off Both Ways (⌘B)",
                comment: "The tooltip of the Cards window's button that turns Both ways off for the cards."))
    }

    /// Change Deck…, which asks which deck the selected cards move to, in the
    /// Change Deck sheet: ⌘D, as Change Deck in Anki's browser.
    private var changeDeckButton: some View {
        Button(
            String(
                localized: "Change Deck…",
                comment: "A button of the Cards window that moves the selected cards to another deck, asking which."
            )
        ) {
            state.askToChangeDeck()
        }
        .keyboardShortcut("d", modifiers: .command)
        .help(
            Text(
                "Change Deck… (⌘D)",
                comment: "The tooltip of the Cards window's button that moves the cards to another deck."))
    }

    /// Add to Deck…, which asks which deck the selected cards are put in
    /// too, where they are, in the Change Deck sheet's add mode: ⇧⌘D, beside
    /// Change Deck…'s ⌘D, since macOS keeps ⌥⌘D for hiding the Dock (#622).
    private var addToDeckButton: some View {
        Button(
            String(
                localized: "Add to Deck…",
                comment: """
                    A button of the Cards window that puts the selected cards in another deck too, where they are, \
                    asking which.
                    """
            )
        ) {
            state.askToAddToDeck()
        }
        .keyboardShortcut("d", modifiers: [.command, .shift])
        .help(
            Text(
                "Add to Deck… (⇧⌘D)",
                comment: "The tooltip of the Cards window's button that puts the cards in another deck too."))
    }

    /// Remove from This Deck, which takes the deck the sidebar shows out of
    /// the selected cards' decks, each staying in its others (#622).
    private var removeFromThisDeckButton: some View {
        Button(
            String(
                localized: "Remove from This Deck",
                comment: """
                    A button of the Cards window that takes the selected cards out of the deck the sidebar shows, \
                    each staying in its other decks.
                    """
            )
        ) {
            state.removeFromThisDeck()
        }
    }

    /// The title of the question before Lucas deletes the cards in `rows`:
    /// the card's front when it's one, or how many when they're several.
    private func deletionTitle(for rows: [CardRow]) -> Text {
        if rows.count == 1, let row = rows.first {
            Text(
                "Delete “\(row.card.front)”?",
                comment: "The title of the Cards window's question before it deletes a card, with its front.")
        } else {
            Text(
                "Delete \(rows.count) cards?",
                comment: "The title of the Cards window's question before it deletes several cards, with how many.")
        }
    }

    /// What the question before Lucas deletes the cards in `rows` says under
    /// its title: that their review logs go too, and for good.
    private func deletionMessage(for rows: [CardRow]) -> Text {
        if rows.count == 1 {
            Text(
                "Its review log goes too, and you can't bring it back.",
                comment: "Under the title of the Cards window's question before it deletes a card.")
        } else {
            Text(
                "Their review logs go too, and you can't bring them back.",
                comment: "Under the title of the Cards window's question before it deletes several cards.")
        }
    }
}

private typealias SidebarItem = CardsWindowState.SidebarItem

/// A folder's row in the sidebar (ADR 0052): its name, after Finder's
/// folder symbol, with how many of its decks' cards are due, grayed while
/// every deck in it is, with its menu on a right click, Rename… and Delete
/// Folder…; and its decks under a disclosure triangle, open or closed as the
/// window remembers it, each titled by its name past the folder. Choosing it
/// lists its decks' cards. Lucas drops a deck on it, which moves into it; a
/// folder isn't dragged.
private struct FolderBranch: View {
    let folder: CardsWindowState.FolderRow
    @Binding var state: CardsWindowState

    var body: some View {
        DisclosureGroup(
            isExpanded: Binding(
                get: { state.isFolderOpen(folder.name) }, set: { state.setFolderOpen($0, folder.name) })
        ) {
            ForEach(folder.decks) { deck in
                DeckRowView(row: deck, state: $state)
            }
        } label: {
            Label {
                Text(verbatim: folder.name)
            } icon: {
                Image(systemName: CardGroup.folder(folder.name).symbol)
            }
            .badge(folder.counts.due)
            .opacity(folder.isGrayed ? 0.5 : 1)
            .takingSidebarDrops { dragged, _ in state.drop(dragged, onFolder: folder.name) }
            .tag(folder.item)
            .contextMenu {
                if let menu = state.menu(forFolder: folder.name) {
                    FolderMenuItems(menu: menu, state: $state)
                }
            }
        }
    }
}

/// The bar above the grid while the sidebar chose a folder (ADR 0052), and
/// above its Statistics (ADR 0060): the folder's name, after Finder's folder
/// symbol, Statistics, tinted green, which turns the window's switch to
/// Statistics on the folder and back (`StatisticsBarButton`, #690), and the
/// Actions menu, which holds the folder's menu, as its row's context menu in
/// the sidebar does. It's the keyboard's way to that menu, as `DeckBar` is a
/// deck's: the arrow keys choose the folder in the sidebar, Tab goes on to
/// Statistics and the Actions menu while Keyboard navigation is on in System
/// Settings, and Space presses the button or opens the menu.
private struct FolderBar: View {
    let menu: CardsWindowState.FolderMenu
    @Binding var state: CardsWindowState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Label {
                    Text(verbatim: menu.folder)
                } icon: {
                    Image(systemName: CardGroup.folder(menu.folder).symbol)
                }
                .lineLimit(1)
                .truncationMode(.middle)
                // Its whole name, which a narrow pane may cut short.
                .help(Text(verbatim: menu.folder))
                Spacer()
                StatisticsBarButton(group: .folder(menu.folder), state: $state)
                Menu {
                    FolderMenuItems(menu: menu, state: $state)
                } label: {
                    Text(
                        "Actions",
                        comment: """
                            A menu button of the Cards window, above the grid while the sidebar chose a deck or a \
                            folder: its menu, as on its row in the sidebar.
                            """
                    )
                    .scaledFont(.body)
                }
                .fixedSize()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            Divider()
        }
        .background(.bar)
    }
}

/// The items of a folder's menu, on its row in the sidebar and in the
/// Actions menu above the grid, as the state lists them
/// (`CardsWindowState.FolderMenu.items`): Rename…, which opens the rename
/// sheet on its name, Statistics…, which does what the folder's bar's
/// Statistics does (ADR 0060), and Delete Folder…, which asks first.
struct FolderMenuItems: View {
    let menu: CardsWindowState.FolderMenu
    @Binding var state: CardsWindowState

    var body: some View {
        ForEach(menu.items, id: \.self) { item in
            switch item {
            case .rename:
                Button {
                    state.askToRenameFolder(menu.folder)
                } label: {
                    Text(
                        "Rename…",
                        comment: """
                            An item of a folder's menu in the Cards window, on its row in the sidebar or in the \
                            Actions menu above the grid: it asks for the folder's new name, which its decks move to.
                            """)
                }
            case .statistics:
                Button {
                    state.chooseStatistics(of: .folder(menu.folder))
                } label: {
                    Text(
                        "Statistics…",
                        comment: """
                            An item of a folder's menu in the Cards window, on its row in the sidebar or in the \
                            Actions menu above the grid: it turns the window's switch to Statistics on the folder, \
                            with the numbers of its decks' cards, or back to Cards while it's there.
                            """)
                }
            case .delete:
                Button {
                    state.askToDeleteFolder(menu.folder)
                } label: {
                    Text(
                        "Delete Folder…",
                        comment: """
                            An item of a folder's menu in the Cards window, on its row in the sidebar or in the \
                            Actions menu above the grid: it asks whether to delete the folder, which leaves its decks \
                            out of any, deleting none.
                            """)
                }
            }
        }
    }
}

/// A deck's row in the sidebar, in a folder or in none, its title, its name
/// past its folder, after its emoji and its symbol in its color, with how
/// many of its cards are due, grayed while it's set aside, with the deck's
/// menu on a right click, and a line under its title that says how far it is
/// and when it's all met (#491). Lucas drags it, unless it's Default, onto a
/// folder's row, another deck's or the Your Decks title, and drops cards and
/// decks on it, as the state takes them.
private struct DeckRowView: View {
    let row: CardsWindowState.DeckRow
    @Binding var state: CardsWindowState

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: row.shownTitle)
                if let line = row.line {
                    // Its finish date is what the line is for: a second line,
                    // not an ellipsis, in a narrow sidebar.
                    Text(verbatim: line.text)
                        .scaledFont(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } icon: {
            row.deck.symbol
        }
        .badge(row.counts.due)
        .opacity(row.isGrayed ? 0.5 : 1)
        .takingSidebarDrops { dragged, adding in state.drop(dragged, onDeck: row.id, adding: adding) }
        .dragging(row.isDraggable ? .deck(row.id) : nil)
        .tag(row.item)
        .contextMenu {
            if let menu = state.menu(forDeck: row.id) {
                DeckMenuItems(menu: menu, state: $state)
            }
        }
    }
}

extension CardsWindowState.DeckRow.Line {
    /// What a deck's row says under its title in the sidebar, as the state
    /// words it, and as the mock's `deckStatus` does: "9 of 14 · on track for
    /// early December", "Next · on track for mid-December", "Met them all ·
    /// 14 cards in 9 days".
    var text: String {
        switch self {
        case .noCards:
            Deck.noCardsYet
        case .setAside(let met, let total):
            String(
                localized: "Set aside · \(met) of \(total) met",
                comment: "Under a set-aside deck's name in the Cards window's sidebar: how many of its cards are met.")
        case .metThemAll(let cards, let days?):
            String(
                localized: "Met them all · \(cards) cards in \(days) days",
                comment: """
                    Under a deck's name in the Cards window's sidebar: every card of the deck is met, with how many \
                    cards it has, and in how many days, from the day its first card came in to the day its last was \
                    met.
                    """)
        case .metThemAll(_, nil):
            String(
                localized: "Met them all",
                comment: "Under a deck's name in the Cards window's sidebar: every card of the deck is met.")
        case .first(let met, let total, let finish):
            String(
                localized: "\(met) of \(total) · on track for \(finish.text)",
                comment: """
                    Under the name of the deck new cards come from now, in the Cards window's sidebar: how many of \
                    its cards are met, and when they'll all be.
                    """)
        case .next(let finish):
            String(
                localized: "Next · on track for \(finish.text)",
                comment: """
                    Under the name of a deck that waits its turn in the queue of new cards, in the Cards window's \
                    sidebar: when its cards will all be met.
                    """)
        case .progress(let met, let total):
            String(
                localized: "\(met) of \(total)",
                comment: "Under a deck's name in the Cards window's sidebar: how many of its cards are met.")
        }
    }
}

/// The row of one of Ficha's decks in the sidebar's Ficha's Decks section:
/// its emoji before its name, and the deck symbol, as a deck's row in Your
/// Decks, with how many cards it brings under its name, smaller and secondary.
private struct FichaDeckRow: View {
    let file: FichaDeckFile

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: [file.emoji, file.deck.shownName].compactMap(\.self).joined(separator: " "))
                FichaDeckCardCount(file: file)
                    .scaledFont(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: CardGroup.deck(file.deck.name).symbol)
        }
    }
}

/// How many cards one of Ficha's decks brings, under its name in the
/// sidebar and on its tile where the window shows its folder: "30 cards".
private struct FichaDeckCardCount: View {
    let file: FichaDeckFile

    var body: some View {
        Text(
            "\(file.cardCount) cards",
            comment: """
                Under the name of one of Ficha's decks in the Cards window's sidebar, and on its tile while the \
                window shows its folder: how many cards it brings.
                """)
    }
}

/// One of Ficha's folders in the sidebar's Ficha's Decks section (#645),
/// drawn as `FolderBranch` draws one of the user's: a disclosure, open at
/// first, Finder's folder symbol and its name, after its first deck's
/// emoji, since a folder has none of its own, with its decks the user
/// hasn't added under it. It opens and closes apart from Your Decks'
/// folders, since one of the user's may have its name.
private struct FichaFolderBranch: View {
    let folder: CardsWindowState.FichaFolder
    @Binding var state: CardsWindowState

    var body: some View {
        DisclosureGroup(
            isExpanded: Binding(
                get: { state.isFichaFolderOpen(folder.name) }, set: { state.setFichaFolderOpen($0, folder.name) })
        ) {
            ForEach(folder.decks, id: \.deck) { file in
                FichaDeckRow(file: file)
                    .tag(SidebarItem.fichaDeck(file.deck))
            }
        } label: {
            Label {
                Text(verbatim: [folder.emoji, folder.name].compactMap(\.self).joined(separator: " "))
            } icon: {
                Image(systemName: CardGroup.folder(folder.name).symbol)
            }
            .tag(folder.item)
        }
    }
}

/// One of Ficha's decks as a tile where the window shows its folder (#645):
/// its emoji, its name past the folder and how many cards it brings, a
/// button, which Tab reaches as every button, that chooses the deck in the
/// sidebar.
private struct FichaDeckTile: View {
    let file: FichaDeckFile
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 6) {
                if let emoji = file.emoji {
                    Text(verbatim: emoji)
                        .scaledFont(size: 28)
                }
                Text(verbatim: file.deck.shownName)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                FichaDeckCardCount(file: file)
                    .scaledFont(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

extension KeyEquivalent {
    /// The Delete key, ⌫, as macOS says it types: U+007F. A button's shortcut
    /// takes a key only as its event spells it, and SwiftUI's own `.delete` is
    /// U+0008, so ⌘⌫ never reached Delete… with it in `make render`, which
    /// makes keys as the keyboard does.
    static let deleteKey = KeyEquivalent("\u{7F}")
}

extension View {
    /// The view, dimmed and taking no clicks while `isWaiting`: the sidebar
    /// and the middle pane, or Statistics beside the card's place, while
    /// Lucas edits a card.
    func waiting(while isWaiting: Bool) -> some View {
        disabled(isWaiting)
            .opacity(isWaiting ? 0.5 : 1)
    }
}
