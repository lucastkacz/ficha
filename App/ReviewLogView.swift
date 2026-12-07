import Charts
import FichaCore
import FichaData
import SwiftUI

/// A card's review log in the Cards window's detail, under Details, below
/// where the card stands: a chart of the interval it waited after each
/// review shown, and after each placement an import gave it (ADR 0013),
/// where Anki's reviews of it start, or after them, each the interval of the
/// entry's way, a line for each way, with a key, and under it the entries
/// shown, the latest first, each back-first one marked, with the interval it
/// set; once the log holds more than a part, its latest 20, then how many
/// show of how many, and Show More, which adds the 20 before them (#696).
/// While the log holds entries of both ways, a control over the chart,
/// Front first or Back first, shows one way's entries at a time, with no
/// dashed line and no badge (#697). A new card says it has no reviews yet
/// instead.
struct ReviewLogView: View {
    /// The entries of the card's review log that show, oldest first, each
    /// with the interval its way waited after it.
    let rows: [ReviewLogRow]
    /// The key under the chart, in its order, as the Cards window's state
    /// says it (`CardsWindowState.reviewLogKey`).
    let key: [ReviewLogKeyItem]
    /// How the log shows, as the state says it
    /// (`CardsWindowState.reviewLogPart`).
    let part: ReviewLogPart?
    /// Shows the 20 entries before those shown, as Show More does.
    let showMore: () -> Void
    /// Shows a way's entries, as the control over the chart does.
    let showWay: (Way) -> Void

