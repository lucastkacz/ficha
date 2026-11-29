import FichaCore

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
}
