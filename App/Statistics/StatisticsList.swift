import FichaCore
import FichaData
import SwiftUI

/// Show All's list in Statistics (#683, ADR 0058, ADR 0060), in the place
/// of its numbers, calendar and Hardest cards, with Back, which shows them
/// again, ⌘[ too: a table, a row a card of what the sidebar picked, with the
/// small picture of its front, when it has one, and its name, its deck, in
/// All Decks and a folder, how many times it was seen, both ways, how many
/// of those it was forgotten, and when it's back, in short words, as
/// Finder's Date Modified column says a date, "Today 3:00 PM" or "Sep 27,
/// 2028" (#705), or that it's new, flagged or set aside
/// (`StatisticsState.CardLine.Back`), which sorts in the state's order
/// (`StatisticsState.CardLine.BackOrder`). It opens sorted by Forgot, the
/// most first, in the order the state gives (`StatisticsState.lines`); a
/// click on a column's title sorts by it, and again the other way, an order
/// the view keeps, as `CODING_STANDARDS.md`'s Layers has it, sorting stably,
/// so rows alike keep the state's order. A click on a row, or the arrow
/// keys, choose its card, which Statistics shows beside the list, as the
/// Cards view's detail does, and a double click on it, or Return, goes to it
/// in the Cards view, in its deck (#688); a card already chosen as the list
/// shows, as in Hardest cards, is scrolled into view, and again as the order
/// changes, with `ScrollViewReader`, as the Cards view's grid reveals its
/// card.
struct StatisticsList: View {
    let lines: [StatisticsState.CardLine]
    /// Whether the list has a Deck column: in All Decks and a folder.
    let showsDecks: Bool
    /// What reads the small pictures of the cards' fronts.
    let images: CardsWindowState.TileImages
    /// When the window last read the cards.
    let readAt: Date
    /// The card chosen, by its id, which the list selects.
    let selection: Binding<Int64?>
    /// Shows the numbers, the calendar and Hardest cards again.
    let back: () -> Void
    /// Goes to a card, by its id, in the Cards view, in its deck.
    let open: (Int64) -> Void
    /// The order the user sorted the list by: Forgot, the most first, as it
    /// opens.
    @State private var sortOrder = [KeyPathComparator(\StatisticsState.CardLine.forgot, order: .reverse)]
    /// The thumbnails of the rows' pictures, kept as the Cards window's grid
    /// keeps its tiles'.
    @State private var thumbnails = TileThumbnails()
    /// The app's size, which the table's cells draw at.
    @Environment(\.appSize) private var appSize
    /// How many times the list asked to bring the chosen card into view:
    /// once as it shows, and again each time its order changes.
    @State private var revealRequests = 0