    var body: some View {
        if rows.isEmpty {
            Text(
                "No reviews yet",
                comment: "In the Cards window's detail, in place of the review log of a card not seen yet."
            )
            .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if let way = part?.way {
                    wayControl(showing: way)
                }
                chart
                entries
                if let part, part.isInParts {
                    PartsLine(part: part, showMore: showMore)
                }
            }
        }
    }

    /// One point per entry, evenly spaced, at the interval after it, on a
    /// logarithmic scale of time from minutes to years, so an hour and a year
    /// both fit, marked at round spans of time from the one under the
    /// shortest interval to the one over the longest, in the color of what
    /// Lucas answered, as the review panel's three answers are colored, or
    /// gray for a placement an import gave, which the key under the chart
    /// names (ADR 0059). A line holds each interval until the next entry of
    /// its way; while the entries shown hold one that went back first and no
    /// control shows one way at a time (`hasBackFirstEntries`), a line for
    /// each way, solid front first and dashed back first, which the key names
    /// too. The first and last entries' dates go under it.
    private var chart: some View {
        let scale = IntervalScale(plotting: rows.map(\.days))
        return Chart(Array(rows.enumerated()), id: \.offset) { index, row in
            let line = LineMark(
                x: .value(entryLabel, index), y: .value(intervalLabel, row.days),
                series: .value(wayLabel, row.entry.way.name)
            )
            .interpolationMethod(.stepEnd)
            .foregroundStyle(.gray.opacity(0.6))
            .accessibilityHidden(true)
            if hasBackFirstEntries {
                line.lineStyle(by: .value(wayLabel, row.entry.way.name))
            } else {
                line
            }
            PointMark(x: .value(entryLabel, index), y: .value(intervalLabel, row.days))
                .foregroundStyle(by: .value(answerLabel, row.entry.kind.name))
                .symbolSize(40)
                .accessibilityLabel(Text(row.pointName))
                .accessibilityValue(
                    Text(
                        "Interval \(spokenIntervalText(row.interval))",
                        comment:
                            "For VoiceOver, a point of the Cards window's chart: how long the card waited after Lucas's answer, like “Interval 5 days”."
                    ))
        }
        .chartForegroundStyleScale(domain: keyItems.map(\.name), range: keyItems.map(\.color))
        .chartLineStyleScale(domain: keyWays.map(\.name), range: keyWays.map(\.lineStyle))
        // A key of our own, whose names wrap: Swift Charts' cut the last
        // one in German.
        .chartLegend(position: .bottom, alignment: .leading) {
            ChartKey(items: keyItems, ways: keyWays)
        }
        .chartXScale(domain: entryDomain, range: .plotDimension(padding: 10))
        .chartYScale(domain: scale.domain, range: .plotDimension(padding: 8), type: .log)
        .chartXAxis {
            AxisMarks(values: datedIndices) { value in
                AxisValueLabel(anchor: dateAnchor(for: value)) {
                    if let index = value.as(Int.self), rows.indices.contains(index) {
                        Text(rows[index].entry.answeredAt.formatted(date: .abbreviated, time: .omitted))
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: scale.marks) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let days = value.as(Double.self) {
                        Text(intervalText(Duration(days: days)))
                    }
                }
            }
        }
        .scaledFrame(height: 170)
    }

    /// The control over the chart while the log holds entries of both ways,
    /// on `way`, the one shown: Front first and Back first, segments, which
    /// Tab reaches while macOS's Keyboard navigation is on and the arrow keys
    /// move between, and VoiceOver names with the control's name (#697).
    private func wayControl(showing way: Way) -> some View {
        Picker(selection: Binding(get: { way }, set: { showWay($0) })) {
            ForEach([Way.frontFirst, .backFirst], id: \.self) { way in
                Text(way.name).tag(way)
            }
        } label: {
            wayLabel
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }

    /// Whether the chart draws each way's line apart and names them in its
    /// key, and the list marks each back-first entry: while the entries
    /// shown hold one that went back first, and no control shows one way at
    /// a time, as for a log of back-first entries alone.
    private var hasBackFirstEntries: Bool {
        part?.way == nil && rows.contains { $0.entry.way == .backFirst }
    }

    /// The ways whose lines the chart's key names, in its order: both while
    /// the chart draws each way's line apart (`hasBackFirstEntries`), and
    /// none otherwise.
    private var keyWays: [Way] {
        hasBackFirstEntries ? [.frontFirst, .backFirst] : []
    }

    /// What the chart's key names, with each one's color, in its order, as
    /// the state says it: the import that brought the card in with its
    /// progress, when one did, and then the panel's three answers, also
    /// those the card hasn't had yet.
    private var keyItems: [(name: String, color: Color)] {
        key.map { (name: $0.name, color: $0.color) }
    }

    /// The entries the chart spans, by their place in the review log: one
    /// entry goes in the middle.
    private var entryDomain: ClosedRange<Int> {
        rows.count > 1 ? 0...(rows.count - 1) : -1...1
    }

    /// The places in the review log of the entries whose dates go under the
    /// chart: the first and the last.
    private var datedIndices: [Int] {
        rows.count > 1 ? [0, rows.count - 1] : [0]
    }

    /// Where a date under the chart hangs from its entry: the first one's
    /// starts there and the last one's ends there, so both stay inside the
    /// chart, and a lone entry's sits under it.
    private func dateAnchor(for value: AxisValue) -> UnitPoint {
        if value.count == 1 {
            .top
        } else if value.index == 0 {
            .topLeading
        } else {
            .topTrailing
        }
    }

    /// The name of the chart's horizontal values, for VoiceOver.
    private var entryLabel: Text {
        Text(
            "Entry", comment: "For VoiceOver, the Cards window's chart: an entry of the review log, by its place in it."
        )
    }

    /// The name of the chart's vertical values, for VoiceOver.
    private var intervalLabel: Text {
        Text(
            "Interval",
            comment: "For VoiceOver, the Cards window's chart: how long the card waited after each entry.")
    }

    /// The name of what colors the chart's points, for VoiceOver.
    private var answerLabel: Text {
        Text(
            "Answer", comment: "For VoiceOver, the Cards window's chart: what Lucas answered, which colors each point.")
    }

    /// The name of what draws each of the chart's lines, and of the control
    /// over it, for VoiceOver.
    private var wayLabel: Text {
        Text(
            "Way",
            comment: """
                For VoiceOver, the Cards window's chart: which way each entry went, front first or back first, which \
                has a line of its own; and the control over the chart that shows one way's entries.
                """)
    }

    /// Each entry shown, the latest first: when Lucas answered, what he
    /// answered, marked when it was a review ahead, and when it went back
    /// first while no control shows one way at a time, the interval it set
    /// and how long he took; or when the import brought the card in, and
    /// when it said the card was due. Each on one line while
    /// every entry fits the detail's width that way, as in English, and
    /// otherwise each date above what Lucas answered: in German, the badge
    /// "Rückseite zuerst", which can't wrap, leaves the date no room beside
    /// it.
    private var entries: some View {
        ViewThatFits(in: .horizontal) {
            entryGrid(datesAbove: false)
            entryGrid(datesAbove: true)
        }
        .scaledFont(.callout)
    }

    /// The entries in columns, each date beside what Lucas answered, or above
    /// it when `datesAbove`, where the badges go on a line of their own when
    /// they don't fit beside the answer.
    private func entryGrid(datesAbove: Bool) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: datesAbove ? 10 : 6) {
            ForEach(Array(rows.enumerated().reversed()), id: \.offset) { _, row in
                GridRow {
                    if datesAbove {
                        VStack(alignment: .leading, spacing: 3) {
                            entryDate(row)
                            WrappingRow(spacing: 6) {
                                answer(row)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        entryDate(row)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 6) {
                            answer(row)
                        }
                    }
                    EntryInterval(row: row)
                        .gridColumnAlignment(.trailing)
                    ResponseTime(entry: row.entry)
                        .gridColumnAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// When Lucas answered `row`'s entry, or the import brought the card in.
    private func entryDate(_ row: ReviewLogRow) -> some View {
        Text(row.entry.answeredAt.formatted(date: .abbreviated, time: .shortened))
            .foregroundStyle(.secondary)
    }

    /// What Lucas answered in `row`'s entry, after its dot, then its badges,
    /// each a view of its own for the row that lays them out.
    @ViewBuilder
    private func answer(_ row: ReviewLogRow) -> some View {
        HStack(spacing: 6) {
            AnswerDot(kind: row.entry.kind)
            // On one line: when it doesn't fit beside the date, ViewThatFits
            // puts the date above it instead of wrapping the word.
            Text(row.entry.kind.entryName)
                .fixedSize()
        }
        if row.entry.isAhead {
            AheadBadge()
        }
        // The control over the chart says the way, while it shows (#697).
        if row.entry.way == .backFirst, part?.way == nil {
            BackFirstBadge()
        }
    }
}

/// Under the review log's entries, once it holds more than a part: how many
/// show of how many, like "Latest 20 of 348", and Show More, which adds the 20
/// before them, or what's left, while some don't show (#696), a button whose
/// keyboard path is Tab, which Space presses.
private struct PartsLine: View {
    let part: ReviewLogPart
    let showMore: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(
                "Latest \(part.shown) of \(part.total)",
                comment: """
                    Under the review log in the Cards window's detail, once it holds more than 20 entries: how many \
                    of its latest entries show, of how many it holds, like “Latest 20 of 348”.
                    """
            )
            .foregroundStyle(.secondary)
            .monospacedDigit()
            if part.offersMore {
                Button(action: showMore) {
                    Text(
                        "Show More",
                        comment: """
                            Under the review log in the Cards window's detail: a button that shows the 20 entries \
                            before those shown, or what's left.
                            """)
                }
            }
        }
        .scaledFont(.callout)
    }
}

/// The key under the review log's chart: a dot in each color the points
/// take, with what it means, then, while the chart draws each way's line
/// apart, each way's line, gray as the chart draws it, with its name, side
/// by side, in lines that wrap when they don't fit the chart's width.
private struct ChartKey: View {
    /// What each color means, in the key's order.
    let items: [(name: String, color: Color)]
    /// The ways whose lines the key names, in its order.
    let ways: [Way]
    /// The app's size, which a way's line grows with.
    @Environment(\.appSize) private var appSize

    var body: some View {
        WrappingRow(spacing: 10) {
            ForEach(items, id: \.name) { item in
                HStack(spacing: 4) {
                    Circle()
                        .fill(item.color)
                        .scaledFrame(width: 7, height: 7)
                    Text(item.name)
                }
            }
            ForEach(ways, id: \.self) { way in
                HStack(spacing: 4) {
                    // A level line, the same mirrored.
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: appSize.scaled(1)))
                        path.addLine(to: CGPoint(x: appSize.scaled(16), y: appSize.scaled(1)))
                    }
                    .stroke(.gray, style: way.lineStyle)
                    .scaledFrame(width: 16, height: 2)
                    Text(way.name)
                }
            }
        }
        .scaledFont(.caption)
        // The secondary label color, as Swift Charts' key has it, not the
        // chart's own style, which is the accent color.
        .foregroundStyle(Color.secondary)
    }
}

