import FichaCore
import FichaData
import SwiftUI

/// Show All's list in the Statistics window (#683, ADR 0058), in the place
/// of its numbers, calendar and Hardest cards, with Back, which shows them
/// again, ⌘[ too, and the window's pop-up, which filters it: a table, a row
/// a card of what's picked, with the small picture of its front, when it has
/// one, and its name, its deck, in All decks alone, how many times it was
/// seen, both ways, how many of those it was forgotten, and when it's back,
/// in the words a card's detail in the Cards window uses, or that it's new,
/// flagged or set aside (`StatisticsState.CardLine.Back`), which sorts in
/// the state's order (`StatisticsState.CardLine.BackOrder`). It opens
/// sorted by Forgot, the most first, in the order the state gives
/// (`StatisticsState.lines`); a click on a column's title sorts by it, and
/// again the other way, an order the view keeps, as `CODING_STANDARDS.md`'s
/// Layers has it, sorting stably, so rows alike keep the state's order. A
/// click on a row, or the arrow keys, choose its card, which the window
/// shows whole beside the list.
struct StatisticsList<DeckPicker: View>: View {
    let lines: [StatisticsState.CardLine]
    /// Whether the list has a Deck column: in All decks.
    let showsDecks: Bool
    /// What reads the small pictures of the cards' fronts.
    let images: CardsWindowState.TileImages
    /// When the window last read the cards.
    let readAt: Date
    /// The card chosen, by its id, which the list selects.
    let selection: Binding<Int64?>
    /// Shows the numbers, the calendar and Hardest cards again.
    let back: () -> Void
    /// The window's pop-up, beside Back.
    let picker: DeckPicker
    /// The order the user sorted the list by: Forgot, the most first, as it
    /// opens.
    @State private var sortOrder = [KeyPathComparator(\StatisticsState.CardLine.forgot, order: .reverse)]
    /// The thumbnails of the rows' pictures, kept as the Cards window's grid
    /// keeps its tiles'.
    @State private var thumbnails = TileThumbnails()
    /// The app's size, which the table's cells draw at.
    @Environment(\.appSize) private var appSize

    /// A picture's width beside a card's name at 100%, a 4:3 tile.
    private static let pictureWidth: CGFloat = 32

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button(action: back) {
                    Label {
                        Text(
                            "Back",
                            comment: """
                                A button of the Statistics window's list of every card, Show All's: back to the \
                                numbers, the calendar and Hardest cards.
                                """)
                    } icon: {
                        Image(systemName: "chevron.backward")
                    }
                }
                .keyboardShortcut("[", modifiers: .command)
                picker
            }
            let columns = StatisticsTableColumns(at: appSize)
            Table(lines.sorted(using: sortOrder), selection: selection, sortOrder: $sortOrder) {
                TableColumn(Text(columns.card.header), value: \.name) { line in
                    nameCell(line)
                }
                .width(fitting: columns.card)
                if showsDecks {
                    TableColumn(Text(columns.deck.header), value: \.card.deck) { line in
                        Text(Deck.shownName(line.card.deck))
                    }
                    .width(fitting: columns.deck)
                }
                TableColumn(Text(columns.seen.header), value: \.seen) { line in
                    Text(line.seen, format: .number)
                        .monospacedDigit()
                }
                .width(fitting: columns.seen)
                TableColumn(Text(columns.forgot.header), value: \.forgot) { line in
                    Text(line.forgot, format: .number)
                        .monospacedDigit()
                }
                .width(fitting: columns.forgot)
                TableColumn(Text(columns.back.header), value: \.backOrder) { line in
                    Text(line.back.words)
                }
                .width(fitting: columns.back)
            }
        }
    }

    /// A row's first cell: the small picture of its card's front, when it
    /// has one, and its name.
    private func nameCell(_ line: StatisticsState.CardLine) -> some View {
        HStack(spacing: 8) {
            Group {
                if let picture = line.card.frontImage {
                    CardTile(
                        face: .picture(picture), front: line.card.front, mark: nil, isSelected: false,
                        thumbnails: thumbnails, images: images, readAt: readAt,
                        thumbnailSide: Int(appSize.scaled(2 * Self.pictureWidth)), cornerRadius: 3)
                } else {
                    Color.clear
                }
            }
            .scaledFrame(width: Self.pictureWidth, height: Self.pictureWidth * 3 / 4)
            .accessibilityHidden(true)
            TextAsItReads(line.name)
                .lineLimit(1)
        }
    }
}

