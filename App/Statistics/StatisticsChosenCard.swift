import FichaCore
import FichaData
import SwiftUI

/// The card the user chose in the Statistics window, in Hardest cards or in
/// Show All's list, whole beside them (#683, ADR 0058): its front and its
/// back, with their pictures and their formatting, read-only, as the card of
/// one of Ficha's decks not added shows (`FichaDeckCardView`), so a bad
/// photo or a typo shows; and under it Open in Cards, which opens the Cards
/// window on the card's deck with the card selected, to fix it there. While
/// no card is chosen, it says how to choose one.
struct StatisticsChosenCard: View {
    let chosen: StatisticsState.CardLine?
    /// The images on the chosen card's sides, by name.
    let images: [ImageName: Result<Data, EngineError>]
    /// Opens the chosen card in the Cards window.
    let openInCards: () -> Void

    var body: some View {
        if let chosen {
            VStack(spacing: 0) {
                FichaDeckCardView(card: chosen.card, margin: 16, imageHeight: 220) { name in
                    images[name]
                }
                .id(chosen.id)
                Divider()
                HStack {
                    Spacer()
                    Button(action: openInCards) {
                        Text(
                            "Open in Cards",
                            comment: """
                                A button under the card the Statistics window shows whole: it opens the Cards window \
                                on the card's deck, with the card selected, to fix it there.
                                """)
                    }
                }
                .padding(12)
            }
        } else {
            ContentUnavailableView {
                Label {
                    Text(
                        "No card chosen",
                        comment: """
                            The Statistics window, beside Hardest cards or Show All's list, in place of a card shown \
                            whole, while the user hasn't chosen one.
                            """)
                } icon: {
                    Image(systemName: "rectangle.on.rectangle")
                }
            } description: {
                Text(
                    "Click a card to see it whole here.",
                    comment: """
                        The Statistics window, under “No card chosen”: a click on a card under Hardest cards, or in \
                        Show All's list, shows it whole there.
                        """)
            }
        }
    }
}
