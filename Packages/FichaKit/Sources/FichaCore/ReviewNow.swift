import Foundation

/// The cards the review panel brings, each by id and the way it shows: ways
/// to review, then ways to review ahead, then a new way, unless one of them
/// comes before all the others.
public struct PanelCardIDs: Sendable, Equatable {
    /// The ways to review, in this order.
    public let reviews: [CardWay]
    /// The ways to review ahead, which aren't due yet, in this order.
    public let reviewsAhead: [CardWay]
    /// A new way, for its first review after them, if any.
    public let newWay: CardWay?
    /// The way that comes before all the others, one of them, or nil when
    /// they come in the order above: the card a click on the widget showed.
    public let shownFirst: CardWay?

    init(reviews: [CardWay], reviewsAhead: [CardWay], newWay: CardWay?, shownFirst: CardWay? = nil) {
        self.reviews = reviews
        self.reviewsAhead = reviewsAhead
        self.newWay = newWay
        self.shownFirst = shownFirst
    }
}

extension ReviewSettings {
    /// The ways review now brings at `now`, out of `cards`: the due ways
    /// today brings, and a new way, as `pickCards` picks them. A click on the
    /// widget asks it to start with `first`, the card the widget showed, the
    /// way it showed it: then `first` comes first, when review now brings it,
    /// and the others follow in their order. When it no longer brings it, as
    /// when Lucas reviewed it meanwhile, review now brings its ways as usual.
    public func reviewNowCards(
        cards: CardsInReviews,
        now: Date,
        calendar: Calendar,
        startingWith first: CardWay? = nil
    ) throws(SchedulingError) -> PanelCardIDs {
        let picked = pickCards(
            after: try currentStandings(of: cards, at: now, calendar: calendar), of: cards, dueBy: now, now: now,
            calendar: calendar)
        guard let first, picked.reviews.contains(first) || picked.newWay == first else {
            return picked
        }
        return PanelCardIDs(
            reviews: picked.reviews, reviewsAhead: picked.reviewsAhead, newWay: picked.newWay, shownFirst: first)
    }

    /// The ways the review panel brings at `now`, out of `cards`, standing as
    /// `standings` says, up to `cardsPerAppearance`: the ways due by
    /// `horizon` that today brings, as `todaysDue` says, and then a new way,
    /// if there's room (ADR 0003), no graduated way in Lucas's reviews, of
    /// either way, waits for another day (ADR 0046), and he hasn't had
    /// `newCardsPerDay` first reviews of new ways today, either way, by
    /// Ficha's day (ADR 0045), by `calendar`. A new way comes from the deck
    /// that goes first in the queue among those with one (ADR 0034): new
    /// cards and new back-first ways take turns, as the new way goes the
    /// other way from Lucas's latest first review today, front first when he
    /// had none, unless none of that deck waits that way; each way's new ones
    /// come by card in the order they came in. A deck's switch, but Set
    /// aside, changes none of it (ADR 0041).
    func pickCards(
        after standings: Standings,
        of cards: CardsInReviews,
        dueBy horizon: Date,
        now: Date,
        calendar: Calendar
    ) -> PanelCardIDs {
        let sorted = SortedStandings(standings.ways, dueBy: horizon)
        let today = todaysDue(of: sorted, dueBy: horizon, after: standings, now: now, calendar: calendar)
        let firstReviewsToday = cards.firstReviews(
            onTheFichasDayOf: now, startingAt: dayStartsAtHour, calendar: calendar)
        let metToday = firstReviewsToday.count
        let turn: Way = firstReviewsToday.last?.way == .frontFirst ? .backFirst : .frontFirst
        let reviews = Array(today.due.prefix(cardsPerAppearance))
        let newWay =
            today.waiting == 0 && bringsNewCard(after: reviews.count, metToday: metToday)
            ? cards.fromTheFirstDeck(sorted.new).first(preferring: turn) : nil
        return PanelCardIDs(reviews: reviews, reviewsAhead: [], newWay: newWay)
    }

    /// Where the ways of `cards` stand, with what the reviews a day weigh
    /// from the start of Ficha's day at `now`, by `calendar`, on: the
    /// planners ask nothing of the days before it.
    func currentStandings(of cards: CardsInReviews, at now: Date, calendar: Calendar) throws(SchedulingError)
        -> Standings
    {
        try cards.standings(
            with: scheduler, countingReviewsFrom: calendar.startOfFichasDay(for: now, startingAt: dayStartsAtHour))
    }