/// The columns of the Statistics window's list, each with its header and its
/// widths in the app's language, at the app's size: Card takes what the
/// others leave it, and each of them is as wide as its header and its texts
/// need: Seen and Forgot as a count of four digits, and Back as its longest
/// words, a day with its year, a time later today, new, flagged and set
/// aside, measured in the app's language.
struct StatisticsTableColumns {
    let card: FittedColumn
    let deck: FittedColumn
    let seen: FittedColumn
    let forgot: FittedColumn
    let back: FittedColumn

    /// The columns at the app's size, `size`.
    init(at size: CardSize) {
        card = FittedColumn(
            String(
                localized: "Card",
                comment: "The Statistics window's list of every card: the column of each card's picture and name."),
            at: size, min: CGFloat(size.scaled(140)))
        deck = FittedColumn(
            String(localized: "Deck", comment: "The Statistics window's list of every card: the column of its deck."),
            at: size, min: CGFloat(size.scaled(90)), ideal: CGFloat(size.scaled(110)))
        let counts = [9_999.formatted(.number)]
        seen = FittedColumn(
            String(
                localized: "Seen",
                comment: """
                    The Statistics window's list of every card: the column of how many times the user answered it, \
                    both ways.
                    """),
            cells: counts, at: size)
        forgot = FittedColumn(
            String(
                localized: "Forgot",
                comment: """
                    The Statistics window's list of every card: the column of how many of its answers were Forgot, \
                    after the first.
                    """),
            cells: counts, at: size)
        back = FittedColumn(
            String(
                localized: "Back",
                comment: "The Statistics window's list of every card: the column of when each card is back."),
            cells: Self.longestBacks, at: size)
    }

    /// The longest words Back says, each as it says them: a day of another
    /// year, a time later today, and new, flagged or set aside, at a day and
    /// a time whose names and digits are among the widest.
    private static var longestBacks: [String] {
        var backs: [StatisticsState.CardLine.Back] = [
            .new, .flagged, .setAside, .inReviews(.now), .inReviews(.outOfReviews),
        ]
        // A Wednesday in September, at 22:58.
        let late = Calendar.autoupdatingCurrent.date(
            from: DateComponents(year: 2028, month: 9, day: 27, hour: 22, minute: 58))
        if let late {
            backs += [.inReviews(.today(at: late)), .inReviews(.on(late, inThisYear: false))]
        }
        return backs.map { String(localized: $0.words) }
    }
}

extension StatisticsState.CardLine.Back {
    /// When a row's card is back, as the list's Back says it: in the words
    /// of a card's detail in the Cards window, or that it's new, flagged or
    /// set aside.
    var words: LocalizedStringResource {
        switch self {
        case .inReviews(let back):
            back.words
        case .new:
            LocalizedStringResource(
                "New",
                comment: """
                    In the Statistics window's list, under Back: the card hasn't had its first review yet, and waits \
                    its turn in the queue.
                    """)
        case .flagged:
            LocalizedStringResource(
                "Flagged",
                comment: """
                    In the Statistics window's list, under Back: the card is flagged, out of the user's reviews until \
                    they fix it.
                    """)
        case .setAside:
            LocalizedStringResource(
                "Set aside",
                comment: """
                    In the Statistics window's list, under Back: the card is set aside, on its own or with its decks, \
                    out of the user's reviews until it's put back.
                    """)
        }
    }
}
