import Foundation

/// What the widget shows of the cards in Lucas's reviews at a time (#171):
/// the way review now would start with, or when the next one comes.
public enum NextWay: Sendable, Equatable {
    /// The way review now would start with: the first due way, or else the
    /// new way, for its first review.
    case waiting(CardWay, isNew: Bool)
    /// No way waits, and the next one comes at this time.
    case comesAt(Date)
    /// No way waits, and none comes as time passes: Lucas has to do
    /// something first, such as add cards or set a deck aside no longer.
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
    /// the reviews a day hold due ways back (ADR 0046), as Ficha's next day
    /// starts (ADR 0045).
    public func nextWayTimeline(
        cards: CardsInReviews,
        from now: Date,
        calendar: Calendar
    ) throws(SchedulingError) -> NextWayTimeline {
        let standings = try cards.standings(with: scheduler)
        let nextDay = calendar.startOfNextFichasDay(after: now, startingAt: dayStartsAtHour)
        let newWaysWait = standings.ways.contains { $0.standing == .new } && bringsNewCard(after: 0, metToday: 0)
        let heldBack = todaysDue(after: standings, dueBy: nextDay, now: now, calendar: calendar).waiting > 0
        let changes = WidgetChanges(
            dueTimes: standings.ways.compactMap(\.standing.due), nextDay: newWaysWait || heldBack ? nextDay : nil)
        /// The way review now would start with at `time`, or nil when it
        /// brings none.
        func waiting(at time: Date) -> NextWay? {
            let picked = pickCards(after: standings, of: cards, dueBy: time, now: time, calendar: calendar)
            if let due = picked.reviews.first {
                return .waiting(due, isNew: false)
            }
            return picked.newWay.map { .waiting($0, isNew: true) }
        }
        // Review now's way from now on, at now and at each time after it
        // that may change it, up to the most times the widget looks at.
        var looks = [(time: now, way: waiting(at: now))]
        var changesEnd = false
        while looks.count <= Self.mostWidgetLooks, let last = looks.last {
            guard let change = changes.first(after: last.time) else {
                changesEnd = true
                break
            }
            looks.append((time: change, way: waiting(at: change)))
        }
        // What the widget shows at each look: review now's way, or else when
        // the next look that brings one comes, or that none comes once the
        // changes end. Past the last look, when the next change comes.
        let afterTheLooks = changesEnd ? nil : looks.last.flatMap { changes.first(after: $0.time) }
        var comes = afterTheLooks.map(NextWay.comesAt) ?? .noneComing
        var shown: [NextWay] = []
        for look in looks.reversed() {
            if let way = look.way {
                shown.append(way)
                comes = .comesAt(look.time)
            } else {
                shown.append(comes)
            }
        }
        var entries: [NextWayTimeline.Entry] = []
        for (look, nextWay) in zip(looks, shown.reversed()) where nextWay != entries.last?.nextWay {
            entries.append(NextWayTimeline.Entry(date: look.time, nextWay: nextWay))
            if entries.count == Self.mostWidgetEntries {
                return NextWayTimeline(entries: entries, refreshAt: look.time)
            }
        }
        return NextWayTimeline(entries: entries, refreshAt: changesEnd ? nil : looks.last?.time)
    }
}

/// The times what the widget shows may change on its own: as a way comes
/// due, and as Ficha's next day starts, when new ways wait for the next day's
/// new cards, or the reviews a day hold due ways back before it (ADR 0046).
/// Only that day's start: from then on Lucas has met no new card and had no
/// review on any day, since the timeline has him rate nothing, so the days
/// after it change nothing.
private struct WidgetChanges {
    /// When each started way is due, in order, each time once.
    let dueTimes: [Date]
    /// When Ficha's next day starts, when new ways or held-back ways wait,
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