    /// The ways due by `horizon` that today brings, out of those `standings`
    /// says, in the order review now brings them, shortest interval first and
    /// then the longest overdue, and how many graduated ways due by then wait
    /// for another day, as `todaysDue(of:dueBy:after:now:calendar:)` says at
    /// `now`, by `calendar`.
    func todaysDue(after standings: Standings, dueBy horizon: Date, now: Date, calendar: Calendar)
        -> (due: [CardWay], waiting: Int)
    {
        todaysDue(
            of: SortedStandings(standings.ways, dueBy: horizon), dueBy: horizon, after: standings, now: now,
            calendar: calendar)
    }

    /// The due ways in `sorted`, those due by `horizon`, that today brings,
    /// in their order, and how many graduated ways in Lucas's reviews, either
    /// way, due by then, wait for another day (ADR 0046): every way in its
    /// learning or relearning steps, and the graduated ones up to what's left
    /// of `reviewsADay` once Lucas had the reviews of graduated ways
    /// `standings` counts in the Ficha's day `now` is in, by `calendar`, or
    /// every one with no limit. Those past it stay due, with the due times
    /// FSRS set, for the next days or See more.
    private func todaysDue(
        of sorted: SortedStandings, dueBy horizon: Date, after standings: Standings, now: Date, calendar: Calendar
    ) -> (due: [CardWay], waiting: Int) {
        let left = reviewsLeft(after: standings, now: now, calendar: calendar)
        var due: [CardWay] = []
        var graduated = 0
        for (way, isGraduated) in sorted.due where !isGraduated || graduated < left {
            due.append(way)
            if isGraduated {
                graduated += 1
            }
        }
        return (due, max(0, standings.graduatedDue(by: horizon) - left))
    }

    /// What's left of `reviewsADay` in the Ficha's day `now` is in, by
    /// `calendar`, once Lucas had the reviews of graduated ways `standings`
    /// counts in it, or `Int.max` with no limit.
    private func reviewsLeft(after standings: Standings, now: Date, calendar: Calendar) -> Int {
        let reviewedToday = standings.graduatedReviews(
            onTheFichasDayOf: now, startingAt: dayStartsAtHour, calendar: calendar)
        return reviewsADay.map { max(0, $0 - reviewedToday) } ?? Int.max
    }

    /// How many due ways review now brings today at `now`, out of `cards`, by
    /// `calendar`, as `todaysDue` says: those in their steps, and the
    /// graduated ones within the reviews a day (ADR 0046), which the menu's
    /// Review now and the menu bar count; and how many graduated due ways
    /// wait for another day, past them.
    public func dueToday(cards: CardsInReviews, now: Date, calendar: Calendar) throws(SchedulingError)
        -> (due: Int, waiting: Int)
    {
        let standings = try currentStandings(of: cards, at: now, calendar: calendar)
        let today = todaysDue(after: standings, dueBy: now, now: now, calendar: calendar)
        return (today.due.count, today.waiting)
    }

    /// How many graduated ways in Lucas's reviews, either way, due by
    /// `horizon`, wait for another day at `now`, out of `cards`, once he had
    /// all of today's reviews a day, by Ficha's day, by `calendar`, with the
    /// reviews a day, which the review panel says at its end (ADR 0046,
    /// #580); nil while some of them are left today, with no limit, and
    /// when none waits.
    public func waitingForAnotherDay(cards: CardsInReviews, dueBy horizon: Date, now: Date, calendar: Calendar)
        throws(SchedulingError) -> WaitingForAnotherDay?
    {
        guard let reviewsADay else {
            return nil
        }
        let standings = try currentStandings(of: cards, at: now, calendar: calendar)
        let waiting = standings.graduatedDue(by: horizon)
        guard reviewsLeft(after: standings, now: now, calendar: calendar) == 0, waiting > 0 else {
            return nil
        }
        return WaitingForAnotherDay(reviewsADay: reviewsADay, waiting: waiting)
    }

