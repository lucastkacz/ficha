import FichaCore
import FichaData
import Testing

/// Tests on the number a device keeps the reviews a day as (#581, ADR 0046),
/// in the app's preferences and in what the app hands its widget, which
/// Settings' Interruptions sets.
struct StoredReviewsADayTests {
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
        "with none kept, the reviews a day read 20, Ficha's, in the preferences and in what the app hands the widget",
        .bug(id: 581))
    func noneKeptReadsTwenty() throws {
        let handedNone = try #require(WidgetSettings(cardsPerAppearance: 5, reviewsADay: nil))

        #expect(ReviewSettings.defaults.reviewsADay == 20)
        #expect(handedNone.reviewsADay == 20)
    }
}
