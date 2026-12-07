import FichaCore

// How the review log of the card the Cards window's detail shows shows, in
// the Cards view and in Statistics, which shows the same detail for its
// chosen card (ADR 0060): in parts, its latest entries first (#696), and one
// way at a time while it holds entries of both (#697, ADR 0061). How many
// show, and which way, are the window's decision, so FichaData keeps them
// here, and the app draws what it gives.

/// How the review log of the card the Cards window's detail shows shows: in
/// parts, its latest entries first (#696), and one way at a time while it
/// holds entries of both (#697, ADR 0061).
public struct ReviewLogPart: Sendable, Equatable {
    /// How many entries a part adds: the latest 20 as the log opens, and 20
    /// more with each Show More (provisional).
    public static let size = 20

    /// How many entries show.
    public let shown: Int
    /// How many entries the way shown holds, or the whole log while it holds
    /// one way's.
    public let total: Int
    /// The way shown while the log holds entries of both, which a control
    /// over the chart picks, Front first or Back first, or nil while it
    /// holds one way's: the log's condition, not the card's Both ways
    /// setting (provisional).
    public let way: Way?

    /// Whether Show More adds entries.
    public var offersMore: Bool {
        shown < total
    }

    /// Whether the log shows in parts, with its count, like "Latest 20 of
    /// 348": when the way shown holds more entries than a part.
    public var isInParts: Bool {
        total > Self.size
    }
}

/// A card's review log, as the Cards window's detail shows it under the
/// card's Details, or why it couldn't be read, read once for the card and
/// for each change, and the entries of it that show, which Show More and the
/// way chosen change with no read.
struct CardReviewLog: Sendable {
    let cardID: Int64
    /// The card's whole log, oldest first, or why it couldn't be read.
    private(set) var rows: Result<[ReviewLogRow], EngineError>
    /// The way shown while the log holds entries of both: front first as the
    /// card's log opens (provisional).
    private var way = Way.frontFirst
    /// How many of the way's latest entries show: a part as the card's log
    /// opens, or another way shows, and a part more with each Show More.
    private var shownCount = ReviewLogPart.size
    /// The entries that show, oldest first, or why the log couldn't be read.
    private(set) var shownRows: Result<[ReviewLogRow], EngineError>
    /// How the log shows, or nil when it couldn't be read.
    private(set) var part: ReviewLogPart?

    /// The review log of the card with the id `cardID`, as it opens: its
    /// latest entries, front first.
    init(cardID: Int64, rows: Result<[ReviewLogRow], EngineError>) {
        self.cardID = cardID
        self.rows = rows
        shownRows = rows
        showParts()
    }

    /// Takes the card's log read again, after a change, showing as many of
    /// its latest entries as before, of the same way.
    mutating func take(_ rows: Result<[ReviewLogRow], EngineError>) {
        self.rows = rows
        showParts()
    }

    /// Shows a part more, while the log holds more entries than show.
    mutating func showMore() {
        guard part?.offersMore == true else { return }
        shownCount += ReviewLogPart.size
        showParts()
    }

    /// Shows `way`'s latest entries, a part, while the log holds entries of
    /// both ways.
    mutating func show(_ way: Way) {
        guard part?.way != nil, way != self.way else { return }
        self.way = way
        shownCount = ReviewLogPart.size
        showParts()
    }

    /// Works out the entries that show, and how, from the log, the way
    /// chosen and how many show: the way's alone while the log holds entries
    /// of both, in their order, and the whole log's otherwise.
    private mutating func showParts() {
        switch rows {
        case .success(let all):
            let offersWays = Set(all.map(\.entry.way)).count > 1
            let ofTheWay = offersWays ? all.filter { $0.entry.way == way } : all
            let shown = Array(ofTheWay.suffix(shownCount))
            shownRows = .success(shown)
            part = ReviewLogPart(shown: shown.count, total: ofTheWay.count, way: offersWays ? way : nil)
        case .failure(let error):
            shownRows = .failure(error)
            part = nil
        }
    }
}

extension CardsWindowState {
    /// The review log of the card the detail shows, while it shows one whose
    /// log was read.
    private var shownCardsReviewLog: CardReviewLog? {
        guard case .card(let row, _) = detail, let reviewLog, reviewLog.cardID == row.id else {
            return nil
        }
        return reviewLog
    }

    /// The card's whole review log, oldest first, every entry, of either way,
    /// or why it couldn't be read, while the detail shows a card whose log
    /// was read: what the key under the chart is worked out from (ADR 0059).
    var wholeReviewLog: Result<[ReviewLogRow], EngineError>? {
        shownCardsReviewLog?.rows
    }

    /// How the detail's review log shows, while the detail shows a card
    /// whose review log was read.
    public var reviewLogPart: ReviewLogPart? {
        shownCardsReviewLog?.part
    }

    /// Shows the 20 entries before those the review log shows, or what's
    /// left, as Show More does, with no read.
    public mutating func showMoreOfReviewLog() {
        guard shownCardsReviewLog != nil else { return }
        reviewLog?.showMore()
    }

    /// Shows the review log's entries of `way`, its latest 20, while it
    /// holds entries of both ways, as the control over the chart does, with
    /// no read.
    public mutating func showReviewLog(of way: Way) {
        guard shownCardsReviewLog != nil else { return }
        reviewLog?.show(way)
    }
}
