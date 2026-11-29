import FichaCore
import FichaData
import Testing

/// Tests on the reviews a day as Settings' Interruptions sets them (#581,
/// ADR 0046): what its row offers, and the number a device keeps them as, in
/// the app's preferences and in what the app hands its widget.
struct ReviewsADaySettingTests {
    @Test(
        "Reviews a day, at most offers 10, 20, 30, 50 and 100, with a number kept from elsewhere among them, then No limit",
        .bug(id: 581))
    func theRowOffersThem() {
        let atTwenty = ReviewsADayMenu(20).choices
        let withNoLimit = ReviewsADayMenu(nil).choices
        let atForty = ReviewsADayMenu(40).choices

        #expect(atTwenty == [10, 20, 30, 50, 100, nil])
        #expect(withNoLimit == [10, 20, 30, 50, 100, nil])
        #expect(atForty == [10, 20, 30, 40, 50, 100, nil])
    }

    @Test(
        "the reviews a day read back from the number a device keeps them as, and No limit reads as no limit",
        .bug(id: 581), arguments: [10, 20, 30, 50, 100, 7, nil] as [Int?])
    func theyReadBack(reviewsADay: Int?) throws {
        let kept = StoredReviewsADay(reviewsADay).stored
        let read = try #require(StoredReviewsADay(stored: kept))

        #expect(read.reviewsADay == reviewsADay)
    }

    @Test("No limit is kept as 0, and a number below it is none the app keeps", .bug(id: 581))
    func noLimitIsKeptAsZero() {
        #expect(StoredReviewsADay(nil).stored == 0)
        #expect(StoredReviewsADay(stored: -1) == nil)
    }

    @Test(
        "a device that keeps no reviews a day reads Ficha's 20, as the preferences and the widget's handover read them, and No limit kept reads as no limit",
        .bug(id: 581))
    func noneKeptReadsTwenty() throws {
        let handedNone = try #require(WidgetSettings(cardsPerAppearance: 5, reviewsADay: nil))

        #expect(StoredReviewsADay.reviewsADay(kept: nil) == 20)
        #expect(StoredReviewsADay.reviewsADay(kept: StoredReviewsADay(nil)) == nil)
        #expect(handedNone.reviewsADay == 20)
    }
}
