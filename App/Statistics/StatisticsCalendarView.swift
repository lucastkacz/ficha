import FichaCore
import SwiftUI

/// Statistics' calendar of the days the user answered cards (#682, #686,
/// ADR 0058, ADR 0060), under its four numbers: a calendar year, January to
/// December, across Statistics' whole width, a column a week, from the
/// first weekday of the Mac's region settings, from the week that holds
/// January 1 to the one that holds December 31, and a cell a Ficha's day,
/// gray with no answer and green in three steps as the state says
/// (`ReviewCalendar.level(of:)`), against the busiest day of the year shown.
/// Days still to come are fainter, and a day of another year in the first
/// and last weeks isn't drawn. The weekdays' initials stand beside the rows,
/// and a month's short name over the columns the state names one over
/// (`ReviewCalendar.monthStarts`), as the system writes them. Above it, the
/// year, with a button at each side, which steps it back, off at the year of
/// the first review of what's picked, and forward, off at this year
/// (`StatisticsState.stepsBack`, `stepsForward`). The cells are squares
/// sized to fill the width, about 12 points with a gap of 3 at 100% beside
/// the sidebar, and never smaller than `leastSide`. It counts nothing in a
/// row and sets no goal: an empty day is gray, and nothing more.
///
/// Pointing at a day says its date and its answers, "Tuesday, October 6 ·
/// 14 answers", or its date alone while it's to come, and VoiceOver reads
/// the same of each cell. The calendar takes the keyboard as a whole, on
/// Tab or on a click on a day: then the arrow keys move a ring from day to
/// day, up and down a day and sideways a week, starting on today, or the
/// year's last day in a year before, as the state moves it
/// (`StatisticsState.moveRing(_:)`), and the line under the calendar says
/// the day the ring is on.
struct StatisticsCalendarView: View {
    let calendar: ReviewCalendar
    /// The year shown, or nil while there's none to show.
    let year: Int?
    /// Whether the year's buttons show, and which of them are on.
    let offersYearSteps: Bool
    let stepsBack: Bool
    let stepsForward: Bool
    /// Steps the year forward, or back when it's false.
    let stepYear: (Bool) -> Void
    /// The day the ring is on, as the state holds it.
    let ringed: ReviewsOnADay?
    /// Puts the ring on a day clicked.
    let ring: (Date) -> Void
    /// Puts the ring where the arrow keys start, unless it's on a day, as
    /// the calendar takes the keyboard.
    let startRing: () -> Void
    /// Moves the ring, as an arrow key does.
    let moveRing: (ReviewCalendar.Move) -> Void
    @FocusState private var hasKeyboard: Bool
    @Environment(\.layoutDirection) private var layoutDirection
    /// The app's one size (ADR 0056), which the window sets.
    @Environment(\.appSize) private var appSize
    /// The calendar's width, as it's laid out, which its cells fill.
    @State private var width: CGFloat = 0