    /// A picture's width beside a card's name at 100%, a 4:3 tile.
    private static var pictureWidth: CGFloat { 32 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button(action: back) {
                    Label {
                        Text(
                            "Back",
                            comment: """
                                A button of Statistics' list of every card, Show All's: back to the \
                                numbers, the calendar and Hardest cards.
                                """
                        )
                        .scaledFont(.body)
                    } icon: {
                        Image(systemName: "chevron.backward")
                            .scaledFont(.body)
                    }
                }
                .keyboardShortcut("[", modifiers: .command)
            }
            let columns = StatisticsTableColumns(decks: lines.map { Deck.shownName($0.card.deck) }, at: appSize)
            ScrollViewReader { proxy in
                Table(lines.sorted(using: sortOrder), selection: selection, sortOrder: $sortOrder) {
                    TableColumn(Text(columns.card.header), value: \.name) { line in
                        nameCell(line)
                    }
                    .width(fitting: columns.card)
                    if showsDecks {
                        TableColumn(Text(columns.deck.header), value: \.card.deck) { line in
                            Text(Deck.shownName(line.card.deck))
                                .scaledFont(.body)
                        }
                        .width(fitting: columns.deck)
                    }
                    TableColumn(Text(columns.seen.header), value: \.seen) { line in
                        Text(line.seen, format: .number)
                            .scaledFont(.body)
                            .monospacedDigit()
                    }
                    .width(fitting: columns.seen)
                    TableColumn(Text(columns.forgot.header), value: \.forgot) { line in
                        Text(line.forgot, format: .number)
                            .scaledFont(.body)
                            .monospacedDigit()
                    }
                    .width(fitting: columns.forgot)
                    TableColumn(Text(columns.back.header), value: \.backOrder) { line in
                        Text(line.back.listWords)
                            .scaledFont(.body)
                    }
                    .width(fitting: columns.back)
                }
                // A double click on a row, or Return on it, goes to its card
                // in the Cards view, as the system gives a table's rows.
                .contextMenu(forSelectionType: Int64.self) { _ in
                    EmptyView()
                } primaryAction: { ids in
                    if let id = ids.first {
                        open(id)
                    }
                }
                // The card chosen, which the list may hold far down, in
                // view as the list shows and as its order changes, as the
                // Cards window's grid reveals its card: centered top to
                // bottom, and at its leading edge side to side, since at a
                // large size the table can be wider than its place and
                // centering it there would slide its cells off their headers.
                .onChange(of: revealRequests) {
                    if let id = selection.wrappedValue {
                        proxy.scrollTo(id, anchor: .leading)
                    }
                }
            }
            // A turn after the list shows, once the table has its rows.
            .task {
                revealRequests += 1
            }
            .onChange(of: sortOrder) {
                revealRequests += 1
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
                .scaledFont(.body)
                .lineLimit(1)
        }
    }
}

/// The columns of Statistics' list, each with its header and its
/// widths in the app's language, at the app's size. Seen, Forgot and Back
/// are as wide as their header and their texts need, and no wider: Seen and
/// Forgot as a count of four digits, and Back as its longest words, a date
/// with its year, a time later today, new, flagged and set aside, measured
/// in the app's language. Deck is as wide as the longest of the decks'
/// names it shows, up to a cap, past which a name is cut, and narrows down
/// to its least when the table is short of room. Card, the one without a
/// widest width, takes the room the others leave, from a least that holds a
/// card's small picture and a short name. Our own split, since a column
/// with no widest width shares out the table's room.
struct StatisticsTableColumns {
    let card: FittedColumn
    let deck: FittedColumn
    let seen: FittedColumn
    let forgot: FittedColumn
    let back: FittedColumn

    /// The columns at the app's size, `size`, whose Deck shows `decks`, the
    /// decks' names as the list shows them.
    init(decks: [String], at size: CardSize) {
        card = FittedColumn(
            String(
                localized: "Card",
                comment: "Statistics' list of every card: the column of each card's picture and name."),
            headerGrows: true, at: size, min: CGFloat(size.scaled(120)))
        let deckHeader = String(
            localized: "Deck", comment: "Statistics' list of every card: the column of its deck.")
        let deckLeast = CGFloat(size.scaled(90))
        let deckFitted = ColumnWidth.fitting(
            header: deckHeader, cells: Array(Set(decks)), headerGrows: true, at: size)
        let deckWidth = min(max(deckFitted, deckLeast), CGFloat(size.scaled(160)))
        // Its least is its header's, so that at a large size, where the
        // card beside the list leaves it little room, Deck narrows before
        // Seen, Forgot and Back leave the list's trailing edge.
        deck = FittedColumn(deckHeader, headerGrows: true, at: size, ideal: deckWidth, max: deckWidth)
        let counts = [9_999.formatted(.number)]
        // An ideal and a widest width of 0 rise to the fitted width, the
        // least's too, so the column keeps to it.
        seen = FittedColumn(
            String(
                localized: "Seen",
                comment: """
                    Statistics' list of every card: the column of how many times the user answered it, \
                    both ways.
                    """),
            cells: counts, headerGrows: true, at: size, ideal: 0, max: 0)
        forgot = FittedColumn(
            String(
                localized: "Forgot",
                comment: """
                    Statistics' list of every card: the column of how many of its answers were Forgot, \
                    after the first.
                    """),
            cells: counts, headerGrows: true, at: size, ideal: 0, max: 0)
        back = FittedColumn(
            String(
                localized: "Back",
                comment: "Statistics' list of every card: the column of when each card is back."),
            cells: Self.longestBacks, headerGrows: true, at: size, ideal: 0, max: 0)
        self.size = size
    }

