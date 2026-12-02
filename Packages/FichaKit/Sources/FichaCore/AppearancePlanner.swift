import Foundation

/// A situation in which Ficha holds appearances back so as not to interrupt
/// Lucas. Each raw value is how the appearance log names it.
public enum Suppression: String, CaseIterable, Sendable {
    /// A meeting: the camera or the microphone is in use.
    case meeting
    /// A video is playing.
    case video
    /// The app in front is in full screen.
    case fullScreen
    /// A Focus of macOS is on, and the user turned on "Hold back
    /// appearances" in the filter they added to it in System Settings.
    case focus

    /// Whether Lucas can turn it off in Settings. A Focus can't: its switch
    /// is Ficha's filter, in System Settings, so it always applies.
    public var isInSettings: Bool {
        self != .focus
    }
}

/// What the appearance planner decides at a moment: whether the review panel
/// shows up on its own, with which cards, each by id and the way it shows, or
/// why not (ADR 0003).
public enum AppearancePlan: Sendable, Equatable {
    /// The panel shows up now with these cards.
    case show(PanelCardIDs)
    /// It doesn't show up now, for this reason.
    case notNow(NoAppearance)
}

/// Why the review panel doesn't show up on its own at a moment.
public enum NoAppearance: Sendable, Equatable {
    /// The Mac or its screens are asleep.
    case asleep
    /// It's outside active hours.
    case outsideActiveHours
    /// The last appearance or review now closed less than the separation
    /// ago, so the next appearance waits until this time.
    case tooSoonAfterLastOne(until: Date)
    /// The Mac or its screens woke a moment ago, so an appearance waits until
    /// this time.
    case tooSoonAfterWaking(until: Date)
    /// No card is due that today brings, as due cards may wait past the
    /// reviews a day for another day (ADR 0046), and no new card may come in.
    case nothingDue
    /// An appearance would show up, but this suppression holds it back: the
    /// first of those on, in `Suppression`'s order, when there are several.
    case suppressed(Suppression)
    /// A suppression ended a moment ago, so an appearance waits until this
    /// time.
    case tooSoonAfterSuppression(until: Date)
}

/// An appearance planned ahead, as the iPhone schedules it (ADR 0010), and as
/// the Mac says when the next card comes (#601): when it comes, and the cards
/// it brings, each by id and the way it shows.
public struct PlannedAppearance: Sendable, Equatable {
    public let time: Date
    public let cardIDs: PanelCardIDs
}

extension NoAppearance {
    /// When an appearance may come, when it's known: once the separation, or
    /// the wait after waking or after a suppression, is over.
    public var until: Date? {
        switch self {
        case .tooSoonAfterLastOne(let until), .tooSoonAfterWaking(let until), .tooSoonAfterSuppression(let until):
            until
        case .asleep, .outsideActiveHours, .nothingDue, .suppressed: nil
        }
    }
}

extension ReviewSettings {
    /// Whether the review panel shows up on its own at `now`, out of `cards`,
    /// given when the last appearance or review now closed, if any did, and
    /// what `signals` says of the device. While it's awake, within active
    /// hours, by `calendar`'s clock, and once `separation` has passed since
    /// that closing and `waitAfterWaking` since the device woke, it shows up
    /// once a card review now brings today is due, within the reviews a day
    /// (ADR 0046), or, with none due, once a new card may come in, unless one
    /// of `suppressionsThatApply`, or a Focus, holds it back, or one of them
    /// ended less than `waitAfterSuppression` ago. It brings the cards review
    /// now would, along with those due within `lookAhead`.
    public func appearance(
        cards: CardsInReviews,
        lastClosing: Date?,
        signals: some DeviceSignals,
        now: Date,
        calendar: Calendar
    ) throws(SchedulingError) -> AppearancePlan {
        guard !signals.isAsleep else {
            return .notNow(.asleep)
        }
        guard activeHours.contains(calendar.component(.hour, from: now)) else {
            return .notNow(.outsideActiveHours)
        }
        if let until = lastClosing?.adding(separation), now < until {
            return .notNow(.tooSoonAfterLastOne(until: until))
        }
        if let until = signals.lastWake?.adding(waitAfterWaking), now < until {
            return .notNow(.tooSoonAfterWaking(until: until))
        }
        let standings = try currentStandings(of: cards, at: now, calendar: calendar)
        let horizon = now.adding(lookAhead)
        let picked = pickCards(after: standings, of: cards, dueBy: horizon, now: now, calendar: calendar)
        // A way due now that today brings, as the look-ahead only brings
        // others along.
        let isAnyCardDue = !todaysDue(after: standings, dueBy: now, now: now, calendar: calendar).due.isEmpty
        guard isAnyCardDue || picked.newWay != nil else {
            return .notNow(.nothingDue)
        }
        let applying = Suppression.allCases.filter { !$0.isInSettings || suppressionsThatApply.contains($0) }
        if let suppression = applying.first(where: signals.suppressions.contains) {
            return .notNow(.suppressed(suppression))
        }
        if let lastEnd = applying.compactMap({ signals.suppressionEnds[$0] }).max(),
            case let until = lastEnd.adding(waitAfterSuppression), now < until
        {
            return .notNow(.tooSoonAfterSuppression(until: until))
        }
        return .show(picked)
    }