    /// Whether the review panel brings a new way after `reviews` ways to
    /// review, once Lucas had `metToday` first reviews of new ways today:
    /// when there's room for it (ADR 0003) and he hasn't had
    /// `newCardsPerDay`.
    func bringsNewCard(after reviews: Int, metToday: Int) -> Bool {
        reviews < cardsPerAppearance && metToday < newCardsPerDay
    }

    /// The ways "See more" brings once Lucas went through the review panel's
    /// ways, those in `shown`, out of the other ways in `cards`: the ways due
    /// by `horizon` that didn't fit, and those waiting past the reviews a day
    /// (ADR 0046), which it brings regardless, as `pickCards` orders them, and
    /// then, if there's room, the ways closest to being due, as reviews
    /// ahead, up to `cardsPerAppearance`. Never a new way, so the day's new
    /// cards keep Lucas's load in the coming weeks as it was.
    public func seeMoreCards(
        cards: CardsInReviews,
        leavingOut shown: Set<CardWay>,
        dueBy horizon: Date
    ) throws(SchedulingError) -> PanelCardIDs {
        // See more counts no reviews: it brings past the reviews a day.
        let others = try cards.standings(with: scheduler, countingReviewsFrom: .distantFuture).ways.filter {
            !shown.contains($0.way)
        }
        let sorted = SortedStandings(others, dueBy: horizon)
        let reviews = sorted.due.prefix(cardsPerAppearance).map(\.way)
        let reviewsAhead = Array(sorted.notDue.prefix(cardsPerAppearance - reviews.count))
        return PanelCardIDs(reviews: reviews, reviewsAhead: reviewsAhead, newWay: nil)
    }
}

/// The graduated due ways that wait for another day once Lucas had all of
/// today's reviews a day (ADR 0046), which the review panel says at its end:
/// "That's today's 20. 58 more are waiting.", or, in a review now with none
/// due, "Today's 20 are done." and "58 more are waiting." (#580).
public struct WaitingForAnotherDay: Sendable, Equatable {
    /// The reviews a day, which Lucas had today: "today's 20".
    public let reviewsADay: Int
    /// How many graduated due ways, either way, wait past them, which See
    /// more brings: "58 more".
    public let waiting: Int
}

extension [CardWay] {
    /// The first of these new ways that goes `turn`, the way whose turn it
    /// is, or else the first of them, or nil when there are none.
    fileprivate func first(preferring turn: Way) -> CardWay? {
        first { $0.way == turn } ?? first
    }
}

/// The ways in Lucas's reviews by where they stand at a time, each group in
/// the order the review panel brings them.
private struct SortedStandings {
    /// The ways due by then: shortest interval first, as the cards Lucas is
    /// likeliest to forget, and then the longest overdue, each with whether
    /// it's graduated, out of its steps, as the reviews a day count it
    /// (ADR 0046).
    let due: [(way: CardWay, isGraduated: Bool)]
    /// The started ways that aren't due by then: the closest to being due
    /// first.
    let notDue: [CardWay]
    /// The new ways, by card in the order they came in, each card's front-first
    /// way first.
    let new: [CardWay]

    /// The ways that stand as `standings` say, by card in the order they came
    /// in, each card's front-first way first, sorted by whether they're due by
    /// `horizon`.
    init(_ standings: [(way: CardWay, standing: WayStanding)], dueBy horizon: Date) {
        var due: [(way: CardWay, interval: Duration, due: Date, order: Int, isGraduated: Bool)] = []
        var notDue: [(way: CardWay, due: Date, order: Int)] = []
        var new: [CardWay] = []
        for (order, (way, standing)) in standings.enumerated() {
            switch standing {
            case .new:
                new.append(way)
            case .started(let stage, let interval, let dueTime, _) where standing.isDue(at: horizon):
                due.append((way, interval, dueTime, order, stage == .graduated))
            case .started(_, _, let dueTime, _):
                notDue.append((way, dueTime, order))
            }
        }
        // Ways with the same interval and due at the same time keep their
        // order: by card in the order they came in, each card's front-first way
        // first.
        self.due = due.sorted { ($0.interval, $0.due, $0.order) < ($1.interval, $1.due, $1.order) }
            .map { (way: $0.way, isGraduated: $0.isGraduated) }
        self.notDue = notDue.sorted { ($0.due, $0.order) < ($1.due, $1.order) }.map(\.way)
        self.new = new
    }
}
