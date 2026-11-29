import FichaCore

// The reviews a day (ADR 0046) as Settings' Interruptions sets them (#581),
// each device's own: what its row Reviews a day, at most offers, and the
// number a device keeps them as. The app draws the row, and keeps its texts.

/// What Interruptions' Reviews a day, at most offers, for `reviewsADay`, the
/// settings' own: 10, 20, 30, 50 and 100, with the settings' among them when
/// it's another number, smallest first, then No limit.
public struct ReviewsADayMenu: Sendable, Equatable {
    /// The choices, in their order: a number of reviews a day, or nil, No
    /// limit, last.
    public let choices: [Int?]

    /// The menu for `reviewsADay`, at least 1, or nil for no limit.
    public init(_ reviewsADay: Int?) {
        let counts = Set([10, 20, 30, 50, 100] + (reviewsADay.map { [$0] } ?? [])).sorted()
        choices = counts.map(Optional.some) + [nil]
    }
}

/// The reviews a day (ADR 0046) as a device keeps them, which Settings'
/// Interruptions sets (#581): a number, in the app's preferences and in what
/// the app hands its widget, never synced. A number of 1 or more is the
/// reviews a day, and 0 is No limit, so a device that keeps none follows
/// Ficha's 20.
public struct StoredReviewsADay: Sendable, Equatable {
    /// The reviews a day, at least 1, or nil for no limit, as
    /// `ReviewSettings.reviewsADay` holds them.
    public let reviewsADay: Int?

    /// The reviews a day `reviewsADay` says, at least 1, or nil for no
    /// limit, as `ReviewSettings` holds them.
    public init(_ reviewsADay: Int?) {
        self.reviewsADay = reviewsADay
    }

    /// The reviews a day kept as `stored`, or nil for a number the app never
    /// keeps, below 0, as one edited by hand.
    public init?(stored: Int) {
        switch stored {
        case 0: reviewsADay = nil
        case 1...: reviewsADay = stored
        default: return nil
        }
    }

    /// The number they're kept as: the reviews a day, or 0 for no limit.
    public var stored: Int {
        reviewsADay ?? 0
    }

    /// The reviews a day `kept` says, or Ficha's 20 when a device keeps none,
    /// as its preferences keep none while they're Ficha's, and as an app
    /// before #581 handed its widget none: at least 1, or nil for no limit.
    public static func reviewsADay(kept: StoredReviewsADay?) -> Int? {
        (kept ?? StoredReviewsADay(ReviewSettings.defaults.reviewsADay)).reviewsADay
    }
}
