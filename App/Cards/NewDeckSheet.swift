import FichaCore
import FichaData
import SwiftUI

extension View {
    /// The New Deck sheet over the view while the window `state` runs asks
    /// for a new deck's name for the Deck field of `fields`, the card form
    /// or the editor. Its OK writes nothing, so no alert goes over it.
    func newDeckSheet(for fields: CardsWindowState.CardFields, _ state: Binding<CardsWindowState>) -> some View {
        newDeckSheet(asking: .newDeck(fields), state, failure: .constant(nil))
    }

    /// The New Deck sheet over the view while the window `state` runs asks
    /// for a new deck's name after New Deck… in the sidebar, whose Create
    /// makes the deck, with no How fast? after it, and which says where the
    /// deck goes in the queue, with Put it first, while a deck with new cards
    /// is ahead of it (#662), with `failure` as the alert over it.
    func makeDeckSheet(_ state: Binding<CardsWindowState>, failure: Binding<Failure?>) -> some View {
        newDeckSheet(asking: .makeDeck, state, failure: failure)
    }

    /// The New Folder sheet over the view while the window `state` runs asks
    /// for a new folder's name and its first deck's after New Folder… in the
    /// sidebar, whose OK makes the deck in the folder, with `failure` as the
    /// alert over it (ADR 0052).
    func makeFolderSheet(_ state: Binding<CardsWindowState>, failure: Binding<Failure?>) -> some View {
        sheet(
            isPresented: Binding(
                get: { state.wrappedValue.question == .makeFolder },
                set: { if !$0 { state.wrappedValue.cancelQuestion() } })
        ) {
            NewFolderNames { folder, deck in
                state.wrappedValue.newFolderEntry(folder: folder, deck: deck)
            } choose: { folder, deck in
                state.wrappedValue.chooseNewFolder(folder: folder, deck: deck)
            } cancel: {
                state.wrappedValue.cancelQuestion()
            }
            .padding(20)
            .scaledFrame(width: 360)
            .failureAlert(failure)
        }
    }

    /// The New Deck sheet over the view while the window `state` runs asks
    /// `question`, with `failure` as the alert over it.
    private func newDeckSheet(
        asking question: CardsWindowState.Question, _ state: Binding<CardsWindowState>, failure: Binding<Failure?>
    ) -> some View {
        sheet(
            isPresented: Binding(
                get: { state.wrappedValue.question == question },
                set: { if !$0 { state.wrappedValue.cancelQuestion() } })
        ) {
            NewDeckName(
                entry: { name in state.wrappedValue.newDeckEntry(name) },
                choose: { name in state.wrappedValue.chooseNewDeck(name) },
                cancel: { state.wrappedValue.cancelQuestion() },
                place: state.wrappedValue.newDeckSheet,
                putFirst: { isFirst in state.wrappedValue.putNewDeckFirst(isFirst) }
            )
            .padding(20)
            .scaledFrame(width: 360)
            .failureAlert(failure)
        }
    }
}

