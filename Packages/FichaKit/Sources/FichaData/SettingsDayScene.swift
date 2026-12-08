import FichaCore
import Foundation

/// A script of the day's scene (ADR 0062, #708): one of When Ficha shows
/// up's seven settings, or Advanced's Next day starts at (#710).
public enum DayScript: Sendable, Hashable, CaseIterable {
    case startAt
    case endAt
    case apart
    case cardsPerAppearance
    case reviewsADay
    case bringAlong
    case afterWaking
    /// Next day starts at: the day turns at the hour, and a review before
    /// it counts for the day before.
    case nextDayStartsAt
}

/// The day's scene as a script moves it.
public struct SettingsDayScene: Sendable {
    /// An appearance in the scene's day.
    public struct Appearance: Sendable, Equatable {
        /// When it comes, as a share of Ficha's day, from 0 at its start to
        /// 1 at the next day's, and past it into the next day for Next day
        /// starts at.
        public let at: Double
        /// How many cards it brings.
        public let cards: Int
        /// How many reviews the day had with it.
        public let reviews: Int
        /// Whether its reviews count for the next Ficha's day.
        public let countsForNextDay: Bool
    }

    /// What the script points at, over the day.
    public enum Callout: Sendable, Equatable {
        /// An hour, active hours' start or end, at its share of the day.
        case hour(Int, at: Double)
        /// A span of the day, as long as the setting's value.
        case span(from: Double, to: Double, length: Duration)
        /// The cards an appearance brings at most, over the first.
        case cards(Int, at: Double)
        /// The reviews the day had so far, and its limit, or nil for none.
        case reviews(limit: Int?)
    }

    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// Where the line sweeping the day is, as a share of the day.
        public let now: Double
        /// How many of the appearances it passed.
        public let shown: Int
        /// The reviews the appearances it passed brought.
        public let reviews: Int
        /// Whether it says how many cards wait for the next day.
        public let showsWaiting: Bool

        public init(now: Double, shown: Int, reviews: Int, showsWaiting: Bool) {
            self.now = now
            self.shown = shown
            self.reviews = reviews
            self.showsWaiting = showsWaiting
        }
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 8.0
    public let script: DayScript
    /// The bar of Ficha's day, with the active hours.
    public let bar: FichasDayBar
    /// The day's appearances, earliest first.
    public let appearances: [Appearance]
    /// How many of the script's cards due that day wait for the next.
    public let waitingForNextDay: Int
    /// When the Mac sleeps, as shares of the day, for After the Mac wakes.
    public let asleep: ClosedRange<Double>?
    public let callout: Callout
    /// The stretch of the day the scene shows, as shares of it, past 1 into
    /// the next day for Next day starts at.
    public let shows: ClosedRange<Double>
    /// Reduce Motion's still frame.
    public private(set) var stillFrame: Frame

    /// The scene for `script` with `settings` as they are, by `calendar`;
    /// or throws when the scheduler can't work out a card's standing.
    public init(_ script: DayScript, settings: ReviewSettings, calendar: Calendar) throws(SchedulingError) {
        self.script = script
        bar = FichasDayBar(settings)
        let day = MadeUpDay(settings: settings, bar: bar, calendar: calendar)
        let staging = Staging(script, settings: settings, day: day)
        let played =
            try script == .nextDayStartsAt
            ? Self.turn(of: day, settings: settings, calendar: calendar)
            : Self.play(staging, settings: settings, day: day, calendar: calendar)
        appearances = played.appearances
        waitingForNextDay = played.waiting
        asleep = staging.asleep.map { day.share(of: $0.lowerBound)...day.share(of: $0.upperBound) }
        let callout: Callout =
            switch script {
            case .startAt: .hour(settings.activeHours.start, at: day.share(of: day.activeStart))
            case .endAt: .hour(settings.activeHours.end, at: day.share(of: day.activeEnd))
            case .apart:
                Self.span(from: played.first ?? day.longest, length: settings.separation, day: day)
            case .cardsPerAppearance:
                .cards(settings.cardsPerAppearance, at: played.appearances.first?.at ?? day.share(of: day.longest))
            case .reviewsADay: .reviews(limit: settings.reviewsADay)
            case .bringAlong:
                Self.span(from: staging.due.first ?? day.longest, length: settings.lookAhead, day: day)
            case .afterWaking:
                Self.span(
                    from: staging.asleep?.upperBound ?? day.longest, length: settings.waitAfterWaking, day: day)
            case .nextDayStartsAt: .hour(settings.dayStartsAtHour, at: 1)
            }
        self.callout = callout
        shows = Self.stretch(script, appearances: played.appearances, callout: callout, asleep: asleep)
        // A placeholder, until the frame it stands for is worked out.
        stillFrame = Frame(now: 0, shown: 0, reviews: 0, showsWaiting: false)
        stillFrame = frame(swept: 1)
    }

