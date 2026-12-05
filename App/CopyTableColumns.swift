import AppKit
import FichaCore

/// The columns of Settings' table of copies, under Backups, each with its
/// header and its widths in the app's language, which the table draws them
/// at. Saved is as wide as its dates and Size as its sizes, and Kind takes
/// what they leave it, down to its header, its texts wrapping, so that every
/// column shows whole within the width the tab names give Settings.
struct CopyTableColumns {
    let saved: FittedColumn
    let kind: FittedColumn
    let size: FittedColumn

    /// How the Saved column shows when a copy was saved, which its width
    /// measures too.
    static let savedAt = Date.FormatStyle(date: .abbreviated, time: .shortened)

    /// The columns of a table `tableWidth` wide, with Saved's dates as they
    /// show at `now`, its cells' texts at the app's size, `size`. Size is 80
    /// points, as in English, grown with the size, or as wide as its header
    /// and the longest size, such as 999.9 MB, need.
    init(now: Date, tableWidth: CGFloat, at size: CardSize) {
        saved = FittedColumn(
            String(localized: "Saved", comment: "Settings, under Backups: the column of when a copy was saved."),
            cells: ColumnWidth.dateTexts(Self.savedAt, inEachMonthOf: now), sorts: false, at: size)
        let sizeWidth = CGFloat(size.scaled(80))
        self.size = FittedColumn(
            String(localized: "Size", comment: "Settings, under Backups: the column of what each copy weighs."),
            cells: [Int64(999_900_000).formatted(.byteCount(style: .file))], sorts: false, at: size,
            min: sizeWidth, max: sizeWidth)
        // What Size leaves Saved and Kind, in the full-width style of a table
        // in a grouped form, which has no scroller there, even with a mouse.
        let room = tableWidth - ColumnWidth.tableSpacing(columns: 3, edges: 6, scroller: false) - self.size.min
        // SwiftUI starts a column at its ideal width, or at its least without
        // one, as Saved, and widens the columns alike to fill the table, but
        // doesn't narrow them to fit it as it opens: a table short of room
        // then pushes its last column out of sight. So Kind starts as wide as
        // Saved, and the two share the room equally, as in English; or, where
        // Saved's dates need more than half of it, as Spanish's do, Kind takes
        // what they leave.
        kind = FittedColumn(
            String(localized: "Kind", comment: "Settings, under Backups: the column of each copy's kind."),
            sorts: false, at: size, ideal: min(saved.min, room - saved.min))
    }
}
