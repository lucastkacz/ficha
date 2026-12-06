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
/// (`StatisticsCalendarView`, #682), and then Hardest cards, the five
/// forgotten most, with Show All, which shows the list of every card in
/// their place (`StatisticsHardestCards`, `StatisticsList`, #683). Beside
/// them, at the trailing side, the card the user chose in either, whole,
/// with Open in Cards (`StatisticsChosenCard`), which sets the card the
/// Cards window shows (`AppModel.cardToShowInCards`) and calls `openCards`.
/// `StatisticsState` decides what the window offers and shows, and the view
/// draws it. It reads again whenever the engine says the cards or
/// their review log changed, as when a review is logged, from the app or the
/// `ficha` CLI, and every minute, as the Cards window does, so Ficha's day
/// turning over shows; and it picks the deck a deck's Statistics… asks for
/// while it's open (`AppModel.deckToOpenStatisticsOn`). It draws at the
/// app's size (ADR 0056), within its screen, where what doesn't fit scrolls.
/// The pop-up takes the keyboard as any pop-up does: Tab, while macOS's
/// Keyboard navigation setting is on, and Space opens it; the calendar and
/// Hardest cards take it on Tab, and on a click, as their docs say: the
/// calendar's arrow keys move through its days, and Hardest cards' up and
/// down arrows move the choice; Show All's table's arrow keys move its
/// selection.
struct StatisticsView: View {
    let model: AppModel
    /// Opens the Cards window, or brings it forward, as Open in Cards does.
    let openCards: @MainActor () -> Void
    /// What the pop-up picked, the decks it offers, the numbers, the
    /// calendar, Hardest cards, the list and the card chosen.
    @State private var state: StatisticsState
    @Environment(\.appSize) private var appSize

    /// The width of the chosen card's place, at the trailing side, at 100%.
    private static let cardWidth: CGFloat = 340
    /// The most the chosen card's place grows, as a share of its width at
    /// 100%, while Show All's list shows, so the list keeps the room its
    /// five columns need at a large size.
    private static let cardGrowthBesideTheList: CGFloat = 1.25

    /// The content for the user's cards in `model`, opening with `state`, as
    /// `AppModel.openStatistics(on:)` read it, whose Open in Cards calls
    /// `openCards`.
    init(model: AppModel, state: StatisticsState, openCards: @escaping @MainActor () -> Void) {
        self.model = model
        self.openCards = openCards
        _state = State(initialValue: state)
    }

    /// The title of the window it's in, which the app and `make render` give
    /// it.
    static var windowTitle: String {
        String(localized: "Statistics", comment: "The Statistics window's title.")
    }

    /// The chosen card's width: grown with the app's size, but while the
    /// list shows, at most `cardGrowthBesideTheList` of its width at 100%.
    private var cardPlaceWidth: CGFloat {
        let grown = CGFloat(appSize.scaled(Self.cardWidth))
        guard state.showsAll else { return grown }
        return min(grown, Self.cardWidth * Self.cardGrowthBesideTheList)
    }

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if state.showsAll {
                    list
                } else {
                    overview
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            StatisticsChosenCard(chosen: state.chosenCard, images: state.chosenCardImages) {
                model.cardToShowInCards = state.openInCards
                openCards()
            }
            .frame(width: cardPlaceWidth)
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
        // Every minute too, so a window left open as Ficha's day turns
        // over moves its calendar to the new day, and its Back words with it.
        .task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(60))
                } catch {
                    return
                }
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

    /// The numbers, the calendar and Hardest cards, under the pop-up,
    /// scrolling where they don't fit.
    private var overview: some View {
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
                StatisticsCalendarView(
                    calendar: state.reviewCalendar, ringed: state.ringed, ring: { state.ring($0) },
                    startRing: { state.startRing() }, moveRing: { state.moveRing($0) })
                StatisticsHardestCards(
                    hardest: state.hardest, chosenID: state.chosenCard?.id, choose: { state.choose($0) },
                    moveChoice: { state.moveChoiceInHardest(forward: $0) }, showAll: { state.showAll(true) })
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Show All's list of every card of what's picked, with Back and the
    /// pop-up above it.
    private var list: some View {
        StatisticsList(
            lines: state.lines, showsDecks: state.showsDecks, images: state.tileImages,
            readAt: state.readAt,
            selection: Binding(get: { state.chosenCard?.id }, set: { state.choose($0) }),
            back: { state.showAll(false) }, picker: deckPicker
        )
        .padding(20)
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
        // Its title at the app's size, as a control takes no font from the
        // window's root.
        .scaledFont(.body)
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
                    // A dash as text, in the numbers' font, so the tile is
                    // as tall as the others and its name lines up with
                    // theirs; VoiceOver says the tile's sentence instead.
                    Text(verbatim: "–")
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