    /// The hours under the stretch the scene shows, at its start, middle and
    /// end, by the clock: past midnight, from 0 again.
    public var hourMarks: [Int] {
        [shows.lowerBound, (shows.lowerBound + shows.upperBound) / 2, shows.upperBound]
            .map { (bar.dayStartsAtHour + Int(($0 * 24).rounded())) % 24 }
    }

    /// The frame `seconds` into the loop, which a time past it, or before
    /// it, wraps into. The line rests at the stretch's start for 0.3
    /// seconds, sweeps it over 6.5, and rests at its end, where the scene
    /// says how many cards wait for the next day, until the loop ends: our
    /// own moments, and provisional.
    public func frame(at seconds: Double) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: Self.loop)
        // To a thousandth of a second, so a time and the same time a loop
        // later make the same frame.
        let time = ((remainder < 0 ? remainder + Self.loop : remainder) * 1000).rounded() / 1000
        return frame(swept: min(1, max(0, (time - Self.rests) / Self.sweeps)))
    }

    /// How long the line rests at the stretch's start, and sweeps it, in
    /// seconds.
    private static let rests = 0.3
    private static let sweeps = 6.5

    /// The frame with the line `progress` of the way, from 0 to 1, along
    /// the stretch the scene shows.
    private func frame(swept progress: Double) -> Frame {
        let now = progress == 1 ? shows.upperBound : shows.lowerBound + progress * (shows.upperBound - shows.lowerBound)
        let passed = appearances.filter { $0.at <= now }
        return Frame(now: now, shown: passed.count, reviews: passed.last?.reviews ?? 0, showsWaiting: progress == 1)
    }

    /// A span of the day from `start`, `length` long.
    private static func span(from start: Date, length: Duration, day: MadeUpDay) -> Callout {
        .span(from: day.share(of: start), to: day.share(of: start.adding(length)), length: length)
    }

    /// The stretch of the day the scene shows: the whole day for Start at
    /// and End at, whose hours it points at; four hours either side of the
    /// next day's start for Next day starts at; and otherwise from the hour
    /// before the first thing it shows to the hour after the last, four
    /// hours at least, so the appearances don't crowd each other, and an
    /// even number of them, so the hour under its middle is a whole one.
    private static func stretch(
        _ script: DayScript, appearances: [Appearance], callout: Callout, asleep: ClosedRange<Double>?
    ) -> ClosedRange<Double> {
        var moments = appearances.map(\.at)
        if case .span(let from, let to, _) = callout {
            moments += [from, to]
        }
        if let asleep {
            moments += [asleep.lowerBound, asleep.upperBound]
        }
        // Next day starts at's: four hours either side of the day's turn.
        if script == .nextDayStartsAt {
            return 20.0 / 24...28.0 / 24
        }
        guard script != .startAt, script != .endAt, let first = moments.min(), let last = moments.max() else {
            return 0...1
        }
        // In whole hours, against a share's rounding.
        var from = max(0, Int((first * 24 + 1e-9).rounded(.down)) - 1)
        var to = min(24, max(from + 4, Int((last * 24 - 1e-9).rounded(.up)) + 1))
        if (to - from) % 2 == 1 {
            if to < 24 {
                to += 1
            } else {
                from -= 1
            }
        }
        return Double(from) / 24...Double(to) / 24
    }

    /// Next day starts at's two reviews, answered an hour and a half before
    /// the next day's start and an hour and a half after it, each counted
    /// for the Ficha's day it's in, as the day's start puts it
    /// (`Calendar.startOfFichasDay(for:startingAt:)`).
    private static func turn(
        of day: MadeUpDay, settings: ReviewSettings, calendar: Calendar
    ) -> (appearances: [Appearance], first: Date?, waiting: Int) {
        let times = [day.end.addingTimeInterval(-90 * 60), day.end.addingTimeInterval(90 * 60)]
        let appearances = times.map { time in
            Appearance(
                at: day.share(of: time), cards: 1, reviews: 1,
                countsForNextDay: calendar.startOfFichasDay(for: time, startingAt: settings.dayStartsAtHour) >= day.end)
        }
        return (appearances, times.first, 0)
    }

    /// The appearances the planner brings in the made-up day, and how many
    /// of the cards due in it are left for the next. Walking time forward
    /// from the day's start, each comes at the first time the planner says
    /// it shows up, and its cards are answered Good at once, as one an
    /// appearance brings; the next is asked for once the separation passed,
    /// or the planner's reason not to show up ends.
    private static func play(
        _ staging: Staging, settings: ReviewSettings, day: MadeUpDay, calendar: Calendar
    ) throws(SchedulingError) -> (appearances: [Appearance], first: Date?, waiting: Int) {
        let cards = staging.due.indices.map { index in
            (
                id: Int64(index + 1), standing: CardStanding.inReviews, decks: ["Deck"], bothWays: false,
                createdAt: day.start.addingTimeInterval(-30 * 86_400)
            )
        }
        var log = staging.due.enumerated().map { index, due in
            // Graduated, with Anki's starting ease, as a placement of a day or
            // more needs one.
            ReviewLogEntry(
                placing: Int64(index + 1), on: Placement(interval: .seconds(3 * 86_400), due: due, ease: 2.5),
                at: due.addingTimeInterval(-3 * 86_400))
        }
        var brought: Set<Int64> = []
        var appearances: [Appearance] = []
        var first: Date?
        var reviews = 0
        var lastClosing: Date?
        var time = day.start
        // A day takes far fewer: one for each appearance, at most one for
        // each card, and one for each hour outside active hours.
        var steps = 0
        while time < day.end, steps < 1_000 {
            steps += 1
            var signals = SceneSignals()
            if let asleep = staging.asleep {
                signals.isAsleep = asleep.contains(time)
                signals.lastWake = time >= asleep.upperBound ? asleep.upperBound : nil
            }
            let nextDue = staging.due.enumerated()
                .filter { !brought.contains(Int64($0.offset + 1)) && $0.element > time }.map(\.element).min()
            switch try settings.appearance(
                cards: CardsInReviews(cards, log: log), lastClosing: lastClosing, signals: signals, now: time,
                calendar: calendar)
            {
            case .show(let picked):
                let ways = picked.reviews + picked.reviewsAhead + [picked.newWay].compactMap(\.self)
                for way in ways {
                    brought.insert(way.cardID)
                    log.append(
                        ReviewLogEntry(
                            cardID: way.cardID, way: way.way, kind: .review(.good), answeredAt: time,
                            responseTime: .seconds(3), trigger: .appearance))
                }
                reviews += ways.count
                appearances.append(
                    Appearance(at: day.share(of: time), cards: ways.count, reviews: reviews, countsForNextDay: false))
                first = first ?? time
                lastClosing = time
                time = time.adding(settings.separation)
            case .notNow(.asleep):
                time = staging.asleep?.upperBound ?? day.end
            case .notNow(.outsideActiveHours):
                time = calendar.dateInterval(of: .hour, for: time)?.end ?? day.end
            case .notNow(.nothingDue), .notNow(.suppressed):
                time = nextDue ?? day.end
            case .notNow(let reason):
                time = reason.until ?? day.end
            }
        }
        let waiting = staging.due.enumerated()
            .filter { !brought.contains(Int64($0.offset + 1)) && $0.element < day.end }.count
        return (appearances, first, waiting)
    }
}

