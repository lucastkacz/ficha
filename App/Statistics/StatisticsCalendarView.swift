import FichaCore
import SwiftUI

/// The Statistics window's calendar of the days the user answered cards
/// (#682, ADR 0058), under its four numbers: its last 12 weeks, a column a
/// week, from the first weekday of the Mac's region settings, and a cell a
/// Ficha's day, gray with no answer and green in three steps as the state
/// says (`ReviewCalendar.level(of:)`), the last column ending on today. The
/// weekdays' initials stand beside the rows, and a month's short name over
/// the column it starts in, as the system writes them. It counts nothing in
/// a row and sets no goal: an empty day is gray, and nothing more.
///
/// Pointing at a day says its date and its answers, "Tuesday, October 6 ·
/// 14 answers", and VoiceOver reads the same of each cell. The calendar
/// takes the keyboard as a whole, on Tab, while macOS's Keyboard navigation
/// setting is on, or on a click on a day: then the arrow keys move a ring
/// from day to day, up and down a day and sideways a week
/// (`ReviewCalendar.day(_:from:)`), starting on today, and the line under
/// the calendar says the day the ring is on.
struct StatisticsCalendarView: View {
    let calendar: ReviewCalendar
    /// The day the ring is on, as the start of its calendar day, which the
    /// arrow keys move while the calendar has the keyboard.
    @State private var ringedDay: Date?
    @FocusState private var hasKeyboard: Bool
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.calendar) private var systemCalendar
    /// The app's one size (ADR 0056), which the window sets.
    @Environment(\.appSize) private var appSize

    /// A cell's side at 100%.
    private static let cellSide: CGFloat = 16
    /// The space between cells at 100%.
    private static let gap = 4.0

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: spacing) {
                weekdays
                ForEach(Array(calendar.weeks.enumerated()), id: \.offset) { column, week in
                    VStack(spacing: spacing) {
                        monthLabel(ofColumn: column)
                        ForEach(week, id: \.day) { day in
                            cell(day)
                        }
                    }
                }
            }
            .padding(spacing)
            .contentShape(.rect)
            .focusable(interactions: .edit)
            .focused($hasKeyboard)
            .focusEffectDisabled()
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                ringedDay = calendar.day(move(for: press.key), from: ringedDay)?.day
                return .handled
            }
            .onChange(of: hasKeyboard) {
                if hasKeyboard, ringedDay == nil {
                    ringedDay = calendar.weeks.last?.last?.day
                }
            }
            // VoiceOver goes into the days as a group.
            .accessibilityElement(children: .contain)
            .accessibilityLabel(
                Text(
                    "Answers by day",
                    comment: """
                        What VoiceOver names the Statistics window's calendar, a cell for each day of its last weeks, \
                        greener the more answers the day had.
                        """))
            // The day the ring is on, said for the keyboard as pointing
            // says it, its line kept while there's none so nothing under it
            // moves.
            (ringed.map { sentence(of: $0) } ?? Text(verbatim: " "))
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .opacity(hasKeyboard && ringed != nil ? 1 : 0)
                .accessibilityHidden(true)
        }
    }

    /// The space between cells, at the app's size.
    private var spacing: CGFloat {
        CGFloat(appSize.scaled(Self.gap))
    }

    /// The day the ring is on, while the calendar holds it.
    private var ringed: ReviewsOnADay? {
        calendar.weeks.joined().first { $0.day == ringedDay }
    }

    /// The column of the weekdays' initials, beside the rows, as the system
    /// writes them, from the first week's days, which are seven, under a
    /// blank where the months' names go.
    private var weekdays: some View {
        VStack(alignment: .trailing, spacing: spacing) {
            Text(verbatim: " ")
                .scaledFont(.caption)
                .scaledFrame(height: Self.cellSide)
            ForEach(calendar.weeks.first ?? [], id: \.day) { day in
                Text(day.day, format: .dateTime.weekday(.narrow))
                    .scaledFont(.caption)
                    .foregroundStyle(.secondary)
                    .scaledFrame(height: Self.cellSide)
            }
        }
        .accessibilityHidden(true)
    }

    /// Over the column `column`, the short name of the month it starts, as
    /// the system writes it, or of the first column's month, unless the
    /// next one starts another; a blank over the others. A name wider than
    /// its column runs on over the next one's blank.
    private func monthLabel(ofColumn column: Int) -> some View {
        let named = startsAMonth(column) || (column == 0 && !startsAMonth(1))
        return Group {
            if named, let first = calendar.weeks[column].first {
                Text(first.day, format: .dateTime.month(.abbreviated))
                    .foregroundStyle(.secondary)
            } else {
                Text(verbatim: " ")
            }
        }
        .scaledFont(.caption)
        .fixedSize()
        .scaledFrame(width: Self.cellSide, height: Self.cellSide, alignment: .leading)
        .accessibilityHidden(true)
    }

    /// Whether the column `column` starts a month: its first day's month
    /// isn't the column before's. The first column doesn't, nor one past the
    /// last.
    private func startsAMonth(_ column: Int) -> Bool {
        let weeks = calendar.weeks
        guard column > 0, column < weeks.count, let first = weeks[column].first,
            let before = weeks[column - 1].first
        else {
            return false
        }
        let month = systemCalendar.component(.month, from: first.day)
        return month != systemCalendar.component(.month, from: before.day)
    }

    /// The cell of `day`: gray with no answer, green in three steps with
    /// some, ringed while the keyboard's on it, saying its date and its
    /// answers to the pointer and to VoiceOver.
    private func cell(_ day: ReviewsOnADay) -> some View {
        let corner = CGFloat(appSize.scaled(3))
        let isRinged = hasKeyboard && day.day == ringedDay
        return RoundedRectangle(cornerRadius: corner)
            .fill(fill(ofLevel: calendar.level(of: day)))
            .overlay {
                if isRinged {
                    RoundedRectangle(cornerRadius: corner)
                        .strokeBorder(Color.accentColor, lineWidth: CGFloat(appSize.scaled(2)))
                }
            }
            .scaledFrame(width: Self.cellSide, height: Self.cellSide)
            .contentShape(.rect)
            .onTapGesture {
                ringedDay = day.day
                hasKeyboard = true
            }
            .help(sentence(of: day))
            .accessibilityElement()
            .accessibilityLabel(sentence(of: day))
            .accessibilityAddTraits(isRinged ? .isSelected : [])
    }

    /// A cell's color at the green step `level`: the system's gray, faint,
    /// at 0, and its green, stronger at each step, which both follow light
    /// and dark.
    private func fill(ofLevel level: Int) -> Color {
        switch level {
        case 0: Color.secondary.opacity(0.2)
        case 1: Color.green.opacity(0.35)
        case 2: Color.green.opacity(0.65)
        default: Color.green
        }
    }

    /// What pointing at `day`, VoiceOver and the line under the calendar
    /// say of it: its date, as the system writes it, and its answers, like
    /// "Tuesday, October 6 · 14 answers".
    private func sentence(of day: ReviewsOnADay) -> Text {
        Text(
            "\(day.day, format: .dateTime.weekday(.wide).month(.wide).day()) · \(day.reviews) answers",
            comment: """
                What pointing at a day of the Statistics window's calendar shows, and VoiceOver says of it: the \
                day's date, as the system writes it, like “Tuesday, October 6”, and the answers it had, like \
                “Tuesday, October 6 · 14 answers”.
                """)
    }

    /// Where the arrow key `key` moves the ring: up and down a day, and the
    /// side arrows a week backward and forward in the layout's direction,
    /// which lays the weeks out from the right in a language that reads
    /// that way.
    private func move(for key: KeyEquivalent) -> ReviewCalendar.Move {
        if key == .upArrow {
            return .dayBefore
        }
        if key == .downArrow {
            return .dayAfter
        }
        let pointsForward = (key == .rightArrow) == (layoutDirection == .leftToRight)
        return pointsForward ? .weekAfter : .weekBefore
    }
}