    /// The space between cells at 100%.
    private static let gap: CGFloat = 3
    /// The least side of a cell, at any size, which pointing at it still
    /// takes.
    private static let leastSide: CGFloat = 8
    /// The width of the weekdays' initials, beside the rows, at 100%.
    private static let weekdaysWidth: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let year {
                yearSteps(year)
            }
            HStack(alignment: .top, spacing: spacing) {
                weekdays
                ForEach(Array(calendar.weeks.enumerated()), id: \.offset) { column, week in
                    VStack(spacing: spacing) {
                        monthLabel(ofColumn: column)
                        ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                            if let day {
                                cell(day)
                            } else {
                                Color.clear
                                    .frame(width: side, height: side)
                            }
                        }
                    }
                }
            }
            .contentShape(.rect)
            .focusable(interactions: .edit)
            .focused($hasKeyboard)
            .focusEffectDisabled()
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                moveRing(move(for: press.key))
                return .handled
            }
            .onChange(of: hasKeyboard) {
                if hasKeyboard {
                    startRing()
                }
            }
            // VoiceOver goes into the days as a group.
            .accessibilityElement(children: .contain)
            .accessibilityLabel(
                Text(
                    "Answers by day",
                    comment: """
                        What VoiceOver names Statistics' calendar, a cell for each day of the year shown, greener the \
                        more answers the day had.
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            self.width = width
        }
    }

    /// The space between cells, at the app's size.
    private var spacing: CGFloat {
        CGFloat(appSize.scaled(Self.gap))
    }

    /// A cell's side: what fills the width with the year's weeks beside the
    /// weekdays, and never less than `leastSide`, whatever the app's size, so
    /// that at 200% the year still fits the width Statistics has within its
    /// screen.
    private var side: CGFloat {
        let columns = CGFloat(max(calendar.weeks.count, 1))
        let room = width - CGFloat(appSize.scaled(Self.weekdaysWidth)) - spacing * columns
        return max(room / columns, Self.leastSide)
    }

    /// The year shown, between its two buttons, while there's a year to step
    /// to: back a year, off at the year of the first review, and forward a
    /// year, off at this year; the year alone while there's no review.
    private func yearSteps(_ year: Int) -> some View {
        HStack(spacing: CGFloat(appSize.scaled(8))) {
            if offersYearSteps {
                stepButton(forward: false)
            }
            Text(verbatim: String(year))
                .scaledFont(.headline)
                .monospacedDigit()
            if offersYearSteps {
                stepButton(forward: true)
            }
        }
        .scaledFont(.body)
    }

    /// The button that steps the year forward, or back when `forward` is
    /// false, off while that step isn't offered.
    @ViewBuilder
    private func stepButton(forward: Bool) -> some View {
        if forward {
            Button {
                stepYear(true)
            } label: {
                Label {
                    Text(
                        "Next Year",
                        comment: "What VoiceOver names the button after the year over Statistics' calendar.")
                } icon: {
                    Image(systemName: "chevron.forward")
                }
                .labelStyle(.iconOnly)
            }
            .disabled(!stepsForward)
        } else {
            Button {
                stepYear(false)
            } label: {
                Label {
                    Text(
                        "Previous Year",
                        comment: "What VoiceOver names the button before the year over Statistics' calendar.")
                } icon: {
                    Image(systemName: "chevron.backward")
                }
                .labelStyle(.iconOnly)
            }
            .disabled(!stepsBack)
        }
    }

    /// The column of the weekdays' initials, beside the rows, as the system
    /// writes them, from the first week whose seven days are all in the
    /// year, under a blank where the months' names go.
    private var weekdays: some View {
        VStack(alignment: .trailing, spacing: spacing) {
            Text(verbatim: " ")
                .scaledFont(.caption2)
                .frame(height: side)
            ForEach((calendar.weeks.first { !$0.contains(nil) } ?? []).compactMap { $0 }, id: \.day) { day in
                Text(day.day, format: .dateTime.weekday(.narrow))
                    .scaledFont(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(height: side)
            }
        }
        .scaledFrame(width: Self.weekdaysWidth, alignment: .trailing)
        .accessibilityHidden(true)
    }

    /// Over the column `column`, the short name of the month the state
    /// names there, as the system writes it, and a blank over the others. A
    /// name wider than its column runs on over the next ones' blanks.
    private func monthLabel(ofColumn column: Int) -> some View {
        Group {
            if let first = calendar.monthStarts[column] {
                Text(first, format: .dateTime.month(.abbreviated))
                    .foregroundStyle(.secondary)
            } else {
                Text(verbatim: " ")
            }
        }
        .scaledFont(.caption2)
        .fixedSize()
        .frame(width: side, height: side, alignment: .leading)
        .accessibilityHidden(true)
    }

    /// The cell of `day`: gray with no answer, green in three steps with
    /// some, fainter while it's to come, ringed while the keyboard's on it,
    /// saying its date and its answers to the pointer and to VoiceOver.
    private func cell(_ day: ReviewsOnADay) -> some View {
        let corner = CGFloat(appSize.scaled(2))
        let isRinged = hasKeyboard && day.day == ringed?.day
        let isToCome = calendar.isToCome(day)
        return RoundedRectangle(cornerRadius: corner)
            .fill(isToCome ? Color.secondary.opacity(0.07) : fill(ofLevel: calendar.level(of: day)))
            .overlay {
                if isRinged {
                    RoundedRectangle(cornerRadius: corner)
                        .strokeBorder(Color.accentColor, lineWidth: CGFloat(appSize.scaled(2)))
                }
            }
            .frame(width: side, height: side)
            .contentShape(.rect)
            .onTapGesture {
                ring(day.day)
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
    /// "Tuesday, October 6 · 14 answers", or its date alone while it's to
    /// come.
    private func sentence(of day: ReviewsOnADay) -> Text {
        if calendar.isToCome(day) {
            return Text(day.day, format: .dateTime.weekday(.wide).month(.wide).day())
        }
        return Text(
            "\(day.day, format: .dateTime.weekday(.wide).month(.wide).day()) · \(day.reviews) answers",
            comment: """
                What pointing at a day of Statistics' calendar shows, and VoiceOver says of it: the \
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