/// The made-up day a script of the day's scene plays: Ficha's day that
/// starts on 6 January 2026, a day with no change of the clock, with its
/// active hours, which may pass its start, as the bar of Ficha's day shows
/// them, in one stretch or two (ADR 0045).
private struct MadeUpDay {
    let start: Date
    let end: Date
    /// When active hours start and end in it: where the bar's stretch
    /// starting at Start at's hour starts, and where the one ending at End
    /// at's hour ends, which, when the hours pass the day's start, are the
    /// day's two stretches.
    let activeStart: Date
    let activeEnd: Date
    /// How long the stretch from `activeStart` lasts, and the one up to
    /// `activeEnd`.
    let afterStart: TimeInterval
    let beforeEnd: TimeInterval
    /// The bar's longest stretch, which the scripts that aren't about the
    /// hours play in, and how long it lasts.
    let longest: Date
    let longestLasts: TimeInterval

    init(settings: ReviewSettings, bar: FichasDayBar, calendar: Calendar) {
        let dayStart = settings.dayStartsAtHour
        // A calendar has every hour of that day and the next, so the date
        // it can't make never comes.
        func hour(_ hour: Int, nextDay: Bool) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 1, day: nextDay ? 7 : 6, hour: hour))
                ?? Date(timeIntervalSinceReferenceDate: 0)
        }
        let start = hour(dayStart, nextDay: false)
        self.start = start
        end = hour(dayStart, nextDay: true)
        func into(_ hours: Int) -> Date {
            start.addingTimeInterval(Double(hours) * 3_600)
        }
        let hours = settings.activeHours
        // Hours into the day, the end's 1 to 24.
        let startsAt = (hours.start - dayStart + 24) % 24
        let endsAt = (hours.end - dayStart + 23) % 24 + 1
        let spans = bar.spans
        // The bar always has a stretch that starts at Start at's hour and
        // one that ends at End at's, so the stretches made up here never
        // come.
        let first = spans.first { $0.from == startsAt } ?? FichasDayBar.Span(from: startsAt, to: 24)
        let last = spans.first { $0.to == endsAt } ?? FichasDayBar.Span(from: 0, to: endsAt)
        let longest =
            spans.max { $0.to - $0.from < $1.to - $1.from } ?? FichasDayBar.Span(from: startsAt, to: endsAt)
        activeStart = into(first.from)
        afterStart = Double(first.to - first.from) * 3_600
        activeEnd = into(last.to)
        beforeEnd = Double(last.to - last.from) * 3_600
        self.longest = into(longest.from)
        longestLasts = Double(longest.to - longest.from) * 3_600
    }

    /// Where `time` is in the day, as a share of it.
    func share(of time: Date) -> Double {
        time.timeIntervalSince(start) / end.timeIntervalSince(start)
    }
}

