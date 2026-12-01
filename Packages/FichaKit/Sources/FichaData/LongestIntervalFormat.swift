import FichaCore
import Foundation

// How Settings' Advanced writes and reads the longest interval in its field
// (ADR 0050, #604): a number of days, or No limit at its most, 36,500 days,
// Anki's most (ADR 0025), which the scheduler keeps as it is.

/// The format of Advanced's Longest interval field: days as a number, and
/// `Scheduler.longestIntervalsInDays`' upper bound as the words for no
/// limit, which it reads back as that bound.
public struct LongestIntervalFormat: ParseableFormatStyle, Sendable {
    /// The words for no limit, which the app gives from its String Catalog.
    public let noLimit: String
    /// The locale numbers are written and read in.
    public let locale: Locale

    /// The format that writes the most as `noLimit`, and numbers in
    /// `locale`.
    public init(noLimit: String, locale: Locale = .autoupdatingCurrent) {
        self.noLimit = noLimit
        self.locale = locale
    }

    public func format(_ days: Int) -> String {
        days >= Scheduler.longestIntervalsInDays.upperBound
            ? noLimit : days.formatted(IntegerFormatStyle<Int>(locale: locale))
    }

    public var parseStrategy: Strategy {
        Strategy(noLimit: noLimit, locale: locale)
    }

    /// Reads what the user typed in the field: the words for no limit, in
    /// any case, as the most, or a number.
    public struct Strategy: ParseStrategy, Sendable {
        let noLimit: String
        let locale: Locale

        public func parse(_ value: String) throws -> Int {
            let typed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if typed.compare(noLimit, options: .caseInsensitive, locale: locale) == .orderedSame {
                return Scheduler.longestIntervalsInDays.upperBound
            }
            return try IntegerFormatStyle<Int>(locale: locale).parseStrategy.parse(typed)
        }
    }
}
