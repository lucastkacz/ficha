import FichaCore
import Foundation

// Settings' active hours, which may cross midnight, and the bar of Ficha's
// day under their menus (ADR 0045, #565), as the desktop mock draws them:
// what Start at and End at offer, where the bar shows the hours, and whether
// it warns that they pass the start of Ficha's day, with the button that
// starts the day where they end. The app draws them, and keeps the texts.

/// What Interruptions' Start at and End at offer, for active hours `hours`:
/// every hour but the one the other menu holds, so the two are never the
/// same, with End at's hours that come before Start at's said as the next
/// day's.
public struct ActiveHoursMenus: Sendable, Equatable {
    /// An hour End at offers.
    public struct End: Sendable, Equatable {
        /// The hour, from 1 to 24.
        public let hour: Int
        /// Whether it's the next day's, since it comes before Start at's.
        public let nextDay: Bool
    }

    /// The hours Start at offers, from 0 to 23.
    public let starts: [Int]
    /// The hours End at offers, from 1 to 24.
    public let ends: [End]

    /// The menus for `hours`.
    public init(_ hours: ActiveHours) {
        starts = []
        ends = []
    }
}

/// The bar of Ficha's day under Interruptions' menus: Ficha's day, from the
/// hour it starts at to the same hour the next day, with the active hours
/// inside it.
public struct FichasDayBar: Sendable, Equatable {
    /// A stretch of the bar the active hours fill, in hours from the start
    /// of Ficha's day, from 0 to 24.
    public struct Span: Sendable, Equatable {
        public let from: Int
        public let to: Int

        public init(from: Int, to: Int) {
            self.from = from
            self.to = to
        }
    }

    /// The hour Ficha's day starts at, by the device's clock, from 0 to 23,
    /// which the bar's ends say.
    public let dayStartsAtHour: Int
    /// The stretches the active hours fill, earliest first: one while they
    /// fit in the day, or two, at the bar's ends, while they pass its start.
    public let spans: [Span]
    /// The hour the button starts the day at, the one active hours end at,
    /// while they pass the start of Ficha's day, for the bar to warn so and
    /// offer it: nil while they fit in the day.
    public let offeredDayStart: Int?

    /// The bar for `settings`' active hours and the hour their Ficha's day
    /// starts at.
    public init(_ settings: ReviewSettings) {
        dayStartsAtHour = settings.dayStartsAtHour
        spans = []
        offeredDayStart = nil
    }

    /// `settings` once the button started Ficha's day at `offeredDayStart`,
    /// or as they were while the bar offers none.
    public func startingTheDay(_ settings: ReviewSettings) -> ReviewSettings {
        settings
    }
}

extension ActiveHours {
    /// The active hours the app's preferences keep as two numbers, the hour
    /// they start at and the one they end at, which comes before it when
    /// they cross midnight: nil unless they make active hours.
    public init?(stored: [Int]) {
        return nil
    }

    /// The two numbers the app's preferences keep them as.
    public var stored: [Int] {
        []
    }
}