/// The interval a review set, in the review log's list, short, as the
/// detail's Interval row shows it, and in words for VoiceOver. A placement, whose
/// due date its name says, has nothing there.
private struct EntryInterval: View {
    let row: ReviewLogRow

    var body: some View {
        if row.entry.isPlacement {
            Text(verbatim: "")
        } else {
            Text(intervalText(row.interval))
                .monospacedDigit()
                .accessibilityLabel(spokenIntervalText(row.interval))
        }
    }
}

/// The chart's vertical scale, in days, logarithmic, a scale of time from
/// minutes to years: from the round span of time at or under the shortest
/// interval it plots to the one at or over the longest, and one more each
/// way when they're the same, as for a card with one entry, so that it
/// always spans two marks at least; and the marks, at each round span in it.
private struct IntervalScale {
    /// The round spans of time the scale can mark, in days: a minute, 10
    /// minutes, an hour, a day, a week, a month and a year as Anki counts
    /// them, which `intervalText` labels "1mo" and "1y", 10 years, and the
    /// longest interval Ficha gives, 100 years.
    private static let spans: [Double] = [
        1.0 / (24 * 60), 10.0 / (24 * 60), 1.0 / 24, 1, 7, daysInAMonth, daysInAYear, 10 * daysInAYear,
        Double(Scheduler.longestIntervalsInDays.upperBound),
    ]

