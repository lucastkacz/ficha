import Foundation

/// What the widget shows of the cards in Lucas's reviews at a time (#171):
/// the way review now would start with, or when the next one comes.
public enum NextWay: Sendable, Equatable {
    /// The way review now would start with: the first due way today brings,
    /// or else the new way, for its first review.
    case waiting(CardWay, isNew: Bool)
    /// Review now would bring no way, and the next one comes at this time.
    case comesAt(Date)
    /// Review now would bring no way, and none comes as time passes: Lucas
    /// has to do something first, such as add cards or set a deck aside no
    /// longer.
    case noneComing
}

/// What the widget shows from a time on, as if Lucas rated nothing in
/// between: an entry at that time, and one at the very time what it shows
/// changes, each time it does. WidgetKit takes them at least 5 minutes apart,
/// which the widget's own timeline sees to.
public struct NextWayTimeline: Sendable, Equatable {
    /// What the widget shows from a time on, until the next entry.
    public struct Entry: Sendable, Equatable {
        public let date: Date
        public let nextWay: NextWay
    }

    /// The entries, the first at the time the timeline starts.
    public let entries: [Entry]
    /// When to work the timeline out again, as it stopped before what the
    /// widget shows stops changing, or nil when only a change to the cards
    /// changes it.
    public let refreshAt: Date?
}

extension ReviewSettings {
    /// The most entries the widget's timeline has, and the most times it
    /// looks at, so the widget's extension works it out in a moment, however
    /// many cards Lucas has: a timeline that stops at them is worked out again
    /// from where it stopped.
    static let mostWidgetEntries = 30
    static let mostWidgetLooks = 200

    /// What the widget shows from `now` on, out of `cards`, by `calendar`,
    /// as `NextWayTimeline` says: the way review now would start with, as
    /// `pickCards` picks it, or when the next way comes, the first time it
    /// looks at after it that brings one. What it shows changes only as a way
    /// comes due, and, while new ways wait for the next day's new cards or
    /// due ways wait past the reviews a day (ADR 0046), as Ficha's next day
    /// starts (ADR 0045).
    public func nextWayTimeline(
        cards: CardsInReviews,
        from now: Date,
        calendar: Calendar
    ) throws(SchedulingError) -> NextWayTimeline {
        let standings = try currentStandings(of: cards, at: now, calendar: calendar)
        let nextDay = calendar.startOfNextFichasDay(after: now, startingAt: dayStartsAtHour)
        let newWaysWait = standings.ways.contains { $0.standing == .new } && bringsNewCard(after: 0, metToday: 0)
        let dueWaysWait = todaysDue(after: standings, dueBy: nextDay, now: now, calendar: calendar).waiting > 0
        let changes = WidgetChanges(
            dueTimes: standings.ways.compactMap(\.standing.due), nextDay: newWaysWait || dueWaysWait ? nextDay : nil)
        /// The way review now would start with at `time`, or nil when it
        /// brings none.
        func reviewNowWay(at time: Date) -> NextWay? {
            let picked = pickCards(after: standings, of: cards, dueBy: time, now: time, calendar: calendar)
            if let due = picked.reviews.first {
                return .waiting(due, isNew: false)
            }
            return picked.newWay.map { .waiting($0, isNew: true) }
        }
        // Review now's way at now and at each time after it that may change
        // it, up to the most times the widget looks at. A look that brings
        // none shows when the next look that brings one comes, or that none
        // comes once the changes end; past the last look, when the next
        // change comes.
        var entries: [NextWayTimeline.Entry] = []
        /// Adds what the widget shows from `time` on, when it changes what
        /// it showed; true once the timeline holds the most entries.
        func show(_ nextWay: NextWay, from time: Date) -> Bool {
            if nextWay != entries.last?.nextWay {
                entries.append(NextWayTimeline.Entry(date: time, nextWay: nextWay))
            }
            return entries.count == Self.mostWidgetEntries
        }
        /// Adds `nextWay` as what each of `looks`, which brought no way,
        /// shows; returns the time of the look the timeline stopped at once
        /// it held the most entries, or nil.
        func showFromEach(of looks: [Date], _ nextWay: NextWay) -> Date? {
            looks.first { show(nextWay, from: $0) }
        }
        var looksWithNone: [Date] = []
        var look: Date? = now
        var lastLook = now
        var looked = 0
        while let time = look, looked <= Self.mostWidgetLooks {
            looked += 1
            lastLook = time
            if let way = reviewNowWay(at: time) {
                if let full = showFromEach(of: looksWithNone, .comesAt(time)) {
                    return NextWayTimeline(entries: entries, refreshAt: full)
                }
                looksWithNone = []
                if show(way, from: time) {
                    return NextWayTimeline(entries: entries, refreshAt: time)
                }
            } else {
                looksWithNone.append(time)
            }
            look = changes.first(after: time)
        }
        let full = showFromEach(of: looksWithNone, look.map(NextWay.comesAt) ?? .noneComing)
        return NextWayTimeline(entries: entries, refreshAt: full ?? (look == nil ? nil : lastLook))
    }
}

/// The times what the widget shows may change on its own: as a way comes
/// due, and as Ficha's next day starts, when new ways wait for the next day's
/// new cards, or due ways wait past the reviews a day before it (ADR 0046).
/// Only that day's start: from then on Lucas has met no new card and had no
/// review on any day, since the timeline has him rate nothing, so the days
/// after it change nothing.
private struct WidgetChanges {
    /// When each started way is due, in order, each time once.
    let dueTimes: [Date]
    /// When Ficha's next day starts, when new ways or due ways wait for it,
    /// or nil.
    let nextDay: Date?

    init(dueTimes: [Date], nextDay: Date?) {
        self.dueTimes = Set(dueTimes).sorted()
        self.nextDay = nextDay
    }

    /// The first time after `time` that what the widget shows may change, or
    /// nil when it no longer changes on its own.
    func first(after time: Date) -> Date? {
        let nextDue = dueTimes.first { $0 > time }
        let nextDay = nextDay.flatMap { $0 > time ? $0 : nil }
        return [nextDue, nextDay].compactMap(\.self).min()
    }
}
