# FSRS spaces cards, as in Anki, instead of the fixed ladder

> Changed in part by [ADR 0033](0033-the-review-panel-shows-the-card-alone-with-two-buttons.md), whose panel shows two buttons and puts Anki's settings in Advanced, and by [ADR 0034](0034-one-pace-with-its-finish-date-new-cards-from-one-deck-at-a-time.md), whose desired retention starts at 85%, and whose finish date ends "Ficha still shows no other statistics" (2026-11-24).

> Changed in part by [ADR 0039](0039-the-review-panel-has-three-buttons-forgot-kind-of-and-got-it.md), whose review panel's key 4 rates nothing (2026-11-26).

> Changed in part by [ADR 0046](0046-coming-back-after-a-break-brings-at-most-20-reviews-a-day.md), under which Ficha has at most 20 reviews a day, or the number the user sets, where it had no limit on them (2026-11-28).

ADR 0002 spaced cards with a fixed ladder: every card on a step waited the same, so Lucas always knew why a card showed up. Since then Ficha has turned toward Anki, so that someone switching from it finds what they know (ADR 0024), and on 2026-10-31, grilling #396, Lucas decided the scheduler goes the same way: each card waits by how well the user knows it, as Anki does. So Ficha schedules with FSRS, Anki's modern scheduler, and Anki's four buttons. A new card goes through short learning steps, a forgotten one through relearning steps, and once it graduates FSRS gives it an interval in days, aiming at a desired retention of 90%. Why a card shows up is answered as in Anki: each button shows the interval it would set, the Cards window shows a card's interval where it showed its step, and a card's detail shows its stability, difficulty and retrievability. This supersedes ADR 0002, but for its review log as the source of truth, and ADR 0023, but for its rule that Ficha shows no other statistics. It changes ADRs 0013, 0016 and 0017.

## Considered options

- SM-2, Anki's default: a card's ease drops with each again and hard and rises only with easy, which most users rarely press, so a card that was once hard stays short, what Anki's users call ease hell. FSRS estimates difficulty from every rating and lets it recover.
- The ladder, with its waits tuned by hand from step statistics (#168): simple, but every card on a step waits alike, and a card from Anki loses its interval.
- FSRS with three buttons: FSRS works with them, but Anki's users press four, and Anki's review history maps only onto four.
- Leaving the learning steps empty, so FSRS schedules the same day too: Anki calls it experimental, and the FSRS Anki ships counts time in whole days.
- Cards due by the day, as in Anki, where a day's cards fall due at 4 am: Anki's user opens it when they choose to study, but Ficha shows up on its own through the day (ADR 0003), and the day's first appearance would take the whole backlog.
- Anki's presets, settings for each deck: priority decks already serve an exam, and presets can come later as additions to the iCloud schema.
- Anki's Optimize, which fits FSRS's parameters to the user's reviews, now: there's no optimizer in Swift, only Anki's in Rust and one in Python, and nobody has reviews yet.
- A change to the settings re-timing every card at once, as the ladder did: Anki keeps that behind a checkbox, off by default, since it can make many cards due at once.

## Consequences

- The review log stays the source of truth (ADR 0002). Each review keeps the interval it set, and a card is due once the interval its last review set is over, at the time of day of that review: the user's cards spread themselves through the day. Its stability and difficulty are worked out by replaying its reviews. A change to the settings that decide progress applies from each card's next review, as in Anki.
- There's no first view: a new card's first showing is a review, front first, rated like any other. Easy graduates it at once.
- The ratings are Anki's four, with Anki's names in each language, keys 1 to 4, and Space for good. Hard counts as remembered, as in FSRS and Anki.
- The learning steps are 1 hour and 4 hours, and the relearning step 1 hour, settings like the rest: longer than Anki's 1 and 10 minutes for learning and 10 minutes for relearning, since appearances come at least a separation apart, 30 minutes by default. Within the steps, as in Anki, again goes back to the first, hard repeats the step (on the first, halfway to the second, or half again as long when there's only one), good moves to the next and easy graduates.
- FSRS starts with its default parameters, fitted on Anki users' reviews. Optimize, when it comes, only changes them.
- The desired retention is 90% and the longest interval 36,500 days, both settings, so a learned card no longer comes back every 75 days for good. Intervals get Anki's fuzz, which the device that recorded the review decides, since the review keeps its interval.
- A review ahead counts, as FSRS reckons it from the time since the card's last review: ADR 0002's rule that only its again counts goes.
- Learned means an interval of 21 days or more, Anki's mature. Forgotten often counts lapses, agains of graduated cards, as Anki counts leeches, so the agains of a card's learning steps don't count.
- One set of settings for every deck, as before.
- This changes ADR 0013: an Anki import brings each card's review history, with its four ratings and the intervals they set, so a card stays due when Anki had it due, and a card that comes without its history keeps Anki's interval and due date. The nearest step, and the history left behind, go.
- This changes ADR 0016: a card that goes both ways starts its back-first way new once the card has had its first review, or came in with its progress from an import.
- This changes ADR 0017 in two ways. The settings that decide progress, which sync, are now the learning and relearning steps, the desired retention, the longest interval, FSRS's parameters, the new cards a day and the forgotten-often count. And a card reviewed on two devices keeps both reviews, and its progress is worked out again from the joined log: a review that didn't know of an entry from another device replayed before it gets its interval worked out again by the replay, alike on every device, so a good rated on one device never erases an again rated on the other.
- Step statistics (#168) go, and with them ADR 0023's wait each review answered, which was never built. Spec #376 keeps the review count (#347), where a new card's first review now counts. Ficha still shows no other statistics (ADR 0023): one like Anki's true retention would be an idea of its own.
- Ficha has no limit on reviews a day, since appearances already spread a backlog (ADR 0003), and no load balancer, beyond the fuzz.
- The interval each review keeps, the fourth rating and the new settings sync, so they're in the iCloud schema before #318 deploys it to Production.
- The iPhone does the same (ADR 0019): its card notifications carry four ratings, and iOS shows up to ten actions in an expanded notification.
- Standard practice: FSRS as Anki ships it, with its default parameters; learning and relearning steps under a day; desired retention; Anki's ratings and names; the intervals above the buttons; Card Info's stability, difficulty and retrievability; leeches counted by lapses. Our own: steps of hours rather than minutes; a card due at the time of day of its last review; its due time worked out from the interval its last review kept; the fuzz decided by the device that recorded the review; progress worked out again from two devices' joined log, with the interval of a review that didn't know of the other device's worked out again; one set of settings for every deck; no review limit or load balancer.
