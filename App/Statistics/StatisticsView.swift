import FichaCore
import FichaData
import SwiftUI

/// The Cards window's Statistics view (ADR 0058, ADR 0060), across the
/// grid's and the detail's place beside the sidebar, which picks All Decks,
/// a folder or a deck: under the bar of the deck or the folder chosen, or
/// All Decks', whose button reads Cards and leads back, and whose name leads
/// up a level (`bar`, ADR 0062), four numbers of what's picked, since
/// the first review in the log: the cards seen, the answers, the share
/// remembered, or a dash while there's none, and the days with an answer, by
/// Ficha's day. With no review yet, a line under them says they fill in as
/// the user answers cards. Under them, the calendar of a year, January to
/// December, with buttons that step it (`StatisticsCalendarView`, #686), and
/// under it, side by side, Hardest cards, the five forgotten most, with Show
/// All, which shows the list of every card in their place, and the calendar's
/// (`StatisticsHardestCards`, `StatisticsList`, #683), and the card the user
/// chose in either, as the Cards view's detail shows its own, with its
/// actions (`detail`, #688), in a place whose divider drags, as the state
/// says (`BesideTheCard`, #700). A double click on a card's row, or Return on it,
/// goes to it in the Cards view, in its deck. `CardsWindowState` decides what
/// Statistics shows (`CardsWindowState.statistics`) and reads it with the
/// window, and the view draws it, at the app's size (ADR 0056), where what
/// doesn't fit scrolls. While a card is edited, all but its place waits.
/// The calendar and Hardest cards take the keyboard on Tab, and on a click,
/// as their docs say: the calendar's arrow keys move through its days, and
/// Hardest cards' up and down arrows move the choice; Show All's table's
/// arrow keys move its selection.
struct StatisticsView<Bar: View, Detail: View>: View {
    @Binding var state: CardsWindowState
    /// The bar of the deck or the folder chosen, or All Decks' bar.
    let bar: Bar
    /// The card chosen, as the Cards view's detail shows it.
    let detail: Detail
    @Environment(\.appSize) private var appSize
    /// The height of the numbers and the calendar, as they're laid out, which
    /// Hardest cards and the card chosen take what's left of.
    @State private var topHeight: CGFloat = 0

    /// The least height of Hardest cards and the card chosen, at 100%, under
    /// which the whole view scrolls.
    private static var leastLowerHeight: CGFloat { 300 }
    /// The margin around Statistics, at 100%.
    private static var margin: CGFloat { 20 }

    init(state: Binding<CardsWindowState>, @ViewBuilder bar: () -> Bar, @ViewBuilder detail: () -> Detail) {
        _state = state
        self.bar = bar()
        self.detail = detail()
    }

    private var statistics: StatisticsState {
        state.statistics
    }

