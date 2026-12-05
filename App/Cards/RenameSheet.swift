import FichaCore
import FichaData
import SwiftUI

/// The sheet the Cards window opens from Rename… in a deck's menu or a
/// folder's, with one field for its name. For a deck, the field starts with
/// its whole name, the folder it's in and its name there joined by `::`, as
/// in "Idiomas::Inglés"; OK renames the deck alone, which also puts it in the
/// folder the name's first level names, or in none, and joins it with a deck
/// that already has the name, which keeps what it has of its own (ADR 0052).
/// For a folder, the field starts with its name; OK renames it, as each of
/// its decks' first level. OK refuses a blank name or one of Default's names,
/// and, for a folder, a name with `::`, and the sheet says why under the
/// field. A folder's new name that would join one of its decks with another
/// deck passes the field: OK tries it, and the engine's refusal shows as the
/// alert over the sheet, which stays. `CardsWindowState` decides what OK
/// takes.
struct RenameSheet: View {
    /// What the sheet renames.
    enum Renamed {
        /// A deck, by what it has of its own.
        case deck(Deck)
        /// A folder, by its name.
        case folder(String)
    }

    let renamed: Renamed
    /// What couldn't be saved, as the alert over the sheet says it.
    let failure: Binding<Failure?>
    /// What OK makes of what the field holds, or nil while the window asks
    /// about no name.
    let entry: (String) -> CardsWindowState.RenameEntry?
    /// OK, with what the field holds.
    let choose: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @FocusState private var fieldIsFocused: Bool

    init(
        _ renamed: Renamed, failure: Binding<Failure?>,
        entry: @escaping (String) -> CardsWindowState.RenameEntry?, choose: @escaping (String) -> Void
    ) {
        self.renamed = renamed
        self.failure = failure
        self.entry = entry
        self.choose = choose
        switch renamed {
        case .deck(let deck): _name = State(initialValue: deck.name)
        case .folder(let folder): _name = State(initialValue: folder)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                title
                    .scaledFont(.headline)
                explanation
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            TextField(
                String(
                    localized: "Name",
                    comment: "The field of the sheet that renames a deck, its whole name, or a folder, its name."),
                text: $name
            )
            .textFieldStyle(.roundedBorder)
            .focused($fieldIsFocused)
            // A focused text field keeps Return from reaching the default
            // button.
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
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("OK") {
                    submit()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(refusal != nil)
            }
        }
        .padding(20)
        .scaledFrame(width: 360)
        .onAppear {
            fieldIsFocused = true
        }
        .failureAlert(failure)
    }

    /// The sheet's title, with the deck's whole name or the folder's.
    private var title: Text {
        switch renamed {
        case .deck(let deck):
            Text(
                "Rename “\(Deck.shownName(deck.name))”",
                comment: "The title of the Cards window's sheet that renames a deck, with the deck's whole name.")
        case .folder(let folder):
            Text(
                "Rename the folder “\(folder)”",
                comment: "The title of the Cards window's sheet that renames a folder, with the folder's name.")
        }
    }

    /// What the sheet says under its title.
    private var explanation: Text {
        switch renamed {
        case .deck:
            Text(
                """
                Write “::” between a folder and the deck's name in it, as in “Idiomas::Inglés”. A name another deck \
                has joins the two.
                """,
                comment: "Under the title of the Cards window's sheet that renames a deck.")
        case .folder:
            Text(
                "Its decks move with it, each keeping its name in it.",
                comment: "Under the title of the Cards window's sheet that renames a folder.")
        }
    }

    /// Why OK refuses what the field holds, while it does.
    private var refusal: EngineError? {
        guard case .refused(let error)? = entry(name) else { return nil }
        return error
    }

    /// Renames the deck to what the field holds, unless OK refuses it.
    private func submit() {
        guard refusal == nil else { return }
        choose(name)
    }
}