/// What a script stages in the made-up day: when each of its cards is due,
/// earliest first, and when the Mac sleeps, for After the Mac wakes. Each
/// script's moments are our own, and provisional: Start at's and End at's
/// at their hours, and the others' a few hours into the active hours'
/// longest stretch, so the planner's rule each shows plays alone, as many
/// as in the defaults' active hours, and closer together in a shorter one, so
/// the cards are due within it; the settings' own lengths, such as the
/// separation, stay as they are, so in a short stretch an appearance may
/// not come before it ends, as the planner says.
private struct Staging {
    let due: [Date]
    let asleep: Range<Date>?

    init(_ script: DayScript, settings: ReviewSettings, day: MadeUpDay) {
        let minute = 60.0
        let hour = 60 * minute
        // An hour of the defaults' stretch, in the longest one.
        let defaults = ReviewSettings.defaults.activeHours
        let lasts = Double((defaults.end - defaults.start + 24) % 24) * hour
        let stretched = hour * min(1, day.longestLasts / lasts)
        let start = day.longest
        func cards(_ count: Int, at time: Date) -> [Date] {
            Array(repeating: time, count: max(0, count))
        }
        var asleep: Range<Date>?
        let due: [Date]
        switch script {
        case .startAt:
            // Due an hour before active hours start, which, when they start
            // as Ficha's day does, is the day before, so they come at once,
            // and then within them.
            due =
                cards(3, at: day.activeStart.addingTimeInterval(-hour))
                + cards(2, at: day.activeStart.addingTimeInterval(min(4 * hour, day.afterStart / 2)))
        case .endAt:
            // Due before they end, and after.
            due =
                cards(2, at: day.activeEnd.addingTimeInterval(-min(2 * hour, day.beforeEnd / 2)))
                + cards(2, at: day.activeEnd.addingTimeInterval(30 * minute))
        case .apart:
            // One more than an appearance brings, so a second comes.
            let time = start.addingTimeInterval(2 * stretched)
            due =
                cards(settings.cardsPerAppearance, at: time) + cards(1, at: time.addingTimeInterval(5 * minute))
        case .cardsPerAppearance:
            due = cards(settings.cardsPerAppearance + 2, at: start.addingTimeInterval(3 * stretched))
        case .reviewsADay:
            // Four more than the limit, or than 20 with none.
            due = cards(min(104, (settings.reviewsADay ?? 20) + 4), at: start)
        case .bringAlong:
            // One due, and one halfway through the look-ahead, or ten
            // minutes later with none.
            let time = start.addingTimeInterval(5 * stretched)
            let later = settings.lookAhead > .zero ? settings.lookAhead.timeInterval / 2 : 10 * minute
            due = cards(1, at: time) + cards(1, at: time.addingTimeInterval(later))
        case .nextDayStartsAt:
            // Its reviews are answered, not brought (`SettingsDayScene.turn`).
            due = []
        case .afterWaking:
            // Due while the Mac sleeps, from six hours into the stretch to
            // seven.
            let sleeps = start.addingTimeInterval(6 * stretched)
            asleep = sleeps..<sleeps.addingTimeInterval(stretched)
            due = cards(1, at: sleeps.addingTimeInterval(stretched / 2))
        }
        self.due = due
        self.asleep = asleep
    }
}