    /// Whether a card is edited, in the card's place, while all else waits.
    private var isEditing: Bool {
        state.editing != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            bar
                .waiting(while: isEditing)
            if statistics.showsAll {
                BesideTheCard(state: $state, neighborAtLeast: listLeastWidth) {
                    list
                        .waiting(while: isEditing)
                } card: {
                    detail
                }
            } else {
                overview
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// The numbers and the calendar, and under them Hardest cards beside the
    /// card chosen, which take the height left, and no less than
    /// `leastLowerHeight`, past which the whole scrolls.
    private var overview: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    top
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.size.height
                        } action: { height in
                            topHeight = height
                        }
                        .waiting(while: isEditing)
                    BesideTheCard(state: $state) {
                        ScrollView {
                            StatisticsHardestCards(
                                hardest: statistics.hardest, chosenID: state.chosenInStatistics,
                                choose: { state.chooseInStatistics($0) },
                                moveChoice: { state.moveChoiceInHardest(forward: $0) },
                                showAll: { state.showAllInStatistics(true) },
                                open: { state.openInCards($0) }
                            )
                            .padding(.trailing, scaled(16))
                        }
                        .waiting(while: isEditing)
                    } card: {
                        detail
                    }
                    .frame(height: lowerHeight(in: proxy.size.height))
                }
                .padding([.horizontal, .top], scaled(Self.margin))
            }
        }
    }

    /// The height Hardest cards and the card chosen take in a view `height`
    /// tall: what the numbers and the calendar leave, at least
    /// `leastLowerHeight` at the app's size.
    private func lowerHeight(in height: CGFloat) -> CGFloat {
        max(height - topHeight - 16 - scaled(Self.margin), scaled(Self.leastLowerHeight))
    }

    /// The four numbers, the line while there's no review, what failed, and
    /// the calendar.
    private var top: some View {
        VStack(alignment: .leading, spacing: 16) {
            StatisticsNumbersRow(numbers: statistics.numbers)
            if statistics.hasNoReview {
                Text(
                    "These fill in as you answer cards.",
                    comment: """
                        A line under Statistics' four numbers while what the sidebar picked, all decks, a folder or a \
                        deck, has no answer yet, so each number is zero.
                        """
                )
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            if let failure = statistics.failure {
                Text(failure.localizedDescription)
                    .scaledFont(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            StatisticsCalendarView(
                calendar: statistics.reviewCalendar, year: statistics.year,
                offersYearSteps: statistics.offersYearSteps, stepsBack: statistics.stepsBack,
                stepsForward: statistics.stepsForward, stepYear: { state.stepStatisticsYear(forward: $0) },
                ringed: statistics.ringed, ring: { state.ringInStatistics($0) },
                startRing: { state.startStatisticsRing() }, moveRing: { state.moveStatisticsRing($0) })
        }
    }

    /// Show All's list of every card of what's picked, with Back above it.
    private var list: some View {
        StatisticsList(
            lines: statistics.lines, showsDecks: statistics.showsDecks, images: statistics.tileImages,
            readAt: statistics.readAt,
            selection: Binding(get: { state.chosenInStatistics }, set: { state.chooseInStatistics($0) }),
            back: { state.showAllInStatistics(false) }, open: { state.openInCards($0) }
        )
        .padding(scaled(Self.margin))
    }

    /// The least Show All's list takes beside the card, its columns whole
    /// at their least, with its margins.
    private var listLeastWidth: CGFloat {
        // Deck's least is its header's, so its names need no measuring.
        let columns = StatisticsTableColumns(decks: [], at: appSize)
        return columns.leastWidth(showsDecks: statistics.showsDecks) + 2 * scaled(Self.margin)
    }

    /// `points`, a length at 100%, at the app's size.
    private func scaled(_ points: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(points))
    }
}

/// What the card chosen in Statistics is beside, Hardest cards or Show All's
/// list, and the card's place at its trailing side, with the divider between
/// them, which drags, as the Cards view's detail's does, and over which the
/// pointer says so (ADR 0061, #700). The state gives the card's width for the
/// room the two share and keeps the width a drag gives it, beside each apart
/// (`StatisticsCardPlace`), within its limits. Like the system's split view,
/// the divider takes no keyboard; VoiceOver adjusts it, as AppKit's
/// split view's.
private struct BesideTheCard<Beside: View, Card: View>: View {
    @Binding var state: CardsWindowState
    /// The least what's beside the card needs, beyond the state's own.
    let neighborAtLeast: CGFloat
    let beside: Beside
    let card: Card
    @Environment(\.appSize) private var appSize
    @Environment(\.layoutDirection) private var layoutDirection

    /// How wide the divider takes the pointer, at every size.
    private static var dividerHitWidth: CGFloat { 9 }
    /// How wide the divider's line is, which the two don't share.
    private static var dividerWidth: CGFloat { 1 }
    /// How much VoiceOver's adjustment widens or narrows the card, at 100%.
    private static var adjustment: Double { 20 }

    init(
        state: Binding<CardsWindowState>, neighborAtLeast: CGFloat = 0, @ViewBuilder beside: () -> Beside,
        @ViewBuilder card: () -> Card
    ) {
        _state = state
        self.neighborAtLeast = neighborAtLeast
        self.beside = beside()
        self.card = card()
    }

    var body: some View {
        GeometryReader { proxy in
            let room = Double(max(proxy.size.width - Self.dividerWidth, 0))
            let width = state.statisticsCardWidth(in: room, at: appSize, neighborAtLeast: Double(neighborAtLeast))
            let frame = proxy.frame(in: .global)
            HStack(alignment: .top, spacing: 0) {
                beside
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                Divider()
                    .overlay {
                        handle(width: width, room: room, frame: frame)
                    }
                    .zIndex(1)
                card
                    .frame(width: CGFloat(width))
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
    }

    /// Where the divider takes the pointer: wider than its line, for a drag,
    /// with the pointer a split view's divider shows, in a view whose frame
    /// in the window is `frame`.
    private func handle(width: Double, room: Double, frame: CGRect) -> some View {
        Color.clear
            .frame(width: Self.dividerHitWidth)
            .contentShape(Rectangle())
            .pointerStyle(.columnResize)
            .gesture(drag(in: room, frame: frame))
            .accessibilityElement()
            .accessibilityLabel(
                Text(
                    "Width of the card chosen",
                    comment: """
                        What VoiceOver calls the divider beside the card chosen in Statistics, which widens or \
                        narrows the card's place.
                        """)
            )
            .accessibilityValue(Text(room > 0 ? width / room : 0, format: .percent.precision(.fractionLength(0))))
            .accessibilityAdjustableAction { direction in
                let step = appSize.scaled(Self.adjustment)
                switch direction {
                case .increment: give(width + step, in: room)
                case .decrement: give(width - step, in: room)
                @unknown default: break
                }
            }
    }

    /// Gives the card `width` in a room `room` wide, through the state.
    private func give(_ width: Double, in room: Double) {
        state.giveStatisticsCardWidth(width, in: room, at: appSize, neighborAtLeast: Double(neighborAtLeast))
    }

    /// The divider's drag, which gives the card the width from the pointer
    /// to the trailing edge of the view, whose frame in the window is
    /// `frame`, so the divider follows the pointer, with nothing to keep
    /// between a drag's moves. The drag is read in the window's space, which
    /// stays still as the divider moves; that space keeps the screen's
    /// sides, so the trailing edge is its right one, and its left one in a
    /// right-to-left layout.
    private func drag(in room: Double, frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { drag in
                let x = drag.location.x
                let width = layoutDirection == .leftToRight ? frame.maxX - x : x - frame.minX
                give(Double(width), in: room)
            }
    }
}

/// Statistics' four numbers side by side, each big over its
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
                        In Statistics, under the number of cards answered at least once, in all decks, a \
                        folder or the deck picked.
                        """)
            } spoken: {
                Text(
                    "\(numbers.cardsSeen) cards seen",
                    comment: """
                        What VoiceOver says of Statistics' first number: the cards answered at least \
                        once, in all decks, a folder or the deck picked.
                        """)
            }
            StatisticsNumberTile {
                Text(numbers.reviews, format: .number)
            } name: {
                Text(
                    "Answers",
                    comment: """
                        In Statistics, under the number of times the user answered a card, in all decks, \
                        a folder or the deck picked.
                        """)
            } spoken: {
                Text(
                    "\(numbers.reviews) answers",
                    comment: """
                        What VoiceOver says of Statistics' second number: the times the user answered \
                        a card, in all decks, a folder or the deck picked.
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
                        In Statistics, under the share of answers to cards already met that weren't \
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
                        In Statistics, under the number of days the user answered a card, by Ficha's \
                        day, in all decks, a folder or the deck picked.
                        """)
            } spoken: {
                Text(
                    "\(numbers.days) days with an answer",
                    comment: """
                        What VoiceOver says of Statistics' fourth number: the days the user answered a \
                        card, by Ficha's day, in all decks, a folder or the deck picked.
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
                    What VoiceOver says of Statistics' third number, a dash, while no answer to a card \
                    already met counts for the share remembered.
                    """)
        }
        return Text(
            "\(share.formatted(.percent.precision(.fractionLength(0)))) remembered",
            comment: """
                What VoiceOver says of Statistics' third number: the share of answers to cards already \
                met that weren't Forgot, like “83% remembered”.
                """)
    }
}

/// One of Statistics' numbers: its value, big, over its name,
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
