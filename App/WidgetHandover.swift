import FichaData
import Foundation
import os

/// The widget's log, in the app and in the widget's extension, which both
/// compile this file: so a run with the widget reads from the log alone. Card
/// ids and ways only, never a card's content.
let widgetLogger = Logger(subsystem: "com.lucastkacz.ficha", category: "widget")

/// What the app hands its widget (#171), which runs in a sandbox of its own,
/// in a process of its own: the app and the widget's extension both compile
/// this file.
enum WidgetHandover {
    /// The scheme of the links a click on the widget opens the app with, which
    /// the app claims: `FICHA_URL_SCHEME` in `project.yml`, which the build
    /// writes in the app's Info.plist and in the extension's, one for each
    /// app, so a link opens the app whose widget made it. Nil when the
    /// Info.plist doesn't say, as a build outside Xcode's doesn't.
    static var linkScheme: String? {
        Bundle.main.object(forInfoDictionaryKey: "FichaURLScheme") as? String
    }

    /// Hands the widget `settings`, what it needs of this Mac's settings, which
    /// the app keeps in its own preferences, where the widget can't read
    /// them: in the defaults of the app's App Group, Apple's documented way
    /// to share data with an extension, where the app and its widget share
    /// the group (`AppVariant.groupDefaults`).
    /// A scratch run of Ficha Dev hands nothing over, since the widget shows
    /// Ficha Dev's own cards, with Ficha Dev's settings (#646).
    static func handOver(_ settings: WidgetSettings) {
        guard (try? AppVariant.current.scratchName) == nil else { return }
        let group = AppVariant.current.groupDefaults
        group?.set(StoredReviewsADay(settings.reviewsADay).stored, forKey: reviewsADayKey)
    }

    /// What the app handed the widget, or nil before it did, where the two
    /// don't share a group, or when what's there isn't what the app writes,
    /// which the log says. A Mac whose app handed over the cards per
    /// appearance too, before #573, keeps that number, which nothing reads.
    static func handedOver() -> WidgetSettings? {
        let group = AppVariant.current.groupDefaults
        guard let stored = group?.object(forKey: reviewsADayKey) else {
            return nil
        }
        guard let reviewsADay = (stored as? Int).flatMap(StoredReviewsADay.init(stored:)) else {
            widgetLogger.error("Ignored the reviews a day the app handed over, which aren't a number of 0 or more")
            return nil
        }
        return WidgetSettings(reviewsADay: reviewsADay)
    }
    /// The key of the reviews a day in the group's defaults, or 0 for no
    /// limit (`StoredReviewsADay`).
    private static let reviewsADayKey = "reviewsADay"
}
