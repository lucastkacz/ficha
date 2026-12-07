/*
 * Ficha mock kit: the toy engine.
 *
 * Plain JavaScript, no React, so it runs in a page and in Node alike.
 * It imitates FichaCore closely enough for a mock to feel right, in what
 * mockups/README.md's "What the toy engine copies" lists: since #490, the
 * pace, the queue of decks, the finish date and 85% on a new install too.
 * It is a toy:
 * FichaCore, with its tests, decides the real logic. A rule that comes out
 * of a mock goes into the decision's issue and is built in Swift with its
 * tests (mockups/README.md).
 */
(function (root) {
  'use strict';

  const SECOND = 1000;
  const MINUTE = 60 * SECOND;
  const HOUR = 60 * MINUTE;
  const DAY = 24 * HOUR;

  // ---------------------------------------------------------------------
  // FSRS-6, default parameters (fsrs-rs DEFAULT_PARAMETERS).
  // ---------------------------------------------------------------------
  const W = [
    0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, 0.001, 1.8722, 0.1666, 0.796, 1.4835, 0.0614,
    0.2629, 1.6483, 0.6014, 1.8729, 0.5425, 0.0912, 0.0658, 0.1542,
  ];
  const DECAY = -W[20];
  const FACTOR = Math.pow(0.9, 1 / DECAY) - 1;
  const clamp = (x, lo, hi) => Math.min(hi, Math.max(lo, x));

  const FSRS = {
    W,
    retrievability(days, S) {
      return Math.pow(1 + (FACTOR * days) / S, DECAY);
    },
    intervalDays(S, retention) {
      return (S / FACTOR) * (Math.pow(retention, 1 / DECAY) - 1);
    },
    initStability: (g) => W[g - 1],
    initDifficulty: (g) => clamp(W[4] - Math.exp(W[5] * (g - 1)) + 1, 1, 10),
    nextDifficulty(D, g) {
      const delta = -W[6] * (g - 3);
      const damped = D + (delta * (10 - D)) / 9;
      // Mean reversion toward easy's initial difficulty before clamping, as fsrs-rs does.
      const target = W[4] - Math.exp(W[5] * 3) + 1;
      return clamp(W[7] * target + (1 - W[7]) * damped, 1, 10);
    },
    recallStability(D, S, R, g) {
      const hard = g === 2 ? W[15] : 1;
      const easy = g === 4 ? W[16] : 1;
      return S * (1 + Math.exp(W[8]) * (11 - D) * Math.pow(S, -W[9]) * (Math.exp(W[10] * (1 - R)) - 1) * hard * easy);
    },
    forgetStability(D, S, R) {
      const next = W[11] * Math.pow(D, -W[12]) * (Math.pow(S + 1, W[13]) - 1) * Math.exp(W[14] * (1 - R));
      return Math.min(next, S / Math.exp(W[17] * W[18]));
    },
    shortTermStability(S, g) {
      let inc = Math.exp(W[17] * (g - 3 + W[18])) * Math.pow(S, -W[19]);
      if (g >= 3) inc = Math.max(inc, 1);
      return S * inc;
    },
    /** The memory state after rating g, `days` after the last review. */
    nextMemory(mem, g, days) {
      if (!mem) return { S: FSRS.initStability(g), D: FSRS.initDifficulty(g) };
      const D = FSRS.nextDifficulty(mem.D, g);
      if (days < 1) return { S: FSRS.shortTermStability(mem.S, g), D };
      const R = FSRS.retrievability(days, mem.S);
      const S = g === 1 ? FSRS.forgetStability(mem.D, mem.S, R) : FSRS.recallStability(mem.D, mem.S, R, g);
      return { S, D };
    },
  };

  // ---------------------------------------------------------------------
  // The scheduler: Anki's steps on top of FSRS, as FichaCore's standard.
  // ---------------------------------------------------------------------
  const SCHEDULER = {
    learningSteps: [1 * HOUR, 4 * HOUR],
    relearningSteps: [1 * HOUR],
    retention: 0.9,
    longestIntervalDays: 36500,
  };
  /** ADR 0034: the desired retention a new install starts at, as FichaCore's `Scheduler.newInstall`. */
  const NEW_INSTALL_RETENTION = 0.85;

  /**
   * Anki's fuzz: a graduated interval of 3 days or more moves a little,
   * from about 15% on short intervals to 5% on long ones, so cards added
   * together don't stay together. The same card, at the same review, always
   * lands on the same day.
   */
  function fuzz(days, card, longest) {
    if (days < 2.5) return days;
    const ranges = [
      [2.5, 7, 0.15],
      [7, 20, 0.1],
      [20, Infinity, 0.05],
    ];
    const delta = ranges.reduce((d, [from, to, f]) => d + f * Math.max(0, Math.min(days, to) - from), 1);
    const lower = Math.max(2, Math.round(days - delta));
    const upper = Math.min(longest, Math.round(days + delta));
    const random = seeded(hash(`${card.id}:${card.reps || 0}`))();
    return Math.min(upper, lower + Math.floor(random * (upper - lower + 1)));
  }
  function hash(text) {
    let h = 2166136261;
    for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 16777619);
    return h >>> 0;
  }

  /**
   * A card's next state for rating g (1 Again, 2 Hard, 3 Good, 4 Easy) at
   * `now`, as FichaCore's scheduler gives it: FSRS's memory, counting the
   * days since the last review rounded to the nearest whole day (0 days is
   * a same-day review), and Anki's learning and relearning steps.
   */
  function rate(card, g, now, settings = SCHEDULER) {
    const days = card.last == null ? 0 : Math.round((now - card.last) / DAY);
    const mem = FSRS.nextMemory(card.mem, g, days);
    const next = { ...card, mem, last: now, reps: (card.reps || 0) + 1 };
    const longest = settings.longestIntervalDays;
    const fsrsDays = (m) => clamp(Math.round(FSRS.intervalDays(m.S, settings.retention)), 1, longest);
    const graduateIn = (ivl) => {
      next.state = 'review';
      next.step = 0;
      next.ivlDays = ivl;
      next.due = now + ivl * DAY;
      return next;
    };
    const graduate = () => graduateIn(fuzz(fsrsDays(mem), card, longest));
    const stepTo = (steps, i, delay) => {
      next.step = i;
      next.due = now + (delay ?? steps[i]);
      return next;
    };
    const inSteps = (steps) => {
      if (!steps.length) return graduate();
      const i = card.state === 'new' ? 0 : Math.min(card.step || 0, steps.length - 1);
      if (g === 1) return stepTo(steps, 0);
      if (g === 2) {
        const delay = i === 0 ? (steps.length > 1 ? (steps[0] + steps[1]) / 2 : steps[0] * 1.5) : steps[i];
        return stepTo(steps, i, delay);
      }
      if (g === 3 && i + 1 < steps.length) return stepTo(steps, i + 1);
      return graduate();
    };

    if (card.state === 'new' || card.state === 'learning') {
      next.state = 'learning';
      if (card.state === 'new') next.firstSeen = now;
      return inSteps(settings.learningSteps);
    }
    if (card.state === 'relearning') return inSteps(settings.relearningSteps);
    // A review.
    if (g === 1) {
      next.lapses = (card.lapses || 0) + 1;
      // With no relearning steps, a lapse goes straight to FSRS's interval, without the fuzz.
      if (!settings.relearningSteps.length) return graduateIn(fsrsDays(mem));
      next.state = 'relearning';
      return stepTo(settings.relearningSteps, 0);
    }
    // Anki keeps a review's buttons in order, Hard < Good < Easy, a day
    // apart, within the longest interval.
    const raw = (h) => fuzz(fsrsDays(FSRS.nextMemory(card.mem, h, days)), card, longest);
    const hard = Math.min(raw(2), raw(3));
    const good = Math.min(longest, Math.max(raw(3), hard + 1));
    const easy = Math.min(longest, Math.max(raw(4), good + 1));
    return graduateIn({ 2: hard, 3: good, 4: easy }[g]);
  }

  /** What each rating would do, as the panel shows above its buttons. */
  function preview(card, now, settings = SCHEDULER) {
    const out = {};
    for (const g of [1, 2, 3, 4]) {
      const n = rate(card, g, now, settings);
      out[g] = { card: n, wait: n.due - now };
    }
    return out;
  }

  // ---------------------------------------------------------------------
  // How an interval reads on the buttons: 10m, 2h 30m, 4h, 3d, 1.5mo, 2.1y.
  // ---------------------------------------------------------------------
  function formatInterval(ms) {
    const minutes = Math.round(ms / MINUTE);
    if (minutes < 60) return `${Math.max(1, minutes)}m`;
    if (minutes < 24 * 60) {
      const h = Math.floor(minutes / 60);
      const m = minutes % 60;
      return m ? `${h}h ${m}m` : `${h}h`;
    }
    const days = ms / DAY;
    const tenths = (x) => (Math.round(x * 10) / 10).toString();
    if (days < 365 / 12) return `${Math.round(days)}d`;
    if (days < 365) return `${tenths(days / (365 / 12))}mo`;
    return `${tenths(days / 365)}y`;
  }

  // ---------------------------------------------------------------------
  // When Ficha shows up: ReviewSettings.defaults.
  // ---------------------------------------------------------------------
  const SETTINGS = {
    cardsPerAppearance: 5,
    lookAhead: 20 * MINUTE,
    activeHours: [9, 22],
    separation: 30 * MINUTE,
    waitAfterSuppression: 2 * MINUTE,
    autoClose: 10 * MINUTE,
    waitAfterWaking: 2 * MINUTE,
    // What holds an appearance back, each a key of SUPPRESSIONS.
    suppressionsThatApply: ['meeting', 'video', 'fullScreen'],
    // At most this many new cards an appearance brings (ReviewNow.bringsNewCard: one).
    newPerAppearance: 1,
    // Where new cards come from: 'queue', one deck at a time (ADR 0034), or
    // 'together', every deck in turn: the day's new cards split between the
    // decks, ADR 0034's "one pace split between them". The app itself takes
    // them as 'queue' does (ReviewNow.pickCards).
    newCardsFrom: 'queue',
    // New cards a day count by Ficha's day, from 4:00 to 4:00, as
    // ReviewNow's metToday does, and so do the finish date and the days the
    // mock names (ADR 0045).
    dayStartsAtHour: 4,
    // The reviews a day (ADR 0046): at most this many reviews of graduated
    // cards a day, by Ficha's day, or null for no limit, as
    // ReviewSettings.reviewsADay.
    reviewsADay: 20,
  };

  /**
   * ADR 0034: one pace for all decks, the new cards a day the user meets.
   * Steady to start. The numbers are provisional: the Lab measured each
   * pace's appearances and minutes a weekday (#490).
   */
  const PACES = [
    { id: 'chill', name: 'Chill', perDay: 1 },
    { id: 'steady', name: 'Steady', perDay: 2 },
    { id: 'faster', name: 'Faster', perDay: 4 },
  ];
  /** A pace by its id; a number is any count a day, as the Lab tries. */
  const paceOf = (id) =>
    typeof id === 'number' ? { id, name: `${id} a day`, perDay: id } : PACES.find((p) => p.id === id) || PACES[1];

  /**
   * ADR 0034's finish date, in days from today, for each deck of a queue:
   * `left` is each deck's new cards still to meet, in the queue's order, and
   * `today` the new cards today may still bring. `soonest` is if every day
   * has appearances, `latest` if five days in seven do.
   */
  function finishDays({ left, perDay, today = 0 }) {
    let total = 0;
    return left.map((n) => {
      total += n;
      const days = Math.ceil(Math.max(0, total - today) / perDay);
      return { soonest: days, latest: Math.ceil((days * 7) / 5) };
    });
  }

  /** The suppressions of AppearancePlanner, as the log says them. */
  const SUPPRESSIONS = {
    meeting: 'in a meeting',
    video: 'watching a video',
    fullScreen: 'an app in full screen',
  };

  const startOfDay = (t, s = SETTINGS) => {
    const d = new Date(t - s.dayStartsAtHour * HOUR);
    d.setHours(0, 0, 0, 0);
    return d.getTime() + s.dayStartsAtHour * HOUR;
  };
  const dayKey = (t, s = SETTINGS) => startOfDay(t, s);
  const atHour = (t, hour) => {
    const d = new Date(t);
    d.setHours(hour, 0, 0, 0);
    return d.getTime();
  };
  /**
   * The first moment at or after t inside active hours, which cross
   * midnight when they end before they start, as from 20 to 3 they do
   * (ADR 0045).
   */
  function intoActiveHours(t, s = SETTINGS) {
    const h = new Date(t).getHours();
    const [from, to] = s.activeHours;
    const inside = from < to ? h >= from && h < to : h >= from || h < to;
    if (inside) return t;
    return h < from ? atHour(t, from) : atHour(t + DAY, from);
  }
  const inActiveHours = (t, s = SETTINGS) => intoActiveHours(t, s) === t;

  // A small seeded random, so a fast-forward and a Lab run come out the
  // same every time.
  function seeded(seed) {
    let a = seed >>> 0;
    return () => {
      a = (a + 0x6d2b79f5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  /** A made-up learner: how a person might rate a card. */
  function pretendRating(card, now, random) {
    const x = random();
    if (card.state === 'review') {
      const R = FSRS.retrievability((now - card.last) / DAY, card.mem.S);
      if (x > R) return 1;
      return x < R * 0.1 ? 2 : x > R * 0.95 ? 4 : 3;
    }
    if (card.state === 'new') return x < 0.15 ? 1 : x < 0.2 ? 2 : x > 0.95 ? 4 : 3;
    return x < 0.12 ? 1 : x < 0.16 ? 2 : 3;
  }


  // ---------------------------------------------------------------------
  // ToyFicha: the app's state, the clock and the appearances.
  // A tiny store: read `state`, call actions, `subscribe` to changes.
  // ---------------------------------------------------------------------
  class ToyFicha {
    constructor({
      decks,
      now,
      speed = 60,
      settings = SETTINGS,
      scheduler = { ...SCHEDULER, retention: NEW_INSTALL_RETENTION },
      pace = 'steady',
    }) {
      this.settings = { ...settings };
      this.scheduler = { ...scheduler };
      this.listeners = new Set();
      const cards = [];
      for (const deck of decks) {
        deck.cards.forEach((c, i) =>
          cards.push({
            id: `${deck.id}-${i}`,
            deckId: deck.id,
            order: i,
            front: c.front,
            back: c.back,
            // Each side's formatting as Ficha's canonical HTML, as the deck's
            // file holds it, or null for none (#644): the preview of one of
            // Ficha's decks draws it.
            frontHTML: c.frontHTML || null,
            backHTML: c.backHTML || null,
            picture: Boolean(c.picture),
            source: c.source || null,
            tags: c.tags || [],
            state: 'new',
            step: 0,
            mem: null,
            due: null,
            last: null,
            // When it came in, with its deck, and when its front or back
            // last changed, as the Cards window's Details say them: null
            // until its deck is added, and always, since no mock edits a
            // card.
            createdAt: null,
            editedAt: null,
            // Its review log, oldest first: when it was rated, how, and how
            // long it waits after, as the Cards window's Details lists it.
            reviewLog: [],
          }),
        );
      }
      this.state = {
        now,
        speed,
        paused: false,
        // What holds appearances back: null, or one of SUPPRESSIONS' keys.
        suppression: null,
        suppressionEndedAt: null,
        heldBack: false,
        // Whether the Welcome page is open, which holds appearances back, as
        // the app's AppearanceLoop does, so the two don't compete (#597).
        welcomeOpen: false,
        // The app's one size, every window's, as a percent (CardSize, ADR 0056, #661).
        size: 100,
        // ADR 0034: one pace for all decks, and the queue new cards come from.
        pace,
        queue: [],
        decks: decks.map(({ cards: _, ...d }) => ({ ...d, added: false, addedAt: null, metAllAt: null, setAside: false })),
        cards,
        panel: null,
        lastClosedAt: null,
        introduced: { day: dayKey(now, settings), count: 0 },
        // Today's reviews of graduated cards, which the reviews a day count
        // (ADR 0046).
        reviewed: { day: dayKey(now, settings), count: 0 },
        // The cards set aside on their own, by id, with when: out of the
        // reviews until they're put back (GLOSSARY.md, Set aside).
        cardsSetAside: {},
        // A flagged card's note and when it was flagged, by its id, until
        // it's fixed: out of the reviews, in its deck with its flag (#540).
        flagged: {},
        log: [],
        toast: null,
      };
    }

    // The store.
    subscribe(fn) {
      this.listeners.add(fn);
      return () => this.listeners.delete(fn);
    }
    getState = () => this.state;
    emit() {
      this.state = { ...this.state };
      this.listeners.forEach((fn) => fn());
    }
    /** Marks that cards or decks changed, for views that cache what they compute from them. */
    changed() {
      this.state.revision = (this.state.revision || 0) + 1;
    }
    log(text, kind = 'info') {
      this.state.log = [{ t: this.state.now, text, kind }, ...this.state.log].slice(0, 60);
    }

    // Lookups.
    deck(id) {
      return this.state.decks.find((d) => d.id === id);
    }
    card(id) {
      return this.state.cards.find((c) => c.id === id);
    }
    activeCards() {
      // A deck set aside takes all its cards out of the reviews, a card set
      // aside on its own leaves them too (GLOSSARY.md), and so does a flag,
      // until the card is fixed.
      const added = new Set(this.state.decks.filter((d) => d.added && !d.setAside).map((d) => d.id));
      return this.state.cards.filter((c) => added.has(c.deckId) && !this.isSetAside(c.id) && !this.isFlagged(c.id));
    }
    /** A deck's cards: those that live in it and those in it too (#622). */
    deckCards(id) {
      return this.state.cards.filter((c) => c.deckId === id || (c.alsoIn || []).includes(id));
    }
    /**
     * The cards Statistics counts for `pick` (#689): every card when it's
     * null, All Decks; the cards of the decks a folder holds, each once,
     * when it's an array of deck ids, as `CardGroup.folder` lists them; or a
     * deck's, its cards in it too (#622).
     */
    pickedCards(pick) {
      if (pick == null) return this.state.cards;
      if (Array.isArray(pick)) return this.state.cards.filter((c) => this.cardDecks(c).some((id) => pick.includes(id)));
      return this.deckCards(pick);
    }
    /** Statistics' four numbers of `pick`, as `pickedCards` takes it (#675, #689). */
    statistics(pick) {
      return statisticsNumbers(this.pickedCards(pick), this.settings);
    }
    /**
     * Statistics' calendar of the year `year` of `pick`, as `pickedCards`
     * takes it, at the toy's time, its weeks from Sunday (#682, #686).
     */
    reviewCalendar(pick, year, firstWeekday = 1) {
      return reviewCalendar(this.pickedCards(pick), year, this.state.now, this.settings, firstWeekday);
    }
    /** The year of `pick`'s first review, which the calendar goes back to, or null with none (#686). */
    firstYear(pick) {
      return firstYear(this.pickedCards(pick), this.settings);
    }
    /** This year, by Ficha's day at the toy's time (#686). */
    thisYear() {
      return yearOfFichasDay(this.state.now, this.settings);
    }
    /**
     * How many times each card of `pick`, as `pickedCards` takes it, was
     * forgotten, for the cards forgotten at least once, the most first, as
     * Statistics' Hardest cards and list order them (#683).
     */
    forgotCounts(pick) {
      return forgotCounts(this.pickedCards(pick));
    }
    /** Every deck a card is in, its home first (#622). */
    cardDecks(card) {
      return [card.deckId, ...(card.alsoIn || [])];
    }
    /** Whether the card is set aside on its own, until it's put back. */
    isSetAside(id) {
      return this.state.cardsSetAside[id] != null;
    }
    /** Whether the card is flagged, waiting in its deck until it's fixed (#540). */
    isFlagged(id) {
      return this.state.flagged[id] != null;
    }
    /** A deck's cards not met yet. */
    newLeft(id) {
      return this.deckCards(id).filter((c) => c.state === 'new').length;
    }
    perDay(pace = this.state.pace) {
      return paceOf(pace).perDay;
    }
    /** The decks in the queue, first to last; a deck set aside leaves it. */
    queueDecks() {
      return this.state.queue.map((id) => this.deck(id)).filter((d) => d && !d.setAside);
    }
    /** The deck new cards come from now: the first in the queue with cards not met. */
    currentDeck() {
      return this.queueDecks().find((d) => this.newLeft(d.id) > 0) || null;
    }
    /** New cards today may still bring, for all decks together. */
    newLeftToday(at = this.state.now) {
      const today = dayKey(at, this.settings);
      const used = today === this.state.introduced.day ? this.state.introduced.count : 0;
      return Math.max(0, this.perDay() - used);
    }
    /** Reviews of graduated cards today may still bring: Infinity with no limit (ADR 0046). */
    reviewsLeftToday(at = this.state.now) {
      const most = this.settings.reviewsADay;
      if (most == null) return Infinity;
      const today = dayKey(at, this.settings);
      const used = today === this.state.reviewed.day ? this.state.reviewed.count : 0;
      return Math.max(0, most - used);
    }
    /** Counts a review of a graduated card at `at` toward its day's reviews a day. */
    countReview(at = this.state.now) {
      const today = dayKey(at, this.settings);
      if (this.state.reviewed.day !== today) this.state.reviewed = { day: today, count: 0 };
      this.state.reviewed.count++;
    }
    /**
     * The cards due by `by` that today brings, by the day of `at`, as
     * ReviewNow's todaysDue: shortest interval first, then the longest
     * overdue; every card in its learning or relearning steps, and the
     * graduated ones up to what's left of the reviews a day; and how many
     * graduated cards due wait for another day (ADR 0046).
     */
    todaysDue(by = this.state.now, at = by) {
      let left = this.reviewsLeftToday(at);
      const due = this.dueInTodaysOrder(by);
      const cards = [];
      let waiting = 0;
      for (const c of due) {
        if (c.state !== 'review' || left > 0) {
          if (c.state === 'review') left--;
          cards.push(c);
        } else {
          waiting++;
        }
      }
      return { cards, waiting };
    }
    /** The cards due by `by`, in today's order: shortest interval first, then the longest overdue. */
    dueInTodaysOrder(by = this.state.now) {
      return this.activeCards()
        .filter((c) => c.state !== 'new' && c.due <= by)
        .sort((a, b) => a.due - a.last - (b.due - b.last) || a.due - b.due);
    }
    /**
     * What the review panel's end says of the cards waiting for another day
     * at `at`, once today's reviews a day are all had (ADR 0046, #580), as
     * ReviewSettings.waitingForAnotherDay: { reviewsADay, waiting }, "That's
     * today's 20. 58 more are waiting.", counting those due by the open
     * panel's horizon (`panelHorizon`), within the look-ahead for an
     * appearance; or null while some are left, with no limit, or when none
     * waits.
     */
    waitingForAnotherDay(at = this.state.now) {
      const most = this.settings.reviewsADay;
      if (most == null || this.reviewsLeftToday(at) > 0) return null;
      const waiting = this.todaysDue(this.panelHorizon(at), at).waiting;
      return waiting ? { reviewsADay: most, waiting } : null;
    }
    /**
     * How far the open panel looks for due cards at `at`, as the app's
     * trigger does: an appearance within the look-ahead, a review now at
     * `at` alone.
     */
    panelHorizon(at = this.state.now) {
      return this.state.panel?.kind === 'appearance' ? at + this.settings.lookAhead : at;
    }
    /** What Review now brings today, as the menu counts it (ProgressCounts.due). */
    dueCount(at = this.state.now) {
      return this.todaysDue(at).cards.length;
    }
    /** Whether a suppression holds appearances back now, as Settings lets it. */
    holding() {
      const s = this.state.suppression;
      return !!s && this.settings.suppressionsThatApply.includes(s);
    }

    /**
     * The cards an appearance at `at` would bring, as ReviewNow.pickCards
     * picks them: the cards due within the look-ahead that today brings,
     * as `todaysDue` says, up to the cards an appearance brings, and then
     * one new card if there's room, no card due waits for another day
     * (ADR 0046) and today's pace allows one. The new card comes from the
     * first deck in the queue with cards not met (ADR 0034), or, with
     * `newCardsFrom` 'together', from each deck in turn.
     */
    pickCards(at = this.state.now, lookAhead = this.settings.lookAhead) {
      const max = this.settings.cardsPerAppearance;
      const active = this.activeCards();
      const today = this.todaysDue(at + lookAhead, at);
      const picked = today.cards.slice(0, max).map((c) => c.id);
      const byDeck = this.queueDecks().map((d) =>
        active.filter((c) => c.deckId === d.id && c.state === 'new').sort((a, b) => a.order - b.order),
      );
      const together = this.settings.newCardsFrom === 'together';
      // Together, the decks take turns: each one's first card, then each one's second.
      const fresh = together
        ? byDeck.flatMap((cards, k) => cards.map((c) => ({ c, rank: c.order * byDeck.length + k }))).sort((a, b) => a.rank - b.rank).map((x) => x.c)
        : byDeck.flat();
      const room = today.waiting > 0 ? 0 : Math.min(this.settings.newPerAppearance, this.newLeftToday(at), max - picked.length);
      for (const c of fresh.slice(0, Math.max(0, room))) picked.push(c.id);
      return picked;
    }

    /** When the next appearance would come, and whether a suppression holds it back. */
    nextAppearance() {
      if (this.state.panel) return null;
      return this.plannedAppearance(this.state.lastClosedAt);
    }
    /**
     * When the next appearance comes from now, as if the user rated nothing
     * in between, once the separation passed since `lastClosedAt`, as
     * FichaCore's plannedAppearances plans the first, and whether a
     * suppression holds it back; null when none would come.
     */
    plannedAppearance(lastClosedAt) {
      const s = this.state;
      if (!s.decks.some((d) => d.added)) return null;
      let t = s.now;
      if (lastClosedAt != null) t = Math.max(t, lastClosedAt + this.settings.separation);
      if (s.suppressionEndedAt != null) t = Math.max(t, s.suppressionEndedAt + this.settings.waitAfterSuppression);
      // A new card in the reviews, as FichaCore's plan asks: a flagged one
      // or one set aside never comes.
      const hasNew = this.activeCards().some((c) => c.state === 'new');
      for (let i = 0; i < 30; i++) {
        t = intoActiveHours(t, this.settings);
        // An appearance comes once a card today brings is due; the look-ahead only brings others along.
        const today = this.todaysDue(t);
        if (today.cards.length) break;
        // A new card comes along only while no card due within the look-ahead waits for another day.
        if (hasNew && this.newLeftToday(t) > 0 && !this.todaysDue(t + this.settings.lookAhead, t).waiting) break;
        const dues = this.activeCards()
          .filter((c) => c.state !== 'new' && c.due > t)
          .map((c) => c.due);
        const nextDue = dues.length ? Math.min(...dues) : null;
        const nextDay = startOfDay(t, this.settings) + DAY;
        // A new card, and a due card past the reviews a day, wait for Ficha's next day.
        const candidates = [nextDue, hasNew || today.waiting ? nextDay : null].filter((x) => x != null);
        if (!candidates.length) return null;
        t = Math.min(...candidates);
      }
      return { at: t, heldBack: this.holding(), cards: this.pickCards(t).length };
    }
    /**
     * When the next card comes, as the review panel's end and the menu say
     * it (ADR 0052, #601), as FichaData's Engine.nextCardComing: from the
     * next appearance, which waits the separation from the later of
     * `closingAt`, when the panel is about to close then, and the last
     * closing. `{ around: t }` before Ficha's day ends, "Next card around
     * 16:40."; `{ tomorrow: t }` within Ficha's next day, t the start of its
     * active hours, "That's all for today." and "More tomorrow, from 9:00.";
     * `{ notToday: true }` later, "That's all for today." alone; and
     * `{ allForNow: true }` with none, "That's all for now.".
     */
    nextCard({ closingAt = null } = {}) {
      const s = this.state;
      const closings = [closingAt, s.lastClosedAt].filter((x) => x != null);
      const next = this.plannedAppearance(closings.length ? Math.max(...closings) : null);
      if (!next) return { allForNow: true };
      const nextDay = startOfDay(s.now, this.settings) + DAY;
      if (next.at < nextDay) return { around: next.at };
      if (next.at >= nextDay + DAY) return { notToday: true };
      return { tomorrow: Math.min(intoActiveHours(nextDay, this.settings), next.at) };
    }
    /**
     * The menu's line at its top, as NextCard.menuLine: when the next card
     * comes while no card waits, and null, no line, while `due`, Review
     * now's count, counts some.
     */
    menuLine(due = this.dueCount()) {
      return due > 0 ? null : this.nextCard();
    }

    // The clock.
    tick(realMs) {
      const s = this.state;
      if (!s.paused) this.advanceTo(s.now + realMs * s.speed);
      if (s.toast && performance.now() > s.toast.until) s.toast = null;
      this.emit();
    }
    advanceTo(t) {
      const s = this.state;
      s.now = t;
      const today = dayKey(t, this.settings);
      if (today !== s.introduced.day) s.introduced = { day: today, count: 0 };
      if (today !== s.reviewed.day) s.reviewed = { day: today, count: 0 };
      if (s.panel) {
        const p = s.panel;
        // The end closes on its own a few seconds after it shows, unless the
        // pointer is over it (ADR 0050, ReviewPanelState.endClosesAfter).
        const end = this.endClosesAfter();
        if (end != null && !p.pointerOver && t - Math.max(p.touchedAt, p.pointerLeftAt ?? p.touchedAt) >= end) {
          this.close('auto');
        } else if (t - p.touchedAt > this.settings.autoClose) this.close('auto');
        return;
      }
      this.maybeAppear();
    }
    maybeAppear() {
      const s = this.state;
      if (s.welcomeOpen) return;
      const next = this.nextAppearance();
      if (!next || next.at > s.now) return;
      if (this.holding()) {
        if (!s.heldBack) this.log(`Appearance held back: ${SUPPRESSIONS[s.suppression]}`, 'held');
        s.heldBack = true;
        return;
      }
      const queue = this.pickCards(s.now);
      if (queue.length) this.open('appearance', queue);
    }
    setSpeed(speed) {
      this.state.speed = speed;
      this.state.paused = false;
      this.emit();
    }
    togglePause() {
      this.state.paused = !this.state.paused;
      this.emit();
    }
    skipToNextAppearance() {
      const next = this.nextAppearance();
      if (!next) return;
      // As maybeAppear, which brings none while the Welcome page is open.
      if (this.state.welcomeOpen) {
        this.toast('Held back: the Welcome page is open');
        return;
      }
      if (next.heldBack) {
        this.toast(`Held back: ${SUPPRESSIONS[this.state.suppression]}`);
        return;
      }
      this.advanceTo(Math.max(this.state.now, next.at));
      this.emit();
    }
    /** Starts or ends what holds Ficha back: 'meeting', 'video', 'fullScreen', or null. */
    setSuppression(kind) {
      const s = this.state;
      if (s.suppression === kind) return;
      const was = s.suppression;
      s.suppression = kind;
      if (was && !kind) {
        s.suppressionEndedAt = s.now;
        const wait = Math.round(this.settings.waitAfterSuppression / MINUTE);
        if (s.heldBack) this.log(`Over: the appearance waits ${wait} minute${wait === 1 ? '' : 's'}`, 'held');
        s.heldBack = false;
      }
      if (kind) this.log(SUPPRESSIONS[kind][0].toUpperCase() + SUPPRESSIONS[kind].slice(1), 'held');
      this.emit();
    }
    setMeeting(on) {
      this.setSuppression(on ? 'meeting' : null);
    }

    /**
     * ⌘+, ⌘− and ⌘0, from any of Ficha's windows, or a percent from Settings' Size: the app's one size, from
     * 80% to 200% by tens, 100% at first (CardSize, ADR 0056, #661). `key` is '+', '-', '0' or a percent; at a
     * limit, or with a percent that isn't one of CardSize's steps, nothing changes.
     */
    setSize(key) {
      const p = this.state.size;
      if (typeof key === 'number' && (key % 10 !== 0 || key < 80 || key > 200)) return;
      this.state.size = typeof key === 'number' ? key
        : key === '0' ? 100 : key === '-' ? Math.max(80, p - 10) : Math.min(200, p + 10);
      this.emit();
    }

    // Settings.
    /** Changes one of ReviewSettings' values, by its name in SETTINGS. */
    setSetting(key, value) {
      this.settings = { ...this.settings, [key]: value };
      this.changed();
      this.emit();
    }
    setRetention(retention) {
      this.scheduler = { ...this.scheduler, retention };
      this.log(`Desired retention ${Math.round(retention * 100)}%`, 'deck');
      this.changed();
      this.emit();
    }

    // The pace and the queue (ADR 0034).
    setPace(pace) {
      if (this.state.pace === pace) return;
      this.state.pace = pace;
      const p = paceOf(pace);
      this.log(`Pace: ${p.name}, ${p.perDay} new a day`, 'deck');
      this.changed();
      this.emit();
    }
    /** Adds a deck at the end of the queue, or first when asked, as `putFirst` puts it. */
    addDeck(id, { first = false } = {}) {
      const d = this.deck(id);
      const s = this.state;
      d.added = true;
      d.setAside = false;
      d.addedAt = d.addedAt ?? s.now;
      for (const c of this.deckCards(id)) c.createdAt = c.createdAt ?? s.now;
      s.queue = [...s.queue.filter((x) => x !== id), id];
      if (first) this.moveFirst(id);
      this.log(`Added ${d.name}, ${first ? 'first' : 'last'} in the queue`, 'deck');
      this.changed();
      this.emit();
    }
    /** A deck of the user's own, with no cards yet, as New Deck… makes it; returns its id. */
    newDeck(name = 'New Deck') {
      const s = this.state;
      const id = `own-${s.decks.length}`;
      s.decks.push({ id, name, emoji: '🗂️', ficha: false, added: false, addedAt: null, metAllAt: null, setAside: false });
      return id;
    }
    /**
     * A card the user adds in the card form, new, last in its deck, as the
     * app's Add puts it (#538): with no tags, which the form no longer has.
     */
    addCard(deckId, { front, back, source = null, bothWays = false }) {
      const s = this.state;
      const order = s.cards.filter((c) => c.deckId === deckId).length;
      s.cards = [
        ...s.cards,
        { id: `${deckId}-${order}`, deckId, order, front, back, frontHTML: null, backHTML: null, picture: false, source,
          bothWays, tags: [], state: 'new', step: 0, mem: null, due: null, last: null, createdAt: s.now, editedAt: null,
          reviewLog: [] },
      ];
      this.log(`Added “${front}” to ${this.deck(deckId).name}`, 'deck');
      this.changed();
      this.emit();
    }
    /**
     * A card's new front and back, from Edit's card form, as the app's
     * Save keeps them, its progress kept and its edit time now.
     */
    editCard(id, { front, back }) {
      const card = this.card(id);
      Object.assign(card, { front, back, frontHTML: null, backHTML: null, editedAt: this.state.now });
      this.log(`Edited “${front}”`, 'deck');
      this.changed();
      this.emit();
    }
    /**
     * Puts a card in another deck too, as the Cards window's Add to Deck…
     * does (#622): it keeps its home and its progress, and lists in both. A
     * deck it's in already is left as is.
     */
    addToDeck(id, deckId) {
      const card = this.card(id);
      if (this.cardDecks(card).includes(deckId)) return;
      card.alsoIn = [...(card.alsoIn || []), deckId];
      this.log(`${card.front} is in ${this.deck(deckId).name} too`, 'deck');
      this.changed();
      this.emit();
    }
    /** Puts a deck first in the queue, as `moveFirst` moves it. */
    putFirst(id) {
      this.moveFirst(id);
      this.log(`${this.deck(id).name} goes first`, 'deck');
      this.changed();
      this.emit();
    }
    /**
     * Moves a deck to the first place in the queue held by a deck with
     * cards not met, not set aside, as FichaCore's
     * `places(putting:at:now:)` does: the decks it passes move down into
     * each other's places, and a deck met in full or set aside keeps its
     * own, so one ahead of them stays ahead of it. A deck not in the queue
     * yet comes in last before it moves, as `addDeck` puts it.
     */
    moveFirst(id) {
      const s = this.state;
      const queue = s.queue.includes(id) ? [...s.queue] : [...s.queue, id];
      const moves = (x) => x === id || (!this.deck(x).setAside && this.newLeft(x) > 0);
      const places = queue.flatMap((x, i) => (moves(x) ? [i] : []));
      const order = [id, ...places.map((i) => queue[i]).filter((x) => x !== id)];
      places.forEach((place, k) => {
        queue[place] = order[k];
      });
      s.queue = queue;
    }
    /**
     * Sets a deck aside, out of the queue, or brings it back to its place,
     * as FichaCore's queue does (provisional in ADR 0034).
     */
    setAside(id, aside = true) {
      const d = this.deck(id);
      d.setAside = aside;
      this.log(aside ? `${d.name} set aside` : `${d.name} back in the queue, at its place`, 'deck');
      this.changed();
      this.emit();
    }
    /**
     * Whether a new card can still come today: while active hours inside
     * today's Ficha day aren't over, as DeckQueue's newCardsLeftToday says.
     */
    canMeetToday(at = this.state.now) {
      return intoActiveHours(at, this.settings) < startOfDay(at, this.settings) + DAY;
    }
    /**
     * Each queued deck's finish date (ADR 0034): when the user will have met
     * all its cards, as a range of days, from the pace and the decks ahead
     * of it. `add` places a deck not yet added, or a list of them in their
     * order, as one of Ficha's folders' decks (#645), last or `first`, to
     * answer How fast?; `pace` tries another pace. Days without appearances
     * move the dates later, since they count from today's cards not met.
     */
    finishDates({ pace = this.state.pace, add = null, first = false } = {}) {
      let ids = this.queueDecks().map((d) => d.id);
      if (add) {
        const adding = [].concat(add);
        ids = ids.filter((x) => !adding.includes(x));
        if (first) ids.unshift(...adding);
        else ids.push(...adding);
      }
      const decks = ids.filter((id) => this.newLeft(id) > 0);
      const s = this.state;
      const used = s.introduced.day === dayKey(s.now, this.settings) ? s.introduced.count : 0;
      const today = this.canMeetToday() ? Math.max(0, this.perDay(pace) - used) : 0;
      const days = finishDays({ left: decks.map((id) => this.newLeft(id)), perDay: this.perDay(pace), today });
      const start = startOfDay(s.now, this.settings);
      const out = {};
      decks.forEach((id, i) => {
        out[id] = {
          ...days[i],
          left: this.newLeft(id),
          soonestAt: start + days[i].soonest * DAY,
          latestAt: start + days[i].latest * DAY,
          place: i,
        };
      });
      return out;
    }

    // The review panel.
    open(kind, queue) {
      const s = this.state;
      s.panel = {
        kind,
        queue,
        index: 0,
        flipped: false,
        mode: null,
        done: false,
        openedAt: s.now,
        touchedAt: s.now,
        undo: [],
        rated: 0,
        // The decks whose last new card this panel met: "You've met them all".
        metAll: [],
      };
      s.heldBack = false;
      this.log(kind === 'appearance' ? `Appearance, ${queue.length} card${queue.length > 1 ? 's' : ''}` : `Review now, ${queue.length} cards`, 'appear');
    }
    /**
     * Review now: the cards pickCards picks with no look-ahead, with `first`
     * first when it's among them, as ReviewSettings.reviewNowCards(startingWith:)
     * puts the card the Welcome page's Show Me a Card brings (#597).
     */
    reviewNow(first = null) {
      if (this.state.panel) return;
      const picked = this.pickCards(this.state.now, 0);
      const queue = first != null && picked.includes(first) ? [first, ...picked.filter((id) => id !== first)] : picked;
      if (queue.length) this.open('reviewNow', queue);
      else this.state.panel = { kind: 'empty', queue: [], index: 0, touchedAt: this.state.now, undo: [], openedAt: this.state.now, metAll: [] };
      this.emit();
    }
    /**
     * The cards See more would bring now, at the panel's end or in a review
     * now with no card, as Engine.seeMoreCards picks them: the cards due
     * that the panel didn't show, within the look-ahead for an appearance,
     * those waiting past the reviews a day too, in today's order; then, if
     * there's room, the started cards closest to being due, as reviews
     * ahead; up to an appearance's cards, and never a new card.
     */
    seeMoreCards() {
      const p = this.state.panel;
      if (!p || !(p.done || p.kind === 'empty')) return [];
      const shown = new Set(p.queue);
      const max = this.settings.cardsPerAppearance;
      const horizon = this.panelHorizon();
      const due = this.dueInTodaysOrder(horizon).filter((c) => !shown.has(c.id)).slice(0, max);
      const ahead = this.activeCards()
        .filter((c) => c.state !== 'new' && c.due > horizon && !shown.has(c.id))
        .sort((a, b) => a.due - b.due)
        .slice(0, max - due.length);
      return [...due, ...ahead].map((c) => c.id);
    }
    /**
     * Whether See more has cards to bring, as ReviewPanelState.canSeeMore:
     * the done panel then says "See more?" with See more, and otherwise
     * its title, when the next card comes (`nextCard`), with Done.
     */
    canSeeMore() {
      return this.seeMoreCards().length > 0;
    }
    /** See more: brings `seeMoreCards` into the panel. */
    seeMore() {
      const p = this.state.panel;
      const more = this.seeMoreCards();
      if (!more.length) return;
      if (p.kind === 'empty') {
        this.open('reviewNow', more);
      } else {
        p.queue.push(...more);
        p.done = false;
        p.flipped = false;
        this.touch();
      }
      this.emit();
    }
    touch() {
      if (this.state.panel) this.state.panel.touchedAt = this.state.now;
    }
    /**
     * How long the panel's end waits before it closes on its own, as the
     * app's ReviewPanelState.endClosesAfter: 5 seconds when it says only its
     * title, 10 when it says more, See more? or You've met them all; null
     * while a card shows, and in a review now with nothing to bring.
     */
    endClosesAfter() {
      const p = this.state.panel;
      if (!p || !p.done) return null;
      return this.canSeeMore() || p.metAll.length ? 10 * SECOND : 5 * SECOND;
    }
    /** The pointer going over the panel, or leaving it, which counts its end again. */
    pointerOver(isOver) {
      const p = this.state.panel;
      if (!p) return;
      p.pointerOver = isOver;
      if (!isOver) p.pointerLeftAt = this.state.now;
    }
    currentCard() {
      const p = this.state.panel;
      return p && !p.done && p.queue[p.index] ? this.card(p.queue[p.index]) : null;
    }
    flip() {
      const p = this.state.panel;
      if (!p || p.done || p.flipped) return;
      p.flipped = true;
      this.touch();
      this.emit();
    }
    advance() {
      const p = this.state.panel;
      p.index++;
      p.flipped = false;
      p.mode = null;
      if (p.index >= p.queue.length) {
        p.done = true;
        // Read once, as the app's ReviewPanelState reads it at its end, as
        // if the panel closed now, as it's about to (#601).
        p.nextCard = this.nextCard({ closingAt: this.state.now });
      }
    }
    /** Records Anki's rating g, 1 to 4, whichever button or key gave it. */
    rate(g) {
      const p = this.state.panel;
      const card = this.currentCard();
      if (!card || !p.flipped) return;
      const now = this.state.now;
      const wasNew = card.state === 'new';
      p.undo.push({ index: p.index, card: { ...card } });
      if (wasNew) {
        const intro = this.state.introduced;
        intro.count++;
      }
      if (card.state === 'review') this.countReview(now);
      Object.assign(card, rate(card, g, now, this.scheduler));
      // A new array, so that undo's copy keeps the log as it was.
      card.reviewLog = [...(card.reviewLog || []), { t: now, g, wait: card.due - now }];
      const deck = this.deck(card.deckId);
      if (wasNew && this.newLeft(deck.id) === 0) {
        deck.metAllAt = now;
        p.metAll.push(deck.id);
        this.log(`You've met them all: ${deck.name}`, 'done');
      }
      p.rated++;
      this.changed();
      this.advance();
      this.touch();
      this.emit();
    }
    undo() {
      const p = this.state.panel;
      const last = p && p.undo.pop();
      if (!last) return;
      const card = this.card(last.card.id);
      if (card.state !== 'new' && last.card.state === 'new') {
        this.state.introduced.count--;
        this.deck(card.deckId).metAllAt = null;
        p.metAll = p.metAll.filter((id) => id !== card.deckId);
      }
      // The rating undone counted toward its day's reviews a day, when it's still today's.
      const rated = card.reviewLog && card.reviewLog[card.reviewLog.length - 1];
      if (last.card.state === 'review' && rated && dayKey(rated.t, this.settings) === this.state.reviewed.day) {
        this.state.reviewed.count = Math.max(0, this.state.reviewed.count - 1);
      }
      Object.assign(card, last.card);
      p.index = last.index;
      p.done = false;
      p.flipped = false;
      p.mode = null;
      p.rated--;
      this.changed();
      this.touch();
      this.emit();
    }
    /** Sets the card the panel shows aside, out of the reviews until it's put back, and moves on. */
    setCurrentCardAside() {
      const card = this.currentCard();
      if (!card) return;
      this.state.cardsSetAside = { ...this.state.cardsSetAside, [card.id]: this.state.now };
      this.toast('Set aside');
      this.changed();
      this.advance();
      this.touch();
      this.emit();
    }
    /**
     * Sets a card aside, as the Cards window's Set Aside does, or with
     * `aside` false puts it back, where it stood: its progress never moved.
     */
    setCardAside(id, aside = true) {
      const card = this.card(id);
      const { [id]: _, ...others } = this.state.cardsSetAside;
      this.state.cardsSetAside = aside ? { ...others, [id]: this.state.now } : others;
      this.log(aside ? `${card.front} set aside` : `${card.front} put back`, 'deck');
      this.changed();
      this.emit();
    }
    setMode(mode) {
      const p = this.state.panel;
      if (!p || p.done) return;
      p.mode = mode;
      this.touch();
      this.emit();
    }
    /**
     * Flags the panel's card with the user's note on what to fix: it leaves
     * the reviews and waits in its deck, with its flag and its note, until
     * it's fixed, and the panel goes on to the next card (#540).
     */
    flag(note) {
      const card = this.currentCard();
      if (!card) return;
      this.state.flagged[card.id] = { note, at: this.state.now };
      this.state.panel.mode = null;
      this.toast("Flagged. It waits in its deck until it's fixed.");
      this.changed();
      this.advance();
      this.touch();
      this.emit();
    }
    /**
     * Flags a card from outside the panel, as a mock that opens with one
     * flagged does.
     */
    flagCard(id, note) {
      this.state.flagged[id] = { note, at: this.state.now };
      this.changed();
    }
    close(how = 'byHand') {
      const s = this.state;
      const p = s.panel;
      if (!p) return;
      const left = p.done ? 0 : p.queue.length - p.index;
      if (p.kind !== 'empty') {
        const verb = p.done ? 'Finished' : how === 'auto' ? 'Auto-closed' : 'Snoozed';
        this.log(left ? `${verb}, ${left} card${left > 1 ? 's' : ''} still due` : `${verb}`, p.done ? 'done' : 'snooze');
        s.lastClosedAt = s.now;
      }
      s.panel = null;
      this.emit();
    }
    toast(text) {
      this.state.toast = { text, until: performance.now() + 2600 };
    }

    /**
     * Runs the made-up learner through every appearance until `end`, as a
     * fast-forward: for a mock that opens on decks already in use.
     */
    fastForward(end, seed = 7) {
      const random = seeded(seed);
      for (let i = 0; i < 2000; i++) {
        const next = this.nextAppearance();
        if (!next || next.at > end) break;
        this.advanceTo(next.at);
        const p = this.state.panel;
        if (!p) continue;
        while (!p.done) {
          const card = this.currentCard();
          p.flipped = true;
          this.rate(pretendRating(card, this.state.now, random));
        }
        this.state.now += 2 * MINUTE;
        this.close();
      }
      this.state.now = end;
      this.state.log = [];
      this.state.toast = null;
    }
  }

  /**
   * Statistics' four numbers (ADR 0058, #675), as FichaCore's
   * `Statistics.numbers` sums them, over `cards`' review logs, each card
   * once: the cards with an answer, every answer, the answers to a card
   * already met that weren't Forgot (g 1), out of all of those, a card's
   * first answer, "New to me", left out, and Ficha's days with an answer,
   * which start at the hour `s.dayStartsAtHour`. The toy's cards go one
   * way and come with no placement, so a card's first log entry is its
   * first review.
   */
  const statisticsNumbers = (cards, s = SETTINGS) => {
    const days = new Set();
    let cardsSeen = 0;
    let reviews = 0;
    let remembered = 0;
    let rememberedOf = 0;
    for (const card of cards) {
      const log = card.reviewLog || [];
      if (log.length) cardsSeen++;
      log.forEach((entry, i) => {
        reviews++;
        days.add(startOfDay(entry.t, s));
        if (i === 0) return;
        rememberedOf++;
        if (entry.g !== 1) remembered++;
      });
    }
    return { cardsSeen, reviews, remembered, rememberedOf, days: days.size,
      rememberedShare: rememberedOf ? remembered / rememberedOf : null };
  };

  /**
   * The tallest a side's picture shows in the review panel, as FichaCore's
   * `CardSize.imageHeight(panelTallest:restOfCard:pictures:)` works it out
   * (ADR 0057), in points at the app's size `size`, a percent: what the size
   * asks, a third of the panel's tallest, at most 280 points, times the size,
   * while the whole card fits; above 100%, when it doesn't, the room the rest
   * of the card leaves, shared by its pictures, in whole points, rounded
   * down, never under its height at 100%.
   */
  function pictureHeight(size, panelTallest, restOfCard, pictures) {
    const at100 = Math.min(Math.min(280, panelTallest / 3), panelTallest);
    const asked = Math.min((Math.min(280, panelTallest / 3) * size) / 100, panelTallest);
    if (size <= 100 || pictures < 1) return asked;
    const room = (panelTallest - restOfCard) / pictures;
    return Math.max(at100, room >= asked ? asked : Math.floor(room));
  }

  /** The local midnight of the calendar day Ficha's day `t` is in started on. */
  const calendarDayOf = (t, s = SETTINGS) => {
    const d = new Date(startOfDay(t, s));
    d.setHours(0, 0, 0, 0);
    return d.getTime();
  };

  /**
   * The answers on each Ficha's day (#682), as FichaCore's
   * `Statistics.reviewsByDay` counts them, over `cards`' review logs: one
   * `{ day, reviews }` for each calendar day from the local midnight
   * `firstDay` through `lastDay`, in order, a day with none too, a review
   * counting on the calendar day its Ficha's day started on, so 3:00 counts
   * for the day before from 4:00.
   */
  const reviewsByDay = (cards, firstDay, lastDay, s = SETTINGS) => {
    const on = new Map();
    for (const card of cards) {
      for (const entry of card.reviewLog || []) {
        const day = calendarDayOf(entry.t, s);
        on.set(day, (on.get(day) || 0) + 1);
      }
    }
    const days = [];
    for (const d = new Date(firstDay); d.getTime() <= lastDay; d.setDate(d.getDate() + 1)) {
      days.push({ day: d.getTime(), reviews: on.get(d.getTime()) || 0 });
    }
    return days;
  };

  /**
   * The calendar year of the Ficha's day `t` is in, as FichaCore's
   * `Statistics.year(ofFichasDayOf:calendar:dayStartsAtHour:)` says it: a
   * review at 2:00 on January 1 is in the year before, from 4:00 (#686).
   */
  const yearOfFichasDay = (t, s = SETTINGS) => new Date(calendarDayOf(t, s)).getFullYear();

  /**
   * The year of the first review of `cards`, by Ficha's days, as FichaCore's
   * `Statistics.firstYear` finds it, which the calendar goes back to and no
   * further; null while they have none (#686).
   */
  const firstYear = (cards, s = SETTINGS) => {
    const years = cards.flatMap((card) => (card.reviewLog || []).map((entry) => yearOfFichasDay(entry.t, s)));
    return years.length ? Math.min(...years) : null;
  };

  /**
   * Statistics' calendar of the year `year` (#682, #686), as FichaCore's
   * `Statistics.reviewCalendar(of:cards:year:now:calendar:dayStartsAtHour:)`
   * and `ReviewCalendar` work it out: `weeks`, a column a week, each seven
   * slots from `firstWeekday`, 1 for Sunday as Foundation counts, from the
   * week that holds January 1 to the one that holds December 31, 53 or 54,
   * a day of another year null; `monthStarts`, the columns a month's name
   * goes over, each with its first day, by column: the first, and each
   * whose first day's month isn't the one before's; `today`, today's
   * Ficha's day at `now`, after which a day `isToCome`; `days`, the year's
   * days in order; `level(day)`, 0, gray, with no answer, else 1 to 3,
   * three times its answers over the year's busiest day's, rounded up;
   * `firstRinged`, the day the arrow keys start from, today while the year
   * holds it, else its last; and `day(move, from)`, the day a move goes to,
   * as `ReviewCalendar.day(_:from:)`.
   */
  const reviewCalendar = (cards, year, now, s = SETTINGS, firstWeekday = 1) => {
    const today = calendarDayOf(now, s);
    const first = new Date(year, 0, 1).getTime();
    const days = reviewsByDay(cards, first, new Date(year, 11, 31).getTime(), s);
    const before = (new Date(first).getDay() + 1 - firstWeekday + 7) % 7;
    const slots = [...Array(before).fill(null), ...days];
    while (slots.length % 7) slots.push(null);
    const weeks = [];
    for (let i = 0; i < slots.length; i += 7) weeks.push(slots.slice(i, i + 7));
    const firstDays = weeks.map((w) => (w.find(Boolean) || {}).day);
    const monthStarts = {};
    firstDays.forEach((day, column) => {
      if (day == null) return;
      const prior = column > 0 ? firstDays[column - 1] : null;
      if (prior != null && new Date(prior).getMonth() === new Date(day).getMonth()) return;
      monthStarts[column] = day;
    });
    const busiest = Math.max(0, ...days.map((d) => d.reviews));
    const level = (day) => (day.reviews && busiest ? Math.min(3, Math.ceil((3 * day.reviews) / busiest)) : 0);
    const isToCome = (day) => day.day > today;
    const firstRinged = days.find((d) => d.day === today) || days[days.length - 1] || null;
    const firstWeek = weeks.length ? weeks[0].filter(Boolean).length : 0;
    const lastWeek = days.length - (weeks.length ? weeks[weeks.length - 1].filter(Boolean).length : 0);
    const day = (move, from) => {
      if (!days.length) return null;
      const index = from == null ? -1 : days.findIndex((d) => d.day === from);
      if (index < 0) return firstRinged;
      const last = days.length - 1;
      const target = {
        dayBefore: index - 1,
        dayAfter: index + 1,
        weekBefore: index >= firstWeek ? Math.max(index - 7, 0) : index - 7,
        weekAfter: index < lastWeek ? Math.min(index + 7, last) : index + 7,
      }[move];
      return days[target >= 0 && target <= last ? target : index];
    };
    return { year, weeks, monthStarts, today, days, level, isToCome, firstRinged, day };
  };

  /**
   * How many times the user forgot each of `cards` (#683), as FichaCore's
   * `Statistics.forgotCounts` counts it: its answers rated Forgot (g 1), but
   * its first, "New to me", which met it, so an answer on a learning step
   * counts; for the cards forgotten at least once, as `{ id, times,
   * lastForgotAt }`, the most first, a tie going to the card forgotten
   * last, then to the lower id. The toy's cards go one way, so a card's
   * first log entry is its way's first review.
   */
  const forgotCounts = (cards) =>
    cards
      .map((card) => {
        const forgot = (card.reviewLog || []).filter((entry, i) => i > 0 && entry.g === 1);
        return { id: card.id, times: forgot.length, lastForgotAt: Math.max(...forgot.map((entry) => entry.t)) };
      })
      .filter((count) => count.times > 0)
      .sort((a, b) => b.times - a.times || b.lastForgotAt - a.lastForgotAt || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));

  root.FichaEngine = {
    MINUTE,
    pictureHeight,
    HOUR,
    DAY,
    FSRS,
    SCHEDULER,
    NEW_INSTALL_RETENTION,
    SETTINGS,
    SUPPRESSIONS,
    PACES,
    finishDays,
    rate,
    preview,
    fuzz,
    formatInterval,
    intoActiveHours,
    inActiveHours,
    startOfDay,
    seeded,
    pretendRating,
    statisticsNumbers,
    reviewsByDay,
    reviewCalendar,
    firstYear,
    yearOfFichasDay,
    forgotCounts,
    ToyFicha,
  };
})(typeof window !== 'undefined' ? window : globalThis);
