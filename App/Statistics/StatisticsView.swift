import FichaCore
import FichaData
import SwiftUI

/// The Statistics window's content (ADR 0058): at its top a pop-up that
/// picks All decks or one of the user's decks, by its whole name, and under
/// it four numbers of what's picked, since the first review in the log: the
/// cards seen, the answers, the share remembered, or a dash while there's
/// none, and the days with an answer, by Ficha's day. With no review yet, a
/// line under them says they fill in as the user answers cards. Under them,
/// the calendar of the days the user answered, its last 12 weeks
/// (`StatisticsCalendarView`, #682), and then the hardest cards (#683).
/// `StatisticsState` decides what the window offers and shows, and the view
/// draws it. It reads again whenever the engine says the cards or
/// their review log changed, as when a review is logged, from the app or the
/// `ficha` CLI, and picks the deck a deck's Statistics… asks for while it's
/// open (`AppModel.deckToOpenStatisticsOn`). It draws at the app's size (ADR
/// 0056), within its screen, where what doesn't fit scrolls. The pop-up
/// takes the keyboard as any pop-up does: Tab, while macOS's Keyboard
/// navigation setting is on, and Space opens it; the calendar takes it next,
/// and its arrow keys move through its days.
struct StatisticsView: View {
    let model: AppModel
    /// What the pop-up picked, the decks it offers, the numbers and the
    /// calendar.
    @State private var state: StatisticsState

    /// The content for the user's cards in `model`, opening with `state`, as
    /// `AppModel.openStatistics(on:)` read it.
    init(model: AppModel, state: StatisticsState) {
        self.model = model
        _state = State(initialValue: state)
    }

    /// The title of the window it's in, which the app and `make render` give
    /// it.
    static var windowTitle: String {
        String(localized: "Statistics", comment: "The Statistics window's title.")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                deckPicker
                StatisticsNumbersRow(numbers: state.numbers)
                if state.hasNoReview {
                    Text(
                        "These fill in as you answer cards.",
                        comment: """
                            A line under the Statistics window's four numbers while what its pop-up picked, all decks \
                            or one, has no answer yet, so each number is zero.
                            """
                    )
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                if let failure = state.failure {
                    Text(failure.localizedDescription)
                        .scaledFont(.callout)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                StatisticsCalendarView(calendar: state.reviewCalendar)
                // The hardest cards (#683) go here, under the calendar.
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Grown with the app's size, within its screen, where it scrolls.
        .frame(of: .statistics)
        .task {
            // Listening before reading, so no change falls in between.
            let changes = model.changes()
            state.read()
            for await _ in changes {
                state.read()
            }
        }
        // A deck's Statistics… in the Cards window, while the window is
        // open.
        .onChange(of: model.deckToOpenStatisticsOn) {
            if let deck = model.deckToOpenStatisticsOn {
                model.deckToOpenStatisticsOn = nil
                state.pick(.deck(deck))
            }
        }
        .sizedAsTheApp(model.size)
    }

    /// The pop-up: All decks, then the user's decks by their whole names, as
    /// the state offers them, its label said by VoiceOver alone.
    private var deckPicker: some View {
        Picker(selection: Binding(get: { state.picked }, set: { state.pick($0) })) {
            ForEach(state.pickable, id: \.self) { pick in
                title(of: pick)
                    .tag(pick)
            }
        } label: {
            Text(
                "Statistics of",
                comment: """
                    The label of the Statistics window's pop-up, which VoiceOver says: whose numbers the window \
                    shows, all decks or one.
                    """)
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
    }

    /// What the pop-up says for `pick`: All decks, or a deck's whole name,
    /// Default's from the String Catalog.
    private func title(of pick: StatisticsState.Pick) -> Text {
        switch pick {
        case .allDecks:
            Text(
                "All decks",
                comment: """
                    The first item of the Statistics window's pop-up, above the user's decks: the numbers of every \
                    card, each once.
                    """)
        case .deck(let name):
            Text(verbatim: Deck.shownName(name))
        }
    }
}

/// The Statistics window's four numbers side by side, each big over its
/// name, and each read by VoiceOver as one sentence, its words agreeing with
/// its count: the cards seen, the answers, the share remembered, or a dash
/// while no answer counts for it, and the days with an answer.
private struct StatisticsNumbersRow: View {
    let numbers: StatisticsNumbers

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            StatisticsNumberTile {
                Text(numbers.cardsSeen, format: .number)
            } name: {
                Text(
                    "Cards seen",
                    comment: """
                        In the Statistics window, under the number of cards answered at least once, in all decks or \
                        the deck picked.
                        """)
            } spoken: {
                Text(
                    "\(numbers.cardsSeen) cards seen",
                    comment: """
                        What VoiceOver says of the Statistics window's first number: the cards answered at least \
                        once, in all decks or the deck picked.
                        """)
            }
            StatisticsNumberTile {
                Text(numbers.reviews, format: .number)
            } name: {
                Text(
                    "Answers",
                    comment: """
                        In the Statistics window, under the number of times the user answered a card, in all decks \
                        or the deck picked.
                        """)
            } spoken: {
                Text(
                    "\(numbers.reviews) answers",
                    comment: """
                        What VoiceOver says of the Statistics window's second number: the times the user answered \
                        a card, in all decks or the deck picked.
                        """)
            }
            StatisticsNumberTile {
                if let share = numbers.rememberedShare {
                    Text(share, format: .percent.precision(.fractionLength(0)))
                } else {
                    Image(systemName: "minus")
                }
            } name: {
                Text(
                    "Remembered",
                    comment: """
                        In the Statistics window, under the share of answers to cards already met that weren't \
                        Forgot, or under a dash while there's none.
                        """)
            } spoken: {
                rememberedSpoken
            }
            StatisticsNumberTile {
                Text(numbers.days, format: .number)
            } name: {
                Text(
                    "Days",
                    comment: """
                        In the Statistics window, under the number of days the user answered a card, by Ficha's \
                        day, in all decks or the deck picked.
                        """)
            } spoken: {
                Text(
                    "\(numbers.days) days with an answer",
                    comment: """
                        What VoiceOver says of the Statistics window's fourth number: the days the user answered a \
                        card, by Ficha's day, in all decks or the deck picked.
                        """)
            }
        }
    }

    /// What VoiceOver says of the share remembered: the share, or that no
    /// answer counts for it yet.
    private var rememberedSpoken: Text {
        guard let share = numbers.rememberedShare else {
            return Text(
                "Remembered: no answer to count yet",
                comment: """
                    What VoiceOver says of the Statistics window's third number, a dash, while no answer to a card \
                    already met counts for the share remembered.
                    """)
        }
        return Text(
            "\(share.formatted(.percent.precision(.fractionLength(0)))) remembered",
            comment: """
                What VoiceOver says of the Statistics window's third number: the share of answers to cards already \
                met that weren't Forgot, like “83% remembered”.
                """)
    }
}

/// One of the Statistics window's numbers: its value, big, over its name,
/// small and gray, on a tile, one element for VoiceOver, which says
/// `spoken`.
private struct StatisticsNumberTile<Value: View>: View {
    let value: Value
    let name: Text
    let spoken: Text

    init(@ViewBuilder value: () -> Value, name: () -> Text, spoken: () -> Text) {
        self.value = value()
        self.name = name()
        self.spoken = spoken()
    }

    var body: some View {
        VStack(spacing: 2) {
            value
                .scaledFont(.title, weight: .bold)
                .monospacedDigit()
            name
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(.fill.quaternary, in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}