    /// The intervals the scale spans, in days.
    let domain: ClosedRange<Double>
    /// The intervals the scale marks, in days.
    let marks: [Double]

    /// The scale for intervals of `days`, each above zero: the chart plots
    /// a minute at least.
    init(plotting days: [Double]) {
        let spans = Self.spans
        let shortest = days.min() ?? spans[0]
        let longest = days.max() ?? spans[0]
        var lower = spans.lastIndex { $0 <= shortest } ?? 0
        var upper = spans.firstIndex { $0 >= longest } ?? spans.count - 1
        if lower == upper {
            lower = max(0, lower - 1)
            upper = min(spans.count - 1, upper + 1)
        }
        domain = min(spans[lower], shortest)...max(spans[upper], longest)
        marks = Array(spans[lower...upper])
    }
}

/// A dot in the color of what Lucas answered, as the chart's points have it.
private struct AnswerDot: View {
    let kind: ReviewLogEntry.Kind

    var body: some View {
        Circle()
            .fill(kind.color)
            .scaledFrame(width: 7, height: 7)
            .accessibilityHidden(true)
    }
}

/// How long the user took to answer, in seconds, or a dash when nothing
/// measured it: an answer from a card notification has no time. A placement,
/// which the user didn't answer, has nothing there.
private struct ResponseTime: View {
    let entry: ReviewLogEntry

    var body: some View {
        if entry.isPlacement {
            Text(verbatim: "")
        } else if let duration = entry.responseTime {
            Text(duration.formatted(.units(allowed: [.seconds], width: .narrow)))
                .monospacedDigit()
        } else {
            Text(
                "—",
                comment:
                    "In the Cards window's review log, in place of the seconds Lucas took, when nothing measured them."
            )
            .help(
                Text(
                    "Not measured: you answered from a card notification.",
                    comment: "The tooltip of the dash in place of the seconds in the Cards window's review log.")
            )
            .accessibilityLabel(
                Text(
                    "Not measured",
                    comment: "For VoiceOver, the dash in place of the seconds in the Cards window's review log."))
        }
    }
}

extension ReviewLogRow {
    /// The interval the entry's way waited after it, in days, as the chart
    /// plots it: a minute at least, below the shortest learning step, since a
    /// logarithmic scale has no zero, and Swift Charts traps on one, which a
    /// placement an import gives a card Anki was learning holds when the
    /// settings have no learning steps.
    fileprivate var days: Double {
        max(interval, .seconds(60)).inDays
    }