/// A new deck's name, after New Deck…: in the New Deck sheet a card's Deck
/// field opens, in the card form or the editor, where OK puts the deck in the
/// field, for Add or Save to make it; in the New Deck sheet the sidebar
/// opens, where Create makes the deck, and which says where it goes in the
/// queue, with Put it first, while a deck with new cards is ahead of it
/// (#662); in the Change Deck sheet, in its list's place, where OK lists the
/// deck there, chosen, for Move to make it. The sheet says nothing of
/// folders, which New Folder… makes, though a name with “::” still puts the
/// deck in one, as Rename… does (ADR 0052). Return chooses OK or Create, and
/// Escape Cancel. OK stays off while the name is blank, and refuses one
/// whose top level is Default's, which it says under the field.
/// `CardsWindowState` decides what OK takes, and where the deck goes
/// (`CardsWindowDecks.swift`).
struct NewDeckName: View {
    /// What OK makes of what the name field holds, or nil while the window
    /// asks for no new deck's name.
    let entry: (_ name: String) -> CardsWindowState.NewDeckEntry?
    /// OK, with what the name field holds.
    let choose: (_ name: String) -> Void
    /// Cancel.
    let cancel: () -> Void
    /// Where the deck goes in the queue, and whether Put it first is ticked,
    /// in the New Deck sheet the sidebar opens, whose button makes the deck,
    /// so it says Create, as the state's `newDeckSheet` is there; nil
    /// elsewhere.
    var place: CardsWindowState.NewDeckSheet?
    /// Ticks Put it first, or unticks it.
    var putFirst: (Bool) -> Void = { _ in }
    @State private var name = ""
    /// The last `place` the sheet showed, which it keeps while it closes,
    /// once Create or Cancel has cleared the state's, so its button doesn't
    /// turn to OK, nor Put it first leave, on the way out.
    @State private var lastPlace: CardsWindowState.NewDeckSheet?
    @FocusState private var isNameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(
                "New Deck",
                comment: """
                    The title of the Cards window's sheet that names a new deck, after New Deck…, or of the Change \
                    Deck sheet while it names one.
                    """
            )
            .scaledFont(.headline)
            TextField(
                String(
                    localized: "Name",
                    comment:
                        "The field of the Cards window's sheet that names a new deck, or of the Change Deck sheet while it names one."
                ),
                text: $name
            )
            .textFieldStyle(.roundedBorder)
            .focused($isNameFocused)
            // A focused text field keeps Return from reaching the default
            // button.
            .onSubmit(submit)
            // Once the view is up, after the update that showed it, as the
            // Change Deck sheet's list takes it.
            .task {
                isNameFocused = true
            }
            if case .refused(let error)? = entry(name) {
                Text(error.localizedDescription)
                    .scaledFont(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let place = shownPlace, place.offersPutItFirst {
                WhereItGoes(decksAhead: place.decksAhead, putsFirst: place.putsFirst, putFirst: putFirst)
            }
            HStack {
                Spacer()
                Button("Cancel", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button(action: submit) {
                    if shownPlace != nil {
                        Text(
                            "Create",
                            comment: """
                                The button of the Cards window's New Deck sheet, after New Deck… in the sidebar: \
                                makes the deck.
                                """)
                    } else {
                        Text("OK")
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canChoose)
            }
        }
        .onChange(of: place, initial: true) {
            if let place {
                lastPlace = place
            }
        }
    }

    /// Where the deck goes, as the state says while the sheet asks, or as it
    /// last said while the sheet closes.
    private var shownPlace: CardsWindowState.NewDeckSheet? {
        place ?? lastPlace
    }

    /// Whether OK takes what the name field holds.
    private var canChoose: Bool {
        guard case .name? = entry(name) else { return false }
        return true
    }

    /// Chooses the name, unless OK doesn't take it.
    private func submit() {
        guard canChoose else { return }
        choose(name)
    }
}

/// A new folder's name and its first deck's, after New Folder… in the
/// sidebar, in the New Folder sheet, where OK makes the deck in the folder,
/// as a folder is there only while a deck is in it (ADR 0052). Return
/// chooses OK, and Escape Cancel. OK stays off while either name is blank,
/// and refuses a folder's name with “::” or one of Default's names, which it
/// says under the fields. `CardsWindowState` decides what OK takes
/// (`CardsWindowDecks.swift`).
struct NewFolderNames: View {
    /// What OK makes of what the two fields hold, or nil while the window
    /// asks for no new folder.
    let entry: (_ folder: String, _ deck: String) -> CardsWindowState.NewDeckEntry?
    /// OK, with what the two fields hold.
    let choose: (_ folder: String, _ deck: String) -> Void
    /// Cancel.
    let cancel: () -> Void
    @State private var folder = ""
    @State private var deck = ""
    @FocusState private var isFolderFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(
                    "New Folder",
                    comment: "The title of the Cards window's sheet that makes a folder, after New Folder…."
                )
                .scaledFont(.headline)
                Text(
                    "A folder holds decks. Name its first one too.",
                    comment: """
                        Under the title of the Cards window's sheet that makes a folder, which is there only while a \
                        deck is in it: so the sheet asks for its first deck's name too.
                        """
                )
                .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            TextField(
                String(
                    localized: "Folder",
                    comment: "The first field of the Cards window's sheet that makes a folder: the folder's name."),
                text: $folder
            )
            .textFieldStyle(.roundedBorder)
            .focused($isFolderFocused)
            // A focused text field keeps Return from reaching the default
            // button.
            .onSubmit(submit)
            .task {
                isFolderFocused = true
            }
            TextField(
                String(
                    localized: "First deck",
                    comment: """
                        The second field of the Cards window's sheet that makes a folder: the name of the deck it \
                        makes in it.
                        """),
                text: $deck
            )
            .textFieldStyle(.roundedBorder)
            .onSubmit(submit)
            if case .refused(let error)? = entry(folder, deck) {
                Text(error.localizedDescription)
                    .scaledFont(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("OK", action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canChoose)
            }
        }
    }

    /// Whether OK takes what the fields hold.
    private var canChoose: Bool {
        guard case .name? = entry(folder, deck) else { return false }
        return true
    }

    /// Chooses the names, unless OK doesn't take them.
    private func submit() {
        guard canChoose else { return }
        choose(folder, deck)
    }
}