    /// The app's size the columns were fitted at.
    private let size: CardSize

    /// The room the table puts beside each column's text, at 100%: an
    /// estimate of the system's spacing between cells, our own, which the
    /// pictures check.
    private static var columnRoom: CGFloat { 17 }
    /// The room around the columns, at 100%: the table's insets and its
    /// scroller, an estimate too.
    private static var tableRoom: CGFloat { 36 }

    /// The least the table takes with every column whole at its least,
    /// Deck among them when `showsDecks`, which the card chosen beside the
    /// list leaves it (#700).
    func leastWidth(showsDecks: Bool) -> CGFloat {
        let shown = [card, seen, forgot, back] + (showsDecks ? [deck] : [])
        let room = CGFloat(size.scaled(Double(Self.columnRoom)))
        return shown.reduce(CGFloat(size.scaled(Double(Self.tableRoom)))) { $0 + $1.min + room }
    }

    /// The longest words Back says, each as it says them: a day of another
    /// year, a time later today, and new, flagged or set aside, at a day and
    /// a time whose names and digits are among the widest.
    private static var longestBacks: [String] {
        var backs: [StatisticsState.CardLine.Back] = [
            .new, .flagged, .setAside, .inReviews(.now),
        ]
        // A Wednesday in September, at 22:58.
        let late = Calendar.autoupdatingCurrent.date(
            from: DateComponents(year: 2028, month: 9, day: 27, hour: 22, minute: 58))
        if let late {
            backs += [.inReviews(.today(at: late)), .inReviews(.on(late, inThisYear: false))]
        }
        return backs.map(\.listWords)
    }
}

extension StatisticsState.CardLine.Back {
    /// When a row's card is back, as the list's Back says it: in short
    /// words (`CardRow.Wording.Back.listWords`), or that it's new, flagged
    /// or set aside.
    var listWords: String {
        switch self {
        case .inReviews(let back):
            back.listWords
        case .new:
            String(
                localized: "New",
                comment: """
                    In Statistics' list, under Back: the card hasn't had its first review yet, and waits \
                    its turn in the queue.
                    """)
        case .flagged:
            String(
                localized: "Flagged",
                comment: """
                    In Statistics' list, under Back: the card is flagged, out of the user's reviews until \
                    they fix it.
                    """)
        case .setAside:
            String(
                localized: "Set aside",
                comment: """
                    In Statistics' list, under Back: the card is set aside, on its own or with its decks, \
                    out of the user's reviews until it's put back.
                    """)
        }
    }
}

extension CardRow.Wording.Back {
    /// When a card is back, as Statistics' list says it under Back, shorter
    /// than a card's detail, as Finder's Date Modified column says a date,
    /// so the list's five columns fit beside a chosen card (#705): due now
    /// as the detail says it, a time later today as "Today 3:00 PM", and a
    /// later day as its date alone, "Dec 15", with its year when it isn't
    /// this year's, "Sep 27, 2028", with neither "Back" nor the weekday.
    var listWords: String {
        switch self {
        case .now, .outOfReviews:
            String(localized: words)
        case .today(let time):
            String(
                localized: "Today \(time.formatted(date: .omitted, time: .shortened))",
                comment: """
                    In Statistics' list, under Back: the card is due again later today, at this time, like \
                    “Today 3:00 PM”, as Finder's Date Modified column says a time of today. Today is Ficha's day, \
                    which runs until 4:00 the next morning, or the hour the user set.
                    """)
        case .on(let day, let inThisYear):
            day.formatted(Self.listDayFormat(inThisYear: inThisYear))
        }
    }

    /// How Statistics' list writes a later day: by its month and day, and
    /// its year too when it isn't this year's, as `dayFormat(inThisYear:)`
    /// does without the weekday.
    static func listDayFormat(inThisYear: Bool) -> Date.FormatStyle {
        let format: Date.FormatStyle = .dateTime.month(.abbreviated).day()
        return inThisYear ? format : format.year()
    }
}