    /// The entry's point in the chart, as VoiceOver names it: what the user
    /// answered, and that it went back first when it did.
    fileprivate var pointName: String {
        switch entry.way {
        case .frontFirst:
            entry.kind.name
        case .backFirst:
            String(
                localized: "\(entry.kind.name), back first",
                comment:
                    "For VoiceOver, a point of the Cards window's chart: what Lucas answered, in a review that went back first, like “Got it, back first”."
            )
        }
    }
}

extension Way {
    /// The way, as the key of the Cards window's chart names its line, and
    /// the control over the chart its segment.
    fileprivate var name: String {
        switch self {
        case .frontFirst:
            String(
                localized: "Front first",
                comment: """
                    In the Cards window's review log: in its chart's key, the line of the card's usual way, its front \
                    first, and the segment of the control over the chart that shows that way's entries.
                    """)
        case .backFirst:
            String(
                localized: "Back first",
                comment: """
                    In the Cards window's review log: in its chart's key, the line of a card that goes both ways, back \
                    first, and the segment of the control over the chart that shows that way's entries.
                    """)
        }
    }

    /// How the chart draws the way's line: solid front first, and dashed back
    /// first.
    fileprivate var lineStyle: StrokeStyle {
        switch self {
        case .frontFirst: StrokeStyle(lineWidth: 2)
        case .backFirst: StrokeStyle(lineWidth: 2, dash: [4, 3])
        }
    }
}

extension ReviewLogKeyItem {
    /// The item, as the chart's key names it, and VoiceOver each of the
    /// chart's points: "Imported", for a placement an import gave the card,
    /// or the panel's answer.
    fileprivate var name: String {
        switch self {
        case .imported:
            String(
                localized: "Imported",
                comment: """
                    In the key of the Cards window's review log chart, and for VoiceOver, the name of the chart's \
                    point: an import from Anki brought the card in with its progress.
                    """)
        case .answer(let answer):
            answer.name
        }
    }

    /// The item's color, as the chart's points take it: gray for a
    /// placement, which isn't an answer, or the answer's.
    fileprivate var color: Color {
        switch self {
        case .imported: .gray
        case .answer(let answer): answer.color
        }
    }
}

extension ReviewLogEntry.Kind {
    /// What the user answered, as the chart's key names it, and VoiceOver
    /// each of the chart's points (`ReviewLogKeyItem.name`).
    fileprivate var name: String {
        keyItem.name
    }

    /// What the user answered, as the review log's list names it: the
    /// panel's answer, or, for a placement an import gave the card, when the
    /// import said it was due.
    fileprivate var entryName: String {
        switch self {
        case .placement(let placement):
            String(
                localized: "Imported, due on \(placement.due.formatted(date: .abbreviated, time: .omitted))",
                comment: """
                    In the Cards window's review log: an import from Anki brought the card in with its progress, due \
                    on this day, as Anki had it, like “Imported, due on Oct 20, 2026”.
                    """)
        case .review(let rating):
            ReviewLogAnswer(rating).name
        }
    }

    /// The color of what Lucas answered, or gray for a placement, which
    /// isn't an answer.
    fileprivate var color: Color {
        keyItem.color
    }
}

extension ReviewLogAnswer {
    /// The answer, as the review panel's button names it, and the review log
    /// a review (ADR 0059).
    fileprivate var name: String {
        switch self {
        case .forgot:
            String(
                localized: "Forgot",
                comment: """
                    In the Cards window's review log, its chart's key and, for VoiceOver, its points: a review the \
                    user answered Forgot, as the review panel's button names it, rated again.
                    """)
        case .kindOf:
            String(
                localized: "Kind of",
                comment: """
                    In the Cards window's review log, its chart's key and, for VoiceOver, its points: a review the \
                    user answered Kind of, as the review panel's button names it, rated hard.
                    """)
        case .gotIt:
            String(
                localized: "Got it",
                comment: """
                    In the Cards window's review log, its chart's key and, for VoiceOver, its points: a review the \
                    user answered Got it, as the review panel's button names it, rated good, or easy, which only \
                    older reviews and the iPhone's card notifications hold.
                    """)
        }
    }

    /// The answer's color, as the review panel colors its buttons: red for
    /// Forgot, the yellow of Kind of's button, and green for Got it.
    fileprivate var color: Color {
        switch self {
        case .forgot: .red
        case .kindOf: .yellow
        case .gotIt: .green
        }
    }
}
