import FichaCore
import FichaData
import SwiftUI

/// Photo credits…, at General's foot, after Privacy Policy (#610): a button
/// that opens the list of the photos of Ficha's decks in a sheet over
/// Settings, read from the decks' files in the app's bundle, at the app's
/// size (ADR 0056).
struct PhotoCreditsRow: View {
    let model: AppModel
    /// Whether the sheet with the list shows.
    @State private var isShowingCredits = false

    var body: some View {
        Button {
            isShowingCredits = true
        } label: {
            Text(
                "Photo credits…",
                comment: """
                    Settings, under General's About: the button that lists the photos of Ficha's decks, each with \
                    its author, its license and links to its page and its license.
                    """)
        }
        .sheet(isPresented: $isShowingCredits) {
            PhotoCreditsSheet(model: model)
        }
    }
}

/// The sheet Photo credits… opens, which reads Ficha's decks as it shows.
private struct PhotoCreditsSheet: View {
    let model: AppModel
    /// What the list shows, nil while the decks are read.
    @State private var credits: PhotoCredits?

    var body: some View {
        PhotoCreditsView(credits: credits)
            .task {
                if let read = await model.readFichaDecks() {
                    credits = PhotoCredits(read)
                }
            }
            .sizedAsTheApp(model.size)
    }
}

/// The list of the photos of Ficha's decks (#610), by deck, each with the
/// card it's on, its author, its license, which links to its deed, and a
/// link to its page on Wikimedia Commons. The links open in the browser, as
/// Privacy Policy's does: the list makes no connection of its own (ADR 0001,
/// ADR 0017). While the decks are read, it shows a spinner.
struct PhotoCreditsView: View {
    /// What it lists, nil while the decks are read.
    let credits: PhotoCredits?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Text("Photo credits", comment: "The title of the sheet that lists the photos of Ficha's decks.")
                .scaledFont(.headline)
                .padding()
            Divider()
            if let credits {
                List {
                    ForEach(credits.decks, id: \.deck) { deck in
                        Section {
                            ForEach(Array(deck.credits.enumerated()), id: \.offset) { _, credit in
                                PhotoCreditRow(credit: credit)
                            }
                        } header: {
                            TextAsItReads([deck.emoji, deck.deck.shownName].compactMap { $0 }.joined(separator: " "))
                        }
                    }
                    ForEach(credits.unreadable, id: \.deck) { unreadable in
                        Text(unreadable.error.localizedDescription)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            HStack {
                Spacer()
                Button("OK") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        // As tall as Settings at its shortest at any size, so it never runs
        // past it, and as wide as the app's size grows it, within its screen
        // (`SizedWindow.size(at:within:)`): the list scrolls.
        .frame(of: .photoCredits)
    }
}

/// One photo in the list: the card it's on, its author, its license, linked
/// to its deed when it has one, and its page on Wikimedia Commons.
private struct PhotoCreditRow: View {
    let credit: PhotoCredit

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            TextAsItReads(credit.card)
                .scaledFont(.body, weight: .medium)
            TextAsItReads(credit.author)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                license
                if let page = credit.page {
                    Link(destination: page) {
                        Text(
                            "Wikimedia Commons",
                            comment: """
                                In Settings' Photo credits, the link to a photo's page on Wikimedia Commons, where it \
                                comes from.
                                """)
                    }
                }
            }
            .scaledFont(.callout)
        }
        .padding(.vertical, 2)
    }

    /// The photo's license by its name, linked to its deed when it has one.
    @ViewBuilder
    private var license: some View {
        if let deed = credit.license.deed {
            Link(destination: deed) {
                licenseName
            }
        } else {
            licenseName
        }
    }

    /// The license's name, as its credit names it, but the public domain's,
    /// which the credit names in Spanish.
    private var licenseName: Text {
        switch credit.license {
        case .creativeCommons(let name), .unknown(let name): Text(verbatim: name)
        case .cc0: Text(verbatim: "CC0")
        case .publicDomain:
            Text("Public domain", comment: "In Settings' Photo credits, a photo's license: in the public domain.")
        }
    }
}
