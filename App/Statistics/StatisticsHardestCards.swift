import FichaData
import SwiftUI

/// Hardest cards, under the Statistics window's calendar (#683, ADR 0058):
/// the five cards of what's picked forgotten most, the most first, each its
/// name and how many times it was forgotten, "forgot 6×", fewer when fewer
/// were, and "Nothing forgotten yet." in their place when none was, as the
/// state lists them (`StatisticsState.hardest`); and Show All, beside the
/// title, which shows the list of every card in the window's place. A click
/// on a card chooses it, which the window shows whole beside them; the five
/// take the keyboard as a whole, on Tab or on a click, and then the up and
/// down arrows move the choice
/// (`StatisticsState.moveChoiceInHardest(forward:)`). A card's name reads
/// as it's written, from its side (`TextAsItReads`).
struct StatisticsHardestCards: View {
    let hardest: [StatisticsState.CardLine]
    /// The card chosen, in the five or in the list, which the five show
    /// chosen while they hold it.
    let chosenID: Int64?
    /// Chooses a card, by its id.
    let choose: (Int64) -> Void
    /// Moves the choice to the next card, or to the one before when it's
    /// false.
    let moveChoice: (Bool) -> Void
    /// Shows the list of every card in the window's place.
    let showAll: () -> Void
    @FocusState private var hasKeyboard: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Hardest cards", comment: "The title of the Statistics window's five cards forgotten most.")
                    .scaledFont(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: showAll) {
                    Text(
                        "Show All",
                        comment: """
                            A button of the Statistics window, beside Hardest cards: it shows the list of every card \
                            of what's picked, with their numbers, in the window's place.
                            """
                    )
                    .scaledFont(.body)
                }
            }
            if hardest.isEmpty {
                Text(
                    "Nothing forgotten yet.",
                    comment: """
                        In the Statistics window, under Hardest cards, in place of the cards forgotten most, while \
                        no card of what's picked was forgotten.
                        """
                )
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 2) {
                    ForEach(hardest) { line in
                        row(line)
                    }
                }
                .focusable(interactions: .edit)
                .focused($hasKeyboard)
                .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                    moveChoice(press.key == .downArrow)
                    return .handled
                }
                .accessibilityElement(children: .contain)
            }
        }
    }

    /// The row of `line`: its name, and how many times it was forgotten,
    /// on the accent color while it's chosen.
    private func row(_ line: StatisticsState.CardLine) -> some View {
        let isChosen = line.id == chosenID
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            TextAsItReads(line.name)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(
                "forgot \(line.forgot)×",
                comment: """
                    In the Statistics window, beside a card's name under Hardest cards: how many times the user \
                    forgot it, like “forgot 6×”.
                    """
            )
            .monospacedDigit()
            .foregroundStyle(isChosen ? AnyShapeStyle(Color.white) : AnyShapeStyle(.secondary))
        }
        .scaledFont(.body)
        .foregroundStyle(isChosen ? AnyShapeStyle(Color.white) : AnyShapeStyle(.primary))
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(
            isChosen ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.clear), in: .rect(cornerRadius: 6)
        )
        .contentShape(.rect)
        .onTapGesture {
            choose(line.id)
            hasKeyboard = true
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction {
            choose(line.id)
        }
    }
}
