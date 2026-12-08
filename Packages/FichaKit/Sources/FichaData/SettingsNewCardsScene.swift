import FichaCore
import Foundation

// How fast?'s and Up next's scripts (ADR 0062, #709), on the day's scene's
// line, laid over days instead of hours: the new cards each day brings, by
// the pace, and the day each deck is met. Every day comes from the queue's
// own finish dates (`ReviewSettings.queue(of:now:calendar:)`), each card
// put in a deck of its own, so the scene never copies its rules. The app
// draws it (`App/SettingAnimationView.swift`), and keeps the texts.

/// A script of How fast? and Up next (ADR 0062, #709).
public enum NewCardsScript: Sendable, Hashable, CaseIterable {
    /// How fast?: new cards come in each day by the pace, and the deck is
    /// met sooner or later.
    case howFast
    /// Up next: decks in a row, new cards coming from the first, and from
    /// the next once it's met.
    case upNext
}

/// The days new cards come in, on the line of the day's scene, as a script
/// moves it, a function of the time in its loop, given to it. Each script
/// plays made-up decks from a made-up day, ten minutes into active hours,
/// when today still brings the pace's new cards: How fast? one deck of 8
/// new cards, Up next two, of 3 and 5. A line sweeps the days as the day's
/// scene sweeps its hours, in its 8-second loop, and the decks are met as
/// it passes their days. These numbers are our own, and provisional.
public struct SettingsNewCardsScene: Sendable {
    /// A deck of the script's.
    public struct Deck: Sendable, Equatable {
        /// How many new cards it has.
        public let newCards: Int
        /// The day it's met in full, from 0, today, or nil with no new cards
        /// a day.
        public let metOnDay: Int?
    }

    /// A day new cards come in.
    public struct Day: Sendable, Equatable {
        /// Which, from 0, today.
        public let index: Int
        /// How many new cards it brings from each deck, in the decks' order.
        public let cards: [Int]
    }

    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// Where the line sweeping the days is, in days from today's start.
        public let now: Double
        /// How many of the days it passed the middle of.
        public let shown: Int
        /// How many decks are met by then.
        public let met: Int
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 8.0
    public let script: NewCardsScript
    /// The new cards a day, the pace's.
    public let newCardsPerDay: Int
    /// The decks, in the queue's order.
    public let decks: [Deck]
    /// The days new cards come in, from today, in order.
    public let days: [Day]
    /// How many days the line shows: every day new cards come in, and one
    /// past the last, four at least.
    public let shows: Int
    /// Reduce Motion's still frame: every day passed, every deck met.
    public private(set) var stillFrame: Frame

    /// How long the line rests at the start, and sweeps, in seconds: the
    /// day's scene's.
    private static let rests = 0.3
    private static let sweeps = 6.5

    /// The scene for `script` with `settings` as they are, by `calendar`.
    public init(_ script: NewCardsScript, settings: ReviewSettings, calendar: Calendar) {
        self.script = script
        newCardsPerDay = settings.newCardsPerDay
        let sizes =
            switch script {
            case .howFast: [8]
            case .upNext: [3, 5]
            }
        // Ten minutes into active hours, on a day with no change of the
        // clock. A calendar has every hour of that day, so the date it can't
        // make never comes.
        let now =
            calendar.date(
                from: DateComponents(year: 2026, month: 1, day: 6, hour: settings.activeHours.start, minute: 10))
            ?? Date(timeIntervalSinceReferenceDate: 0)
        let today = calendar.calendarDay(ofFichasDayOf: now, startingAt: settings.dayStartsAtHour)
        // Each card in a deck of its own, in the queue's order, so the
        // queue's finish date of each is the day it comes.
        var cards: [(id: Int64, standing: CardStanding, decks: [String], bothWays: Bool, createdAt: Date)] = []
        for (deck, size) in sizes.enumerated() {
            for card in 0..<size {
                let id = Int64(cards.count + 1)
                cards.append(
                    (
                        id: id, standing: .inReviews, decks: [Self.name(deck: deck, card: card)], bothWays: false,
                        createdAt: now.addingTimeInterval(Double(id) * 60 - 30 * 86_400)
                    ))
            }
        }
        let queue = settings.queue(of: CardsInReviews(cards, log: []), now: now, calendar: calendar)
        let dayOf = Dictionary(
            queue.compactMap { queued in
                queued.finish.flatMap { finish in
                    calendar.dateComponents([.day], from: today, to: finish.soonest).day.map { (queued.deck, $0) }
                }
            },
            uniquingKeysWith: { first, _ in first })
        decks = sizes.enumerated().map { deck, size in
            let days = (0..<size).map { dayOf[Self.name(deck: deck, card: $0)] }
            return Deck(newCards: size, metOnDay: days.contains(nil) ? nil : days.compactMap(\.self).max())
        }
        let last = dayOf.values.max()
        days = (0..<(last.map { $0 + 1 } ?? 0)).map { index in
            Day(
                index: index,
                cards: sizes.enumerated().map { deck, size in
                    (0..<size).count { dayOf[Self.name(deck: deck, card: $0)] == index }
                })
        }
        shows = max(4, (last ?? 0) + 2)
        // A placeholder, until the frame it stands for is worked out.
        stillFrame = Frame(now: 0, shown: 0, met: 0)
        stillFrame = frame(swept: 1)
    }

    /// The made-up deck the `card`th card of deck `deck` is put in alone.
    private static func name(deck: Int, card: Int) -> String {
        "\(deck)-\(1_000 + card)"
    }

    /// The frame `seconds` into the loop, which a time past it, or before
    /// it, wraps into. The line rests at the first day's start for 0.3
    /// seconds, sweeps the days over 6.5, and rests at their end, as the
    /// day's scene's.
    public func frame(at seconds: Double) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: Self.loop)
        // To a thousandth of a second, so a time and the same time a loop
        // later make the same frame.
        let time = ((remainder < 0 ? remainder + Self.loop : remainder) * 1000).rounded() / 1000
        return frame(swept: min(1, max(0, (time - Self.rests) / Self.sweeps)))
    }

    /// The frame with the line `progress` of the way, from 0 to 1, along the
    /// days shown: a day counts once the line passes its middle, where its
    /// mark is.
    private func frame(swept progress: Double) -> Frame {
        let now = progress * Double(shows)
        let shown = days.count { Double($0.index) + 0.5 <= now }
        let met = decks.count { deck in deck.metOnDay.map { Double($0) + 0.5 <= now } ?? false }
        return Frame(now: now, shown: shown, met: met)
    }
}