    /// The appearances that come from `now` on, as if Lucas rated nothing in
    /// between, up to `count`, for the iPhone to schedule as notifications
    /// (ADR 0010), and for the Mac to say when the next card comes (#601).
    /// Out of the front-first ways of `cards` while `frontFirstOnly`, as the
    /// iPhone plans, since card notifications don't go back first yet (#97),
    /// and out of every way otherwise, back first too, as the Mac shows them;
    /// given when the last appearance or review now closed, if any did.
    /// Walking time forward from `now`, each appearance comes at the first
    /// time `appearance` says it shows up, on a device that never holds one
    /// back, with the cards it says. Left alone, a planned appearance closes
    /// as it shows, and its cards stay as they were, so the next one comes
    /// once `separation` passed, and the due cards past the reviews a day
    /// wait until Ficha's next day (ADR 0046). The plan ends after `count`,
    /// or once no appearance would come without Lucas doing something.
    public func plannedAppearances(
        cards: CardsInReviews,
        lastClosing: Date?,
        from now: Date,
        calendar: Calendar,
        upTo count: Int,
        frontFirstOnly: Bool = true
    ) throws(SchedulingError) -> [PlannedAppearance] {
        let cards = frontFirstOnly ? cards.frontFirstOnly : cards
        // With nothing rated, the cards keep their due times, and a new card,
        // and a due card past the reviews a day (ADR 0046), wait for a day
        // whose new cards and reviews Lucas hasn't had, if one ever brings
        // them: once a new day brought none, the days after it bring none
        // either, until a way comes due, and when none does, the plan ends.
        let standings = try currentStandings(of: cards, at: now, calendar: calendar)
        let dueTimes = standings.ways.compactMap(\.standing.due)
        let mayMeetNewCards = standings.ways.contains { $0.standing == .new } && bringsNewCard(after: 0, metToday: 0)
        var plan: [PlannedAppearance] = []
        var lastClosing = lastClosing
        var next: Date? = now
        // Whether the plan moved on as Ficha's next day started, with no way
        // due since.
        var onANewDayAlone = false
        while plan.count < count, let time = next {
            switch try appearance(
                cards: cards, lastClosing: lastClosing, signals: PhoneSignals(), now: time, calendar: calendar)
            {
            case .show(let picked):
                plan.append(PlannedAppearance(time: time, cardIDs: picked))
                // Left alone, it closes as it shows.
                lastClosing = time
                next = time.adding(separation)
                onANewDayAlone = false
            case .notNow(.outsideActiveHours):
                next = startOfActiveHours(after: time, calendar: calendar)
            case .notNow(.nothingDue):
                let nextDue = dueTimes.filter { $0 > time }.min()
                let waiting = todaysDue(after: standings, dueBy: time, now: time, calendar: calendar).waiting
                let nextDay = calendar.startOfNextFichasDay(after: time, startingAt: dayStartsAtHour)
                let newDayMayBring = !onANewDayAlone && (mayMeetNewCards || waiting > 0)
                next = [nextDue, newDayMayBring ? nextDay : nil].compactMap(\.self).min()
                onANewDayAlone = next != nil && next != nextDue
            case .notNow(let reason):
                next = reason.until
            }
        }
        return plan
    }

    /// The way that comes after `way` in an appearance on the iPhone, which
    /// brought the ways in `appearance`, in the order they show, once Lucas
    /// answered it from its card notification (ADR 0010): the first of the
    /// ways after it that he can still answer at `now`, out of `cards`. As in
    /// any appearance, a new way comes for its first review, and one due
    /// within `lookAhead` for a review, so one he rated meanwhile, or whose
    /// card left his reviews, is skipped. None comes once none is left.
    public func nextCard(
        after way: CardWay,
        in appearance: [CardWay],
        cards: CardsInReviews,
        now: Date
    ) throws(SchedulingError) -> PanelCardIDs {
        let inReviews = Set(cards.ways)
        let later = appearance.drop { $0 != way }.dropFirst().filter(inReviews.contains)
        for (laterWay, standing) in try scheduler.standings(of: later, after: cards.log) {
            switch standing {
            case .new:
                return PanelCardIDs(reviews: [], reviewsAhead: [], newWay: laterWay)
            case .started where standing.isDue(at: now.adding(lookAhead)):
                return PanelCardIDs(reviews: [laterWay], reviewsAhead: [], newWay: nil)
            case .started:
                continue
            }
        }
        return PanelCardIDs(reviews: [], reviewsAhead: [], newWay: nil)
    }

    /// When active hours start after `time`, a time outside them: the start
    /// of the next hour within them, by `calendar`'s clock, or nil when none
    /// of a day's hours is.
    func startOfActiveHours(after time: Date, calendar: Calendar) -> Date? {
        var hour = time
        // A day has 25 hours at most, on the day the clock goes back.
        for _ in 0..<25 {
            guard let nextHour = calendar.dateInterval(of: .hour, for: hour)?.end else {
                return nil
            }
            if activeHours.contains(calendar.component(.hour, from: nextHour)) {
                return nextHour
            }
            hour = nextHour
        }
        return nil
    }

    /// When active hours start in the Ficha's day that starts at `dayStart`,
    /// by `calendar`'s clock: `dayStart` itself while its hour is one of
    /// them, as when they pass the day's start (ADR 0045), or the start of
    /// the first hour within them after it; nil when none of a day's hours
    /// is. The Mac says more cards come from then, in Ficha's next day
    /// (#601).
    public func startOfActiveHours(inFichasDayStartingAt dayStart: Date, calendar: Calendar) -> Date? {
        guard !activeHours.contains(calendar.component(.hour, from: dayStart)) else {
            return dayStart
        }
        return startOfActiveHours(after: dayStart, calendar: calendar)
    }
}

/// What the iPhone tells Ficha, which never holds an appearance back: waking,
/// idle time and suppressions don't apply there, and iOS's Focus silences
/// notifications on its own (#97).
private struct PhoneSignals: DeviceSignals {
    let isAsleep = false
    let lastWake: Date? = nil
    let idleTime: Duration? = nil
    let suppressions: Set<Suppression> = []
    let suppressionEnds: [Suppression: Date] = [:]
}
