// Checks the mock's toy engine against FichaKit's own tests, so what the
// mock and the lab show is what the app would do.
//   node mockups/tools/check-engine.js    (from the repo's folder)
// Each case cites the Swift test it copies, in Packages/FichaKit/Tests.
const path = require('path');
require(path.join(__dirname, '..', 'kit', 'engine.js'));
const E = globalThis.FichaEngine;
const { FSRS, rate, preview, SCHEDULER, DAY, HOUR, PACES, ToyFicha, finishDays } = E;

let failed = 0;
const check = (name, ok, got) => {
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${ok ? '' : `: got ${JSON.stringify(got)}`}`);
  if (!ok) failed++;
};
const near = (a, b, tol = 1e-3) => Math.abs(a - b) < tol;
const start = new Date(2026, 0, 5, 10, 0).getTime();
// A time on a day of October 2026, as FichaKit's tests of Ficha's day and of
// night hours name them.
const at = (day, hour, minute = 0) => new Date(2026, 9, day, hour, minute).getTime();
const fresh = (id = 'c1') => ({ id, state: 'new', step: 0, mem: null, last: null, reps: 0 });
const days = (p) => [1, 2, 3, 4].map((g) => Math.round(p[g].wait / DAY));
const noSteps = { ...SCHEDULER, learningSteps: [] };

// FSRSTests.newCardsNextStates: a new card's next states at 90%.
{
  const mems = [1, 2, 3, 4].map((g) => FSRS.nextMemory(null, g, 0));
  check('a new card\'s stabilities are 0.212, 1.2931, 2.3065, 8.2956',
    mems.every((m, i) => near(m.S, [0.212, 1.2931, 2.3065, 8.2956][i], 1e-6)), mems.map((m) => m.S));
  check('a new card\'s difficulties are 6.4133, 5.1121707, 2.118104, 1.0',
    mems.every((m, i) => near(m.D, [6.4133, 5.1121707, 2.118104, 1.0][i], 1e-5)), mems.map((m) => m.D));
}
// SchedulerIntervalsTests.retrievability: 90% once the stability's days have passed.
{
  check('retrievability is 90% once the stability\'s days have passed', near(FSRS.retrievability(7, 7), 0.9, 1e-6), FSRS.retrievability(7, 7));
}
// SchedulerIntervalsTests.memoryAfterKnownRatings: fsrs-rs's test_memory_state.
{
  let card = fresh();
  let t = start;
  card = rate(card, 1, t);
  t += HOUR;
  card = rate(card, 3, t);
  for (const d of [1, 3, 8, 21]) {
    t += d * DAY;
    card = rate(card, 3, t);
  }
  check('again, good the same day, then good 1, 3, 8 and 21 days apart: S 53.62691, D 6.3574867',
    near(card.mem.S, 53.62691, 1e-2) && near(card.mem.D, 6.3574867, 1e-3), card.mem);
}
// SchedulerIntervalsTests.newWaysIntervalsWithoutSteps.
{
  const p = preview(fresh(), start, noSteps);
  const d = days(p);
  check('with no learning steps, a new card\'s days are 1, 1, 2 and 6 to 10', d[0] === 1 && d[1] === 1 && d[2] === 2 && d[3] >= 6 && d[3] <= 10, d);
}
// SchedulerIntervalsTests.fuzzWithinAnkisRange.
{
  const easy = new Set();
  for (let i = 1; i <= 300; i++) easy.add(days(preview(fresh(`c${i}`), start, noSteps))[3]);
  check('a new card\'s easy falls anywhere from 6 to 10 days across 300 cards', [6, 7, 8, 9, 10].every((x) => easy.has(x)) && easy.size === 5, [...easy].sort());
  const a = days(preview(fresh('c7'), start, noSteps))[3];
  const b = days(preview(fresh('c7'), start + DAY, noSteps))[3];
  check('the same card always lands on the same day', a === b, [a, b]);
}
// SchedulerIntervalsTests.hardGoodAndEasyADayApart.
{
  const s99 = { ...noSteps, retention: 0.99 };
  const card = rate(fresh(), 2, start, s99);
  const d = days(preview(card, start + DAY, s99));
  check('at 99%, a graduated card\'s hard, good and easy are 1, 2 and 3 days', d[1] === 1 && d[2] === 2 && d[3] === 3, d);
}
// SchedulerIntervalsTests.theLongestIntervalCaps.
{
  const s10 = { ...SCHEDULER, longestIntervalDays: 10 };
  const card = { ...fresh(), state: 'review', mem: { S: 30, D: 5 }, last: start - 30 * DAY, reps: 3 };
  const d = days(preview(card, start, s10));
  check('the longest interval caps hard, good and easy', d[1] <= 10 && d[2] === 10 && d[3] === 10, d);
}
// SchedulerStepsTests: Ficha's standard steps.
{
  // againAndHardOnANewWay, goodAndEasyOnANewWay
  const p = preview(fresh(), start);
  const waits = [1, 2, 3].map((g) => p[g].wait / HOUR);
  check('a new card: again waits 1 h, hard 2.5 h, good 4 h (the second step)', waits.join() === '1,2.5,4', waits);
  check('a new card: easy graduates it', p[4].card.state === 'review', p[4].card.state);
  // eachRatingOnTheLastLearningStep
  const onLast = rate(fresh(), 3, start);
  const q = preview(onLast, start + 4 * HOUR);
  check('on the last step, again goes back to the first, hard repeats it, good and easy graduate',
    q[1].wait === HOUR && q[2].wait === 4 * HOUR && q[3].card.state === 'review' && q[4].card.state === 'review',
    [q[1].wait / HOUR, q[2].wait / HOUR, q[3].card.state, q[4].card.state]);
  // eachRatingOfAGraduatedWay
  const graduated = { ...fresh(), state: 'review', mem: { S: 10, D: 5 }, last: start - 10 * DAY, reps: 4 };
  const r = preview(graduated, start);
  check('again on a graduated card is a lapse, to the relearning step of 1 h', r[1].card.state === 'relearning' && r[1].wait === HOUR, [r[1].card.state, r[1].wait / HOUR]);
  // eachRatingOnTheOneRelearningStep
  const relearning = r[1].card;
  const s = preview(relearning, start + HOUR);
  check('on the one relearning step, hard waits 1.5 times as long, good and easy graduate',
    s[2].wait === 1.5 * HOUR && s[3].card.state === 'review' && s[4].card.state === 'review', [s[2].wait / HOUR, s[3].card.state]);
}
// SchedulerIntervalsTests.elapsedDaysAreRounded: 11 h counts as the same day, 13 h as the next.
{
  const after = (h) => rate({ ...fresh(), state: 'review', mem: { S: 5, D: 5 }, last: start, reps: 2 }, 3, start + h * HOUR).mem.S;
  check('days since the last review round to the nearest whole day', after(11) === after(0.1) && after(13) === after(24), [after(11), after(13)]);
}

// PaceAndQueueTests.aNewInstallStartsAtSteady: Chill, Steady and Faster,
// Steady to start, and 85% on a new install.
{
  check('the paces are 1, 2 and 4 new cards a day', PACES.map((p) => p.perDay).join() === '1,2,4', PACES.map((p) => p.perDay));
  const app = new ToyFicha({ decks: [], now: start, speed: 0 });
  check('a new install starts at Steady and 85%', app.perDay() === 2 && app.scheduler.retention === 0.85, [app.perDay(), app.scheduler.retention]);
}
// CardSizeTests.stepsStopAtTheLimits, anythingElseDoesNotBuild and
// CardSizeKeyTests.eachKeyChangesTheSize: the app's one size starts at 100%,
// ⌘+ and ⌘− move it by 10% up to 200% and down to 80%, ⌘0 brings it back,
// and Settings' Size takes only one of its steps (ADR 0056, #661).
{
  const app = new ToyFicha({ decks: [], now: start, speed: 0 });
  const after = (...keys) => (keys.forEach((k) => app.setSize(k)), app.state.size);
  const first = app.state.size;
  const steps = [after('+'), after('-'), after('-')];
  const largest = [after(150), after('+'), after('-'), after('0')];
  const top = after(200, '+');
  const bottom = after(80, '-');
  const others = [85, 0, 300, 70, 210, 101].map((p) => after(120, p));
  check("the app's size starts at 100% and each key moves it by 10%, ⌘0 back to 100%",
    first === 100 && steps.join() === '110,100,90' && largest.join() === '150,160,150,100', [first, steps, largest]);
  check("the size stops at 200% and 80%", top === 200 && bottom === 80, [top, bottom]);
  check("a percent that isn't one of the steps changes nothing", others.every((s) => s === 120), others);
}
// PaceAndQueueTests.newCardsComeFromTheFirstDeckAlone: at Steady, new cards
// come from the first deck in the queue alone, 2 a day, and then from the next.
{
  const deckOf = (id, fronts) => ({ id, name: id, cards: fronts.map((front) => ({ front, back: '' })) });
  const app = new ToyFicha({ decks: [deckOf('arte', ['a', 'b', 'c']), deckOf('historia', ['d'])], now: start, speed: 0 });
  app.addDeck('arte');
  app.addDeck('historia');
  const meetEachNewCard = (t) => {
    app.state.now = t;
    if (app.state.introduced.day !== E.startOfDay(t)) app.state.introduced = { day: E.startOfDay(t), count: 0 };
    const met = [];
    for (let id; (id = app.pickCards(t, 0).find((x) => app.card(x).state === 'new')) && met.length < 10; ) {
      Object.assign(app.card(id), rate(app.card(id), 1, t));
      app.state.introduced.count++;
      met.push(id);
    }
    return met;
  };
  const firstDay = meetEachNewCard(start);
  const secondDay = meetEachNewCard(start + DAY);
  check('2 new cards a day from the first deck, then from the next', firstDay.join() === 'arte-0,arte-1' && secondDay.join() === 'arte-2,historia-0', [firstDay, secondDay]);
}
// PaceAndQueueTests.aDeckThatComesInGoesLast and aSetAsideDeckLeavesTheQueue:
// a deck goes last, or first when asked; a deck set aside leaves the queue
// and comes back to its place.
{
  const deckOf = (id) => ({ id, name: id, cards: [{ front: id, back: '' }] });
  const app = new ToyFicha({ decks: ['arte', 'historia', 'musica', 'lenguaje'].map(deckOf), now: start, speed: 0 });
  ['arte', 'historia', 'musica'].forEach((id) => app.addDeck(id));
  app.addDeck('lenguaje', { first: true });
  const queue = () => app.queueDecks().map((d) => d.id).join();
  check('a deck goes last, or first when asked', queue() === 'lenguaje,arte,historia,musica', queue());
  app.setAside('arte');
  const setAside = queue();
  app.setAside('arte', false);
  check('a deck set aside leaves the queue and comes back to its place', setAside === 'lenguaje,historia,musica' && queue() === 'lenguaje,arte,historia,musica', [setAside, queue()]);
}
// DeckRowsTests.theDecksAreListedByTheirPlacesInTheQueue: put first, Arte
// takes Zoología's place and Zoología Arte's, and Botánica, met in full
// between them, keeps its own.
{
  const deckOf = (id, count = 1) => ({ id, name: id, cards: Array.from({ length: count }, (_, i) => ({ front: `${id}-${i}`, back: '' })) });
  const app = new ToyFicha({ decks: [deckOf('zoologia', 2), deckOf('botanica'), deckOf('arte')], now: start, speed: 0 });
  ['zoologia', 'botanica', 'arte'].forEach((id) => app.addDeck(id));
  Object.assign(app.card('botanica-0'), rate(app.card('botanica-0'), 1, start));
  app.putFirst('arte');
  const queue = app.queueDecks().map((d) => d.id).join();
  check('a deck put first takes the first place of a deck with cards not met, and a deck met in full keeps its own', queue === 'arte,botanica,zoologia', queue);
}
// PaceAndQueueTests.aDecksFinishDateCountsWhatTodayStillBrings: Arte's 2
// new ways left once La Gioconda is met today, with 1 still to come today at
// Steady, 3 at Faster, and none once active hours are over.
{
  const days = (f) => f.map((d) => `${d.soonest}-${d.latest}`).join();
  const steady = finishDays({ left: [2], perDay: 2, today: 1 });
  const faster = finishDays({ left: [2], perDay: 4, today: 3 });
  const late = finishDays({ left: [2], perDay: 4, today: 0 });
  check('the new cards met today count, and a late hour brings none', days(steady) === '1-2' && days(faster) === '0-0' && days(late) === '1-2', [days(steady), days(faster), days(late)]);
}
// PaceAndQueueTests.aDecksFinishDate: Arte's 3 new cards and then
// Historia's 4, with today's 2 still to come at Steady, or 4 at Faster.
{
  const steady = finishDays({ left: [3, 4], perDay: 2, today: 2 });
  const faster = finishDays({ left: [3, 4], perDay: 4, today: 4 });
  const days = (f) => f.map((d) => `${d.soonest}-${d.latest}`).join();
  check('at Steady, the finish dates are 1 to 2 days away and 3 to 5', days(steady) === '1-2,3-5', days(steady));
  check('at Faster, they are today and 1 to 2 days away', days(faster) === '0-0,1-2', days(faster));
}
// FichasDayTests.aNewCardAnsweredAfterMidnightCountsTowardTheNight,
// theDayTurnsAtFour and theDayTurnsAtTheHourItStartsAt: Ficha's day starts
// at 4:00, or at the hour it's set to (ADR 0045).
{
  const sameDay = (a, b, s) => E.startOfDay(a, s) === E.startOfDay(b, s);
  const six = { ...E.SETTINGS, dayStartsAtHour: 6 };
  check('with the day at 4:00, 23:59 and 0:00 are one day, and 3:59 and 4:00 two',
    sameDay(at(14, 23, 59), at(15, 0)) && !sameDay(at(15, 3, 59), at(15, 4)),
    [at(14, 23, 59), at(15, 0), at(15, 3, 59), at(15, 4)].map((t) => E.startOfDay(t)));
  check('with the day at 6:00, 4:00 and 5:59 are the day before, and 6:00 the next',
    sameDay(at(15, 4), at(14, 21), six) && sameDay(at(15, 5, 59), at(14, 21), six) && !sameDay(at(15, 6), at(14, 21), six),
    [at(15, 4), at(15, 5, 59), at(15, 6)].map((t) => E.startOfDay(t, six)));
}
// NightHoursTests.appearancesComeFromTwentyToThree: active hours from 20 to
// 3 cross midnight.
{
  const night = { ...E.SETTINGS, activeHours: [20, 3] };
  const inside = [at(14, 20), at(14, 23, 59), at(15, 2, 59)].map((t) => E.inActiveHours(t, night));
  const next = [at(15, 3), at(15, 19, 59)].map((t) => E.intoActiveHours(t, night));
  check('from 20 to 3, appearances may come at 20:00, 23:59 and 2:59, and from 3:00 or 19:59 next at 20:00',
    inside.every(Boolean) && next.every((t) => t === at(15, 20)), [inside, next]);
}
// NightHoursTests.newCardsLeftTodayCountTonight,
// NightHoursTests.newCardsLeftTodayWaitForTheNextNight and
// PaceAndQueueTests.aDecksFinishDateCountsWhatTodayStillBrings: today's new
// cards come until the active hours inside today's Ficha day are over.
{
  const night = new ToyFicha({ decks: [], now: at(14, 23), speed: 0, settings: { ...E.SETTINGS, activeHours: [20, 3] } });
  const day = new ToyFicha({ decks: [], now: at(14, 23), speed: 0 });
  const tonight = [night.canMeetToday(at(14, 23)), night.canMeetToday(at(15, 3, 30)), night.canMeetToday(at(15, 5))];
  const daytime = [day.canMeetToday(at(14, 21)), day.canMeetToday(at(14, 23))];
  check('from 20 to 3, today may bring new cards at 23:00 and at 5:00, and not at 3:30; from 9 to 22, at 21:00, and not at 23:00',
    tonight.join() === 'true,false,true' && daytime.join() === 'true,false', [tonight, daytime]);
}
// ReviewsADayTests: at most 20 reviews of graduated cards a day (ADR 0046).
// Cards met easily on the 14th of October at 9, so they graduate, and Lucas
// back 13 weeks later, on the 13th of January at 9, with all of them due.
{
  const deckOf = (id, count) => ({ id, name: id, cards: Array.from({ length: count }, (_, i) => ({ front: `${id} ${i}`, back: '' })) });
  const dayBack = at(14 + 91, 9);
  const appWith = (graduated, fresh = 0, reviewsADay = 20) => {
    const app = new ToyFicha({
      decks: [deckOf('palabras', graduated), deckOf('nuevas', fresh)], now: at(14, 9), speed: 0,
      settings: { ...E.SETTINGS, reviewsADay },
    });
    app.addDeck('palabras');
    app.addDeck('nuevas');
    for (let i = 0; i < graduated; i++) Object.assign(app.card(`palabras-${i}`), rate(app.card(`palabras-${i}`), 4, at(14, 9)));
    return app;
  };
  // Review now until it brings nothing more, as ReviewsADayTests.reviewEverything:
  // each card rated good, but the very first again when `lapse` says so.
  const reviewEverything = (app, t, lapse = false) => {
    app.state.now = t;
    if (app.state.introduced.day !== E.startOfDay(t)) app.state.introduced = { day: E.startOfDay(t), count: 0 };
    const brought = [];
    for (let pass = 0; pass < 100; pass++) {
      const ids = app.pickCards(t, 0);
      if (!ids.length) return brought;
      for (const id of ids) {
        const card = app.card(id);
        if (card.state === 'review') app.countReview(t);
        if (card.state === 'new') app.state.introduced.count++;
        Object.assign(card, rate(card, lapse && !brought.length ? 1 : 3, t));
        brought.push(id);
      }
    }
    return brought;
  };
  // theDayBackBringsTwenty and theMenuCountsTodaysReviews.
  const app = appWith(78);
  app.state.now = dayBack;
  const before = app.todaysDue(dayBack);
  const firstDay = reviewEverything(app, dayBack, true);
  const relearning = reviewEverything(app, dayBack + HOUR);
  const after = app.todaysDue(dayBack + HOUR);
  check('after 13 weeks away, 78 graduated cards due bring 20, a lapse included, then its relearning step, and 58 wait',
    before.cards.length === 20 && before.waiting === 58 && firstDay.length === 20 && relearning.join() === firstDay[0] && after.cards.length === 0 && after.waiting === 58,
    [before.cards.length, before.waiting, firstDay.length, relearning, after.cards.length, after.waiting]);
  // theNextDayBringsTwentyMore.
  const next = appWith(78);
  const day1 = reviewEverything(next, dayBack);
  const atThreeFiftyNine = reviewEverything(next, at(14 + 92, 3, 59));
  const day2 = reviewEverything(next, at(14 + 92, 4));
  check('the next Ficha day brings 20 more, from 4:00 and not before',
    day1.length === 20 && atThreeFiftyNine.length === 0 && day2.length === 20 && day2.every((id) => !day1.includes(id)),
    [day1.length, atThreeFiftyNine.length, day2.length]);
  // newCardsWaitUntilNoneWaits.
  const paced = appWith(25, 3);
  const pacedDay1 = reviewEverything(paced, dayBack);
  const pacedDay2 = reviewEverything(paced, dayBack + DAY);
  check('no new card comes while a graduated card due waits, and once none waits, 2 new at Steady',
    pacedDay1.length === 20 && pacedDay1.every((id) => id.startsWith('palabras')) &&
      pacedDay2.filter((id) => id.startsWith('palabras')).length === 5 && pacedDay2.filter((id) => id.startsWith('nuevas')).join() === 'nuevas-0,nuevas-1',
    [pacedDay1, pacedDay2]);
  // noLimitBringsTheWall.
  const wall = appWith(78, 0, null);
  const wallDue = wall.todaysDue(dayBack);
  const brought = reviewEverything(wall, dayBack);
  check('with no limit, the day back brings all 78', wallDue.cards.length === 78 && wallDue.waiting === 0 && brought.length === 78,
    [wallDue.cards.length, wallDue.waiting, brought.length]);
  // ReviewsADayRuleTests: every review of a graduated card counts, also of a
  // card set aside after it. The toy counts each review as it's rated, so this
  // holds by how it's made, and the case keeps it so if that changes. Of 2 a
  // day, Arte's review leaves 1 for Palabras.
  const aside = new ToyFicha({ decks: [deckOf('arte', 1), deckOf('palabras', 2)], now: at(14, 9), speed: 0, settings: { ...E.SETTINGS, reviewsADay: 2 } });
  ['arte', 'palabras'].forEach((id) => aside.addDeck(id));
  ['arte-0', 'palabras-0', 'palabras-1'].forEach((id) => Object.assign(aside.card(id), rate(aside.card(id), 4, at(14, 9))));
  aside.state.now = dayBack;
  aside.countReview(dayBack);
  Object.assign(aside.card('arte-0'), rate(aside.card('arte-0'), 3, dayBack));
  aside.setAside('arte');
  const afterAside = aside.todaysDue(dayBack);
  check('a review of a card set aside after it still counts', afterAside.cards.length === 1 && afterAside.waiting === 1,
    [afterAside.cards.length, afterAside.waiting]);
  // The review panel's end, once today's are done (#580). Lucas goes through
  // review now's panels, each card rated good, as ReviewsADayTests.goThrough.
  const goThrough = (toy) => {
    const ids = [];
    while (toy.currentCard()) {
      ids.push(toy.currentCard().id);
      toy.flip();
      toy.rate(3);
    }
    return ids;
  };
  const says = (w) => (w ? `${w.reviewsADay},${w.waiting}` : null);
  // theEndSaysHowManyWait and theEndSaysNothingBeforeTodaysAreDone.
  const ending = appWith(78);
  ending.state.now = dayBack;
  ending.reviewNow();
  goThrough(ending);
  const beforeTodaysAreDone = says(ending.waitingForAnotherDay());
  ending.close();
  for (let pass = 0; pass < 3; pass++) {
    ending.reviewNow();
    goThrough(ending);
    if (pass < 2) ending.close();
  }
  const atTheEnd = says(ending.waitingForAnotherDay());
  ending.seeMore();
  const broughtBySeeMore = goThrough(ending);
  const afterSeeMore = says(ending.waitingForAnotherDay());
  check("the panel's end says nothing of the cards waiting before today's 20 are done, then today's 20 and 58 waiting, and See more brings 5 of them, then 53",
    beforeTodaysAreDone === null && atTheEnd === '20,58' && broughtBySeeMore.length === 5 &&
      broughtBySeeMore.every((id) => ending.card(id).reviewLog.length === 1) && afterSeeMore === '20,53',
    [beforeTodaysAreDone, atTheEnd, broughtBySeeMore, afterSeeMore]);
  // reviewNowSaysTodaysAreDone.
  const done = appWith(78);
  reviewEverything(done, dayBack);
  done.reviewNow();
  const emptyPanel = done.state.panel && done.state.panel.kind;
  const emptySays = says(done.waitingForAnotherDay());
  done.seeMore();
  const seeMoreFromEmpty = done.state.panel && done.state.panel.queue.length;
  check('review now with today\'s 20 done brings no card, says 58 wait, and See more brings 5 of them',
    emptyPanel === 'empty' && emptySays === '20,58' && seeMoreFromEmpty === 5, [emptyPanel, emptySays, seeMoreFromEmpty]);
  // anAppearanceCountsThoseDueWithinTheLookAhead.
  const ahead = appWith(10, 0, 1);
  ahead.settings.lookAhead = 30 * DAY;
  ahead.state.now = at(15, 9);
  ahead.open('appearance', ['palabras-0']);
  goThrough(ahead);
  const horizon = ahead.state.now + ahead.settings.lookAhead;
  const dueNow = ahead.activeCards().filter((c) => c.state === 'review' && c.due <= ahead.state.now).length;
  const dueWithinTheLookAhead = ahead.activeCards().filter((c) => c.state === 'review' && c.due <= horizon).length;
  const appearanceSays = says(ahead.waitingForAnotherDay());
  ahead.close();
  ahead.reviewNow();
  const reviewNowPanel = ahead.state.panel && ahead.state.panel.kind;
  const reviewNowSays = says(ahead.waitingForAnotherDay());
  check("an appearance's end counts as waiting the cards due within the look-ahead, and review now's nothing while none is due",
    dueNow === 0 && dueWithinTheLookAhead >= 9 && appearanceSays === `1,${dueWithinTheLookAhead}` &&
      reviewNowPanel === 'empty' && reviewNowSays === null,
    [dueNow, dueWithinTheLookAhead, appearanceSays, reviewNowPanel, reviewNowSays]);
  // ReviewPanelTests' #602 cases: the end closes on its own, 5 seconds after
  // it shows when it says only its title, 10 when it says how many wait,
  // and the pointer over it holds it until 5 seconds after it leaves.
  const atTheEndOf = (passes) => {
    const toy = appWith(78);
    toy.state.now = dayBack;
    for (let pass = 0; pass < passes; pass++) {
      if (toy.state.panel) toy.close();
      toy.reviewNow();
      goThrough(toy);
    }
    return toy;
  };
  const isOpenAfter = (toy, seconds) => {
    toy.advanceTo(toy.state.now + seconds * 1000);
    return !!toy.state.panel;
  };
  // As panelAtThePlainEnd: an appearance brought both of Arte's cards, met
  // an hour before, so nothing's met in full and See more has none.
  const plainEnd = () => {
    const toy = new ToyFicha({ decks: [deckOf('arte', 2)], now: at(14, 9), speed: 0 });
    toy.addDeck('arte');
    ['arte-0', 'arte-1'].forEach((id) => Object.assign(toy.card(id), rate(toy.card(id), 1, at(14, 9))));
    toy.state.now = at(14, 10);
    toy.open('appearance', ['arte-0', 'arte-1']);
    goThrough(toy);
    return toy;
  };
  const plain = plainEnd();
  const plainAtFour = isOpenAfter(plain, 4);
  const plainAtFive = isOpenAfter(plain, 1);
  const saysMore = atTheEndOf(4);
  const saysHowMany = says(saysMore.waitingForAnotherDay());
  const moreAtNine = isOpenAfter(saysMore, 9);
  const moreAtTen = isOpenAfter(saysMore, 1);
  const hovered = plainEnd();
  hovered.pointerOver(true);
  const overAtSixty = isOpenAfter(hovered, 60);
  hovered.pointerOver(false);
  const leftAtFour = isOpenAfter(hovered, 4);
  const leftAtFive = isOpenAfter(hovered, 1);
  check("the panel's plain end closes at 5 seconds, one that says how many wait at 10, and the pointer over it holds it until 5 seconds after it leaves",
    plainAtFour && !plainAtFive && saysHowMany === '20,58' && moreAtNine && !moreAtTen && overAtSixty && leftAtFour && !leftAtFive,
    [plainAtFour, plainAtFive, saysHowMany, moreAtNine, moreAtTen, overAtSixty, leftAtFour, leftAtFive]);
  // noneWaitingReadsAsToday.
  const few = appWith(15);
  reviewEverything(few, dayBack);
  few.reviewNow();
  const noLimit = appWith(78, 0, null);
  reviewEverything(noLimit, dayBack);
  noLimit.reviewNow();
  check('with none waiting, review now with nothing due says nothing of waiting cards, also with no limit',
    few.waitingForAnotherDay() === null && noLimit.waitingForAnotherDay() === null,
    [few.waitingForAnotherDay(), noLimit.waitingForAnotherDay()]);
}

// SeeMoreTests.seeMoreBringsTheLeftoversFirst and nothingMoreWithoutOtherCards,
// with ReviewsADayTests.noneWaitingReadsAsToday's `canSeeMore`: at the panel's
// end, See more brings the due cards that didn't fit first, then the closest
// to being due, as reviews ahead, and no new card, so the done panel offers
// See more (#589); with no other card met, there's nothing more to see, and
// it offers Done.
{
  const deck = { id: 'palabras', name: 'palabras', cards: Array.from({ length: 10 }, (_, i) => ({ front: `palabra ${i}`, back: '' })) };
  const app = new ToyFicha({ decks: [deck], now: start, speed: 0 });
  app.addDeck('palabras');
  const meet = (id, g, t) => Object.assign(app.card(id), rate(app.card(id), g, t, app.scheduler));
  const due = [0, 1, 2, 3, 4, 5, 6].map((i) => `palabras-${i}`);
  const [later, muchLater] = ['palabras-7', 'palabras-8'];
  // Seven cards on their second step, due 4 hours after they were met;
  // `later` due half an hour after the panel opens, `muchLater` an hour
  // after, both on their first step; and palabras-9, new.
  due.forEach((id) => meet(id, 3, start));
  meet(later, 1, start + 3.5 * HOUR);
  meet(muchLater, 1, start + 4 * HOUR);
  app.state.now = start + 4 * HOUR;
  // With no panel open, See more has nothing to bring, though cards are due.
  const noPanel = [app.canSeeMore(), app.seeMoreCards().length];
  app.seeMore();
  check('with no panel open, See more brings nothing and opens no panel',
    noPanel.join() === 'false,0' && !app.state.panel,
    [noPanel, app.state.panel]);
  app.reviewNow();
  const shown = [...app.state.panel.queue];
  // Mid-panel, See more has nothing to bring, though due cards didn't fit.
  const midPanel = [app.canSeeMore(), app.seeMoreCards().length];
  app.seeMore();
  check('mid-panel, See more brings nothing and leaves the panel as it is',
    midPanel.join() === 'false,0' && app.state.panel.queue.join() === shown.join() && !app.state.panel.done,
    [midPanel, app.state.panel.queue]);
  while (app.currentCard()) {
    app.flip();
    app.rate(2);
  }
  const offered = app.canSeeMore();
  app.seeMore();
  const more = app.state.panel.queue.slice(shown.length);
  const leftovers = due.filter((id) => !shown.includes(id));
  check('at the panel\'s end, See more brings the 2 due cards that didn\'t fit, then the closest to being due, and no new card, so the end offers it',
    shown.length === 5 && offered && more.join() === [...leftovers, later, muchLater].join(),
    [shown.length, offered, more]);

  const two = new ToyFicha({ decks: [{ id: 'dos', name: 'dos', cards: [{ front: 'serendipia', back: '' }, { front: 'ubuntu', back: '' }] }], now: start, speed: 0 });
  two.addDeck('dos');
  two.reviewNow();
  const brought = [...two.state.panel.queue];
  two.flip();
  two.rate(1);
  const offeredAtTheEnd = two.canSeeMore();
  const before = JSON.stringify(two.state.panel);
  two.seeMore();
  check('with no other card met, the end has nothing more to see, offers Done, and See more leaves the panel as it is',
    brought.join() === 'dos-0' && two.state.panel.done && !offeredAtTheEnd && JSON.stringify(two.state.panel) === before,
    [brought, two.state.panel.done, offeredAtTheEnd, JSON.stringify(two.state.panel) === before]);
}

// SeeMoreTests.anAppearanceLooksAhead: an appearance's See more takes a card
// due within the look-ahead as due, and one past it as a review ahead.
{
  const MINUTE = 60 * 1000;
  const app = new ToyFicha({ decks: [{ id: 'pal', name: 'pal', cards: [{ front: 'ubuntu', back: '' }, { front: 'petricor', back: '' }] }], now: start, speed: 0 });
  app.addDeck('pal');
  const [ubuntu, petricor] = ['pal-0', 'pal-1'];
  // Met as Fixtures.meet does: rated again, on the first step, due an hour later.
  const meet = (id) => Object.assign(app.card(id), rate(app.card(id), 1, app.state.now, app.scheduler));
  meet(ubuntu);
  app.state.now += 50 * MINUTE;
  meet(petricor);
  app.state.now += 10 * MINUTE;
  // "petricor" is due in 50 minutes, beyond the 20-minute look-ahead.
  app.open('appearance', [ubuntu]);
  app.flip();
  app.rate(3);
  const first = app.seeMoreCards();
  const pastTheLookAhead = app.card(petricor).due > app.panelHorizon();
  app.close();
  app.state.now += 35 * MINUTE;
  // Swift opens this appearance with no card; the toy's panel has no such
  // state, so this one opens done, where See more is offered.
  app.open('appearance', []);
  app.state.panel.done = true;
  const later = app.seeMoreCards();
  const withinTheLookAhead = app.card(petricor).due > app.state.now && app.card(petricor).due <= app.panelHorizon();
  app.seeMore();
  const brings = app.currentCard() && app.currentCard().id;
  check("an appearance's See more brings a card past the look-ahead as a review ahead, and, 35 minutes on, the same card first, as due within it",
    first.join() === petricor && pastTheLookAhead && later.join() === [petricor, ubuntu].join() && withinTheLookAhead && brings === petricor,
    [first, pastTheLookAhead, later, withinTheLookAhead, brings]);
}

// NextCardTests: when the next card comes, as the panel's end and the menu
// say it (#601), with the default settings, unless a case gives active hours
// that cross midnight, from 9 in the morning of the 14th of October; and
// ReviewPanelTests.theEndSaysWhenTheNextCardComes.
{
  const MINUTE = 60 * 1000;
  const toyWith = (fronts, settings) => {
    const toy = new ToyFicha({ decks: [{ id: 'pal', name: 'pal', cards: fronts.map((front) => ({ front, back: '' })) }], now: at(14, 9), speed: 0, settings });
    toy.addDeck('pal');
    return toy;
  };
  // Meets a card at `t`, rated `g`, as Fixtures.meet does with Again and
  // NextCardTests.meetTheDaysTwo with Easy, counting it as one of the day's
  // new cards.
  const meet = (toy, id, g, t) => {
    toy.state.now = t;
    if (toy.state.introduced.day !== E.startOfDay(t)) toy.state.introduced = { day: E.startOfDay(t), count: 0 };
    Object.assign(toy.card(id), rate(toy.card(id), g, t, toy.scheduler));
    toy.state.introduced.count++;
  };
  const says = (next) => JSON.stringify(next);
  // theNextCardComesAroundTheNextAppearance, and theMenuSaysNothingWhileCardsWait.
  const one = toyWith(['serendipia']);
  meet(one, 'pal-0', 1, at(14, 9));
  const around = says(one.nextCard());
  const beforeItsDue = says(one.menuLine());
  one.state.now = at(14, 10);
  const whileItWaits = one.menuLine();
  check("before Ficha's day ends, the next card comes around the next appearance, and the menu says nothing while one waits",
    around === says({ around: at(14, 10) }) && beforeItsDue === around && one.dueCount() === 1 && whileItWaits === null,
    [around, beforeItsDue, one.dueCount(), whileItWaits]);
  // aNextAppearanceTomorrowIsAllForToday, atHalfPastThreeAnAppearanceAtNineIsTheNextDays
  // and aNextAppearanceDaysLaterIsAllForTodayAlone.
  const daysTwo = (leavingANewCard) => {
    const toy = toyWith(leavingANewCard ? ['ubuntu', 'petricor', 'serendipia'] : ['ubuntu', 'petricor']);
    ['pal-0', 'pal-1'].forEach((id) => meet(toy, id, 4, at(14, 21)));
    return toy;
  };
  const tomorrow = daysTwo(true);
  const atNine = says(tomorrow.nextCard());
  tomorrow.state.now = at(15, 3, 30);
  const atHalfPastThree = says(tomorrow.nextCard());
  const notToday = says(daysTwo(false).nextCard());
  check("in Ficha's next day, it's all for today with more tomorrow from 9:00, at 3:30 too, and days later, all for today alone",
    atNine === says({ tomorrow: at(15, 9) }) && atHalfPastThree === atNine && notToday === says({ notToday: true }),
    [atNine, atHalfPastThree, notToday]);
  // hoursPastTheDaysStartBringMoreFromItsStart and
  // hoursPastMidnightBringMoreTheNextNight: the day's two met easy at 23:00
  // with active hours from 22 to 6, and at 2:00 on the 15th, still tonight by
  // Ficha's day, from 20 to 3, with a third left.
  const crossing = (activeHours, t) => {
    const toy = toyWith(['ubuntu', 'petricor', 'serendipia'], { ...E.SETTINGS, activeHours });
    ['pal-0', 'pal-1'].forEach((id) => meet(toy, id, 4, t));
    return says(toy.nextCard());
  };
  const pastTheDay = crossing([22, 6], at(14, 23));
  const night = crossing([20, 3], at(15, 2));
  check("with hours that cross midnight, more come tomorrow from 4:00, Ficha's next day's start, from 22 to 6, and from 20:00 that evening, from 20 to 3",
    pastTheDay === says({ tomorrow: at(15, 4) }) && night === says({ tomorrow: at(15, 20) }), [pastTheDay, night]);
  // noAppearancePlannedIsAllForNow.
  const flagged = toyWith(['ubuntu']);
  flagged.flagCard('pal-0', 'Falta decir de dónde viene');
  check("with no appearance planned, it's all for now", says(flagged.nextCard()) === says({ allForNow: true }),
    flagged.nextCard());
  // ReviewPanelTests.theEndSaysWhenTheNextCardComes: ubuntu, met at 9:00, is
  // due at 10:00, and petricor, met at 9:15, at 10:15; at its end, the
  // appearance that brought ubuntu alone at 10:00 says the next comes once
  // the separation from then passed.
  const panel = toyWith(['ubuntu', 'petricor']);
  meet(panel, 'pal-0', 1, at(14, 9));
  meet(panel, 'pal-1', 1, at(14, 9) + 15 * MINUTE);
  panel.state.now = at(14, 10);
  panel.open('appearance', ['pal-0']);
  panel.flip();
  panel.rate(3);
  check("at the panel's end, the next card comes around the next appearance, the separation after now",
    panel.state.panel.done && says(panel.state.panel.nextCard) === says({ around: at(14, 10, 30) }),
    panel.state.panel.nextCard);
}

// StatisticsTests (FichaCoreTests), #675: the four numbers over a card's
// review log, its first review, New to me, left out of the share
// remembered, and Ficha's days from 4:00.
{
  const { statisticsNumbers } = E;
  const card = (log) => ({ reviewLog: log.map(([g, t]) => ({ t, g })) });
  // theDaysCountFichasDays: 23:00 and 3:00 are one Ficha's day from 4:00,
  // and two from midnight; 5:00 on the 8th starts another either way.
  const late = [card([[3, at(6, 23)], [3, at(7, 3)], [3, at(8, 5)]])];
  check("the days count Ficha's days, so a review at 3:00 counts for the day before at 4:00",
    statisticsNumbers(late, { ...E.SETTINGS, dayStartsAtHour: 4 }).days === 2
      && statisticsNumbers(late, { ...E.SETTINGS, dayStartsAtHour: 0 }).days === 3,
    statisticsNumbers(late));
  // theFirstReviewIsLeftOutOfTheShare: met, then forgotten the next day.
  const met = statisticsNumbers([card([[3, at(6, 10)]])]);
  const forgot = statisticsNumbers([card([[3, at(6, 10)], [1, at(7, 10)]])]);
  check("a new card's first review is left out of the share remembered, which is none until a card already met is reviewed",
    met.rememberedOf === 0 && met.rememberedShare === null && met.reviews === 1
      && forgot.rememberedOf === 1 && forgot.remembered === 0 && forgot.rememberedShare === 0 && forgot.days === 2,
    { met, forgot });
  // noReviewCountsNothing.
  const none = statisticsNumbers([card([])]);
  check('with no review, the numbers are zero and the share remembered is none',
    none.cardsSeen === 0 && none.reviews === 0 && none.days === 0 && none.rememberedShare === null, none);
}

// CardSizeTests.aPictureGivesWayToTheText, twoPicturesShareTheRoom,
// underNormalAPictureIsWhatTheSizeAsks and
// withNoTallestAPictureIsWhatTheSizeAsks: in a panel 632 points tall at
// most, a laptop's, a picture gives way to its card's text above 100% (#673).
{
  const { pictureHeight } = E;
  const floor = 632 / 3;
  check('at 180%, a picture is what the size asks while its card fits', near(pictureHeight(180, 632, 200, 1), 379.2), pictureHeight(180, 632, 200, 1));
  check('at 180%, a card whose rest takes 312 points leaves its picture 320', near(pictureHeight(180, 632, 312, 1), 320), pictureHeight(180, 632, 312, 1));
  check('at 180%, a picture stops at its height at 100%', near(pictureHeight(180, 632, 500, 1), floor), pictureHeight(180, 632, 500, 1));
  check('the room is whole points, rounded down', near(pictureHeight(180, 632, 311.4, 1), 320), pictureHeight(180, 632, 311.4, 1));
  check('a card with no picture: what the size asks', near(pictureHeight(180, 632, 900, 0), 379.2), pictureHeight(180, 632, 900, 0));
  check('two pictures share the room, half each', near(pictureHeight(180, 632, 132, 2), 250), pictureHeight(180, 632, 132, 2));
  check('two pictures stop at their height at 100%', near(pictureHeight(180, 632, 232, 2), floor), pictureHeight(180, 632, 232, 2));
  check('under 100%, a picture is what the size asks', near(pictureHeight(80, 632, 600, 1), floor * 0.8), pictureHeight(80, 632, 600, 1));
  check('with no tallest, a picture is what the size asks', pictureHeight(200, Infinity, 900, 1) === 560, pictureHeight(200, Infinity, 900, 1));
}

// StatisticsTests (FichaCoreTests), #682: each Ficha's day's answers.
{
  const { reviewsByDay } = E;
  const card = (log) => ({ reviewLog: log.map(([g, t]) => ({ t, g })) });
  const midnight = (day, month = 9) => new Date(2026, month, day).getTime();
  // eachDayHasItsReviews: 3:00 on the 7th counts for the 6th; card 3 is in
  // no deck picked.
  const one = card([[3, at(6, 10)], [3, at(7, 3)]]);
  const two = card([[3, at(8, 10)]]);
  const byDay = reviewsByDay([one, two], midnight(5), midnight(9), { ...E.SETTINGS, dayStartsAtHour: 4 });
  check("each Ficha's day has its reviews, a review at 3:00 counting for the day before, and a day with none is there with zero",
    byDay.map((d) => d.reviews).join() === '0,2,0,1,0' && byDay[0].day === midnight(5) && byDay[4].day === midnight(9),
    byDay);
}

// StatisticsTests (FichaCoreTests), #686: a calendar year, January to
// December, a column a week, its months' columns, a review before 4:00 on
// January 1 in the year before, the greens against the year's busiest day,
// the days to come and the arrow keys' moves.
{
  const { reviewCalendar, firstYear, yearOfFichasDay } = E;
  const card = (log) => ({ reviewLog: log.map(([g, t]) => ({ t, g })) });
  const fours = { ...E.SETTINGS, dayStartsAtHour: 4 };
  const midnight = (day, month, year = 2026) => new Date(year, month - 1, day).getTime();
  // theCalendarHoldsAYear: 2026 starts on a Thursday and ends on a
  // Thursday: 4 days of 2025 before it from Sunday, 3 from Monday. 2028, a
  // leap year, starts on a Saturday and ends on a Sunday: from Sunday, 6
  // days of 2027 before it and 6 of 2029 after it, 54 columns.
  for (const [year, firstWeekday, columns, before, after] of [[2026, 1, 53, 4, 2], [2026, 2, 53, 3, 3], [2028, 1, 54, 6, 6], [2028, 2, 53, 5, 0]]) {
    const grid = reviewCalendar([], year, new Date(2026, 11, 7, 10).getTime(), fours, firstWeekday);
    const slots = grid.weeks.flat();
    const days = grid.days.map((d) => d.day);
    const consecutive = days.slice(1).every((t, i) => { const d = new Date(days[i]); d.setDate(d.getDate() + 1); return d.getTime() === t; });
    check(`the calendar of ${year} from ${firstWeekday === 1 ? 'Sunday' : 'Monday'} holds ${columns} columns, a week each from January 1's to December 31's, with no day of another year`,
      grid.year === year && grid.weeks.length === columns && grid.weeks.every((w) => w.length === 7)
        && slots.slice(0, before).every((d) => d === null) && slots.slice(slots.length - after).every((d) => d === null)
        && slots.length === before + days.length + after && days[0] === midnight(1, 1, year) && days[days.length - 1] === midnight(31, 12, year)
        && days.length === (year === 2028 ? 366 : 365) && consecutive,
      { columns: grid.weeks.length, days: days.length, first: slots.findIndex(Boolean) });
  }
  // theMonthsNameTheirColumns: 2026 from Monday: February 1 is a Sunday, so
  // February's column is the next, which starts on Monday the 2nd.
  const months = reviewCalendar([], 2026, at(28, 10), fours, 2);
  const named = Object.entries(months.monthStarts).map(([c, d]) => [Number(c), d]).sort((x, y) => x[0] - y[0]);
  check('the calendar names January over its first column, and each other month over the first column that starts in it',
    named.length === 12 && named[0][0] === 0 && named[0][1] === midnight(1, 1)
      && named.map(([, d]) => new Date(d).getMonth() + 1).join() === '1,2,3,4,5,6,7,8,9,10,11,12'
      && months.monthStarts[5] === midnight(2, 2),
    named.map(([c, d]) => [c, new Date(d).toDateString()]));
  // aReviewBeforeFourOnNewYearsDayIsTheYearBefore: at 2:00 on January 1,
  // 2027, the Ficha's day is still December 31, 2026's.
  const newYear = new Date(2027, 0, 1, 2).getTime();
  const later = new Date(2027, 0, 3, 10).getTime();
  const one = card([[3, newYear]]);
  const two = card([[3, later]]);
  const in2026 = reviewCalendar([one, two], 2026, later, fours);
  const in2027 = reviewCalendar([one, two], 2027, later, fours);
  const lastOf2026 = in2026.days[in2026.days.length - 1];
  check("a review at 2:00 on January 1 counts on December 31 of the year before, which is its first review's year",
    lastOf2026.day === midnight(31, 12) && lastOf2026.reviews === 1
      && in2027.days[0].day === midnight(1, 1, 2027) && in2027.days[0].reviews === 0
      && firstYear([one, two], fours) === 2026 && firstYear([two], fours) === 2027 && firstYear([card([])], fours) === null
      && yearOfFichasDay(newYear, fours) === 2026,
    { lastOf2026, firstOf2027: in2027.days[0], first: firstYear([one, two], fours) });
  // theGreenStepsUpAgainstTheYearsBusiest: December 2025's busiest day, of
  // 12, isn't in 2026's calendar.
  const busy = [...Array.from({ length: 12 }, (_, i) => card([[3, new Date(2025, 11, 20, 10, i).getTime()]])),
    ...Object.entries({ 20: 1, 21: 2, 22: 3, 23: 6 }).flatMap(([day, n]) =>
      Array.from({ length: n }, (_, i) => card([[3, at(Number(day), 10, i)]])))];
  const grid = reviewCalendar(busy, 2026, at(28, 10), fours);
  const levels = [20, 21, 22, 23, 24].map((day) => grid.level(grid.days.find((d) => d.day === midnight(day, 10))));
  check("a day's green steps up to 3 with its reviews against the busiest day of the year shown, and a day with none is gray",
    levels.join() === '1,1,2,3,0', levels);
  // withNoReviewEveryDayIsGray.
  const none = reviewCalendar([], 2026, at(28, 10), fours);
  check("with no review, the year's days are there, every day gray",
    none.days.length === 365 && none.days.every((d) => d.reviews === 0 && none.level(d) === 0), none.days.length);
  // theDaysAfterTodayAreToCome: at 2:00 on Thursday, October 29, today's
  // Ficha's day is still Wednesday the 28th's.
  const coming = reviewCalendar([], 2026, at(29, 2), fours);
  const toCome = coming.days.filter((d) => coming.isToCome(d)).map((d) => d.day);
  check("the days after today's Ficha's day are still to come, today and the days before it aren't",
    coming.today === midnight(28, 10) && toCome[0] === midnight(29, 10) && toCome[toCome.length - 1] === midnight(31, 12) && toCome.length === 64,
    { today: new Date(coming.today).toDateString(), count: toCome.length });
  // theArrowKeysMoveThroughTheYear: 2026 from Sunday: its first week holds
  // Thursday, January 1, to Saturday the 3rd; its last, Sunday, December
  // 27, to Thursday the 31st. The toy has no `ReviewCalendar.none`, so the
  // test's last line, no day with no calendar, isn't copied.
  const year = reviewCalendar([], 2026, at(28, 10), fours, 1);
  const past = reviewCalendar([], 2025, at(28, 10), fours, 1);
  const move = (step, from) => { const d = year.day(step, from); return d && d.day; };
  const moves = [
    [move('dayBefore', null), midnight(28, 10)],
    [move('dayBefore', midnight(28, 10)), midnight(27, 10)],
    [move('dayAfter', midnight(28, 10)), midnight(29, 10)],
    [move('weekBefore', midnight(28, 10)), midnight(21, 10)],
    [move('weekAfter', midnight(28, 10)), midnight(4, 11)],
    [move('weekBefore', midnight(4, 1)), midnight(1, 1)],
    [move('weekBefore', midnight(2, 1)), midnight(2, 1)],
    [move('dayBefore', midnight(1, 1)), midnight(1, 1)],
    [move('weekAfter', midnight(26, 12)), midnight(31, 12)],
    [move('weekAfter', midnight(30, 12)), midnight(30, 12)],
    [move('dayAfter', midnight(31, 12)), midnight(31, 12)],
    [past.day('dayBefore', null).day, midnight(31, 12, 2025)],
  ];
  check("the arrow keys go a day up and down and a week sideways, to the year's first or last day from a weekday the first or last week doesn't hold, and stay at the ends",
    moves.every(([got, want]) => got === want),
    moves.map(([got, want], i) => (got === want ? i : [i, got && new Date(got).toDateString(), want && new Date(want).toDateString()])));
}

// StatisticsTests (FichaCoreTests), #683: how many times each card was
// forgotten, a card's first answer, New to me, left out, and the order.
{
  const { forgotCounts } = E;
  const card = (id, log) => ({ id, reviewLog: log.map(([g, t]) => ({ t, g })) });
  // aLearningStepsAgainCounts: its first review, again, met the card; the
  // next again was on its first learning step.
  const learning = forgotCounts([card(1, [[1, at(6, 10)], [1, at(6, 11)], [3, at(6, 12)], [3, at(6, 16)]])]);
  check("a new way's first again doesn't count as forgotten, and an again on a learning step does",
    learning.length === 1 && learning[0].id === 1 && learning[0].times === 1 && learning[0].lastForgotAt === at(6, 11),
    learning);
  // theMostForgottenComeFirst: cards 1, 2 and 4 forgotten twice, card 2
  // last, and 1 and 4 at the same moment; card 3 once; card 5 never.
  const twice = (id, hour) => card(id, [[3, at(6, 8)], [1, at(6, 9)], [1, at(6, hour)]]);
  const order = forgotCounts([twice(1, 15), twice(2, 16), twice(4, 15), card(3, [[3, at(6, 8)], [1, at(6, 18)]]),
    card(5, [[3, at(6, 8)], [3, at(7, 8)]])]);
  check('the cards forgotten most come first, a tie going to the card forgotten last, then to the lower id, and a card never forgotten isn\'t there',
    order.map((c) => c.id).join() === '2,1,4,3' && order.map((c) => c.times).join() === '2,2,2,1', order);
}

console.log(failed
  ? `\n${failed} failed: mockups/kit/engine.js no longer matches FichaKit's tests. Change engine.js until they pass, or the case above if the Swift test it copies changed (mockups/README.md).`
  : '\nAll match FichaKit.');
process.exit(failed ? 1 : 0);
