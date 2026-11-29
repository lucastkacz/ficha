import FichaCore

/// The reviews a day (ADR 0046) as a device keeps them, which Settings'
/// Interruptions sets (#581): a number, in the app's preferences and in what
/// the app hands its widget, never synced.
public struct StoredReviewsADay: Sendable, Equatable {
    /// The reviews a day, at least 1, or nil for no limit, as
    /// `ReviewSettings.reviewsADay` holds them.
    public let reviewsADay: Int?

    /// The reviews a day `reviewsADay` says, as `ReviewSettings` holds them.
    public init(_ reviewsADay: Int?) {
        // A stub, so the tests of #581 compile and fail.
        self.reviewsADay = ReviewSettings.defaults.reviewsADay
    }

    /// The reviews a day kept as `stored`.
    public init?(stored: Int) {
        // A stub, so the tests of #581 compile and fail.
        return nil
    }

    /// The number they're kept as.
    public var stored: Int {
        // A stub, so the tests of #581 compile and fail.
        -1
    }
}
