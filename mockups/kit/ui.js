/*
 * Ficha mock kit: React components, written with htm so no build step runs.
 *
 * Each component is named after its SwiftUI counterpart in the repo, so a
 * mock that's settled translates screen by screen, as mockups/README.md's
 * "From the mock to SwiftUI" maps them. The scenery (Stage, MenuBar, Window, DocumentWindow, CallWindow) and
 * MockControls belong to the mock only.
 *
 * Needs React 18, ReactDOM 18, htm, then engine.js, loaded before it.
 */
(function (root) {
  'use strict';

  const { useState, useEffect, useLayoutEffect, useRef, useContext, useSyncExternalStore, createContext } = React;
  // htm returns an array for a template with several roots; a Fragment
  // holds them instead, so React doesn't ask for keys.
  const bound = htm.bind(React.createElement);
  const html = (...args) => {
    const out = bound(...args);
    return Array.isArray(out) ? React.createElement(React.Fragment, null, ...out) : out;
  };
  const E = root.FichaEngine;

  // ---------------------------------------------------------------------
  // Time, as the Mac shows it: English, with the viewer's 12 or 24 hours.
  // ---------------------------------------------------------------------
  const hourCycle = new Intl.DateTimeFormat(undefined, { hour: 'numeric' }).resolvedOptions().hourCycle;
  const h12 = hourCycle === 'h12' || hourCycle === 'h11';
  const fmt = (opts) => new Intl.DateTimeFormat('en-US', { hour12: h12, ...opts });
  const clockFmt = fmt({ weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });
  const timeFmt = fmt({ hour: 'numeric', minute: '2-digit' });
  const dayFmt = fmt({ weekday: 'short', month: 'short', day: 'numeric' });
  const dayYearFmt = fmt({ weekday: 'short', month: 'short', day: 'numeric', year: 'numeric' });
  const monthDayFmt = fmt({ month: 'short', day: 'numeric' });
  const formatClock = (t) => clockFmt.format(t).replace(/,/g, '').replace(/ at /, '  ');
  const formatTime = (t) => timeFmt.format(t);
  /** "Tue, Dec 15", or with its year, "Fri, Jan 21, 2028". */
  const formatDay = (t, withYear = false) => (withYear ? dayYearFmt : dayFmt).format(t);
  /** Whether two times fall on one calendar day, from midnight, as a clock time's day is named, not Ficha's day. */
  const sameCalendarDay = (a, b) => new Date(a).toDateString() === new Date(b).toDateString();
  /** "Nov 23", "Nov 23 – 25" or "Nov 29 – Dec 2". */
  function formatDayRange(a, b) {
    if (E.startOfDay(a) === E.startOfDay(b)) return monthDayFmt.format(a);
    const da = new Date(a);
    const db = new Date(b);
    if (da.getMonth() === db.getMonth()) return `${monthDayFmt.format(a)} – ${db.getDate()}`;
    return `${monthDayFmt.format(a)} – ${monthDayFmt.format(b)}`;
  }
  /** "in 12 min", "in 2 h 5 min", "tomorrow at 9:00". */
  function formatWait(ms, at) {
    const min = Math.round(ms / E.MINUTE);
    if (min <= 0) return 'now';
    if (min < 60) return `in ${min} min`;
    if (!sameCalendarDay(at, at - ms)) return `${formatDay(at)}, ${formatTime(at)}`;
    const h = Math.floor(min / 60);
    return `in ${h} h${min % 60 ? ` ${min % 60} min` : ''}`;
  }
  const monthFmt = fmt({ month: 'long' });
  const weekdayFmt = fmt({ weekday: 'long' });
  /** A day's third of its month, as a finish date says it: "early December", "mid-December". */
  function third(t) {
    const day = new Date(t).getDate();
    const part = day <= 10 ? 'early' : day <= 20 ? 'mid' : 'late';
    return { part, month: monthFmt.format(t), say: (month) => (part === 'mid' ? `mid-${month}` : `${part} ${month}`) };
  }
  /**
   * A finish date as a range (ADR 0034), between the day it comes if every
   * day has appearances and the day if five days in seven do. Within the week
   * it names both ends, "Wednesday or Thursday", "Wednesday to Saturday", or
   * one day when they meet; then "mid-December", "early to mid-December" or
   * "late November to early December".
   */
  function formatFinish(soonest, latest, now) {
    const daysTo = (t) => Math.round((E.startOfDay(t) - E.startOfDay(now)) / E.DAY);
    const day = (t) => (daysTo(t) <= 0 ? 'today' : daysTo(t) === 1 ? 'tomorrow' : weekdayFmt.format(t));
    const from = daysTo(soonest);
    const to = daysTo(latest);
    if (to < 7) return to <= from ? day(latest) : `${day(soonest)} ${to - from === 1 ? 'or' : 'to'} ${day(latest)}`;
    const a = third(soonest);
    const b = third(latest);
    if (a.month === b.month) return a.part === b.part ? a.say(a.month) : `${a.part} to ${b.say(b.month)}`;
    return `${a.say(a.month)} to ${b.say(b.month)}`;
  }
  /** "all met by mid-December", "all met today", "all met today or tomorrow". */
  const metBy = (f, now) => {
    const when = formatFinish(f.soonestAt, f.latestAt, now);
    return /^today\b/.test(when) ? `all met ${when}` : `all met by ${when}`;
  };

  // ---------------------------------------------------------------------
  // The store and the clock.
  // ---------------------------------------------------------------------
  function useStore(app) {
    return useSyncExternalStore(
      (fn) => app.subscribe(fn),
      () => app.getState(),
    );
  }
  /** Runs the toy clock in real time; the app's speed multiplies it. */
  function useClock(app, everyMs = 100) {
    useEffect(() => {
      let last = performance.now();
      const id = setInterval(() => {
        const now = performance.now();
        app.tick(Math.min(now - last, 1000));
        last = now;
      }, everyMs);
      return () => clearInterval(id);
    }, [app]);
  }
  /** Keeps a value on screen a moment after it goes, so it can animate out. */
  function usePresence(value, ms = 160) {
    const [shown, setShown] = useState(value);
    const [leaving, setLeaving] = useState(false);
    useEffect(() => {
      if (value) {
        setShown(value);
        setLeaving(false);
        return;
      }
      if (!shown) return;
      setLeaving(true);
      const id = setTimeout(() => {
        setShown(null);
        setLeaving(false);
      }, ms);
      return () => clearTimeout(id);
    }, [value]);
    return [value || shown, leaving && !value];
  }

  // ---------------------------------------------------------------------
  // Icons: outlines close to the SF Symbols the app uses, and Ficha's own menu-bar icon.
  // ---------------------------------------------------------------------
  const svg = (paths, size = 16, extra = {}) =>
    html`<svg width=${size} height=${size} viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.35"
      strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" ...${extra}>${paths}</svg>`;
  const Icon = {
    // MenuBarIcon, in App/Symbols.xcassets: Ficha's own menu-bar icon, a brain with a bolt, in line (ADR 0051),
    // in the menu bar, the widget's header and the Welcome page. The symbol's filled paths, in a 36-unit box,
    // take the text's color, as the symbol does.
    ficha: (s = 16) =>
      html`<svg width=${s} height=${s} viewBox="0 0 36 36" fill="currentColor" aria-hidden="true"><path d="M1.974 19.228C1.687 17.67 1.675 16.14 1.939 14.64C2.196 13.182 2.699 11.819 3.45 10.551C4.185 9.308 5.117 8.224 6.246 7.3C7.355 6.392 8.591 5.688 9.955 5.189C11.947 4.019 14.451 3.355 17.469 3.199C20.513 3.042 23.207 3.447 25.552 4.415C28.108 5.21 30.228 6.608 31.912 8.608C33.589 10.599 34.532 12.821 34.741 15.273C34.948 16.962 34.659 18.508 33.874 19.91C33.098 21.295 31.968 22.313 30.482 22.965C30.044 23.221 29.55 23.44 29 23.622C28.674 23.731 28.199 23.862 27.576 24.015C26.958 24.167 26.514 24.293 26.244 24.391C25.901 24.516 25.61 24.664 25.371 24.834C24.89 25.521 24.242 26.096 23.428 26.559C22.623 27.017 21.708 27.337 20.682 27.519C18.587 27.89 16.521 27.671 14.484 26.861C13.244 26.449 12.34 26.185 11.769 26.071C11.041 25.926 10.406 25.907 9.863 26.016C8.796 26.229 7.779 26.19 6.812 25.9C5.899 25.625 5.083 25.143 4.364 24.452C3.691 23.806 3.147 23.02 2.731 22.094C2.333 21.206 2.08 20.251 1.974 19.228ZM4.018 18.889L4.026 18.933L4.031 18.977C4.199 20.661 4.789 21.988 5.799 22.958C6.809 23.928 8.028 24.27 9.457 23.984C10.271 23.821 11.177 23.84 12.176 24.04C12.612 24.127 13.196 24.283 13.928 24.507L16.158 18.71L12.028 18.71C11.913 18.71 11.81 18.676 11.718 18.607C11.603 18.521 11.536 18.408 11.515 18.266C11.495 18.125 11.527 17.997 11.613 17.882L20.345 6.19C20.449 6.051 20.587 5.982 20.76 5.982L23.276 5.982C23.359 5.982 23.437 6.001 23.511 6.039C23.639 6.103 23.725 6.204 23.769 6.34C23.813 6.476 23.802 6.608 23.737 6.735L20.274 13.53L24.608 13.53C24.741 13.53 24.856 13.574 24.955 13.663C25.061 13.759 25.118 13.878 25.125 14.021C25.133 14.164 25.089 14.288 24.993 14.395L15.44 25.009C17.05 25.613 18.677 25.769 20.32 25.478C21.954 25.189 23.093 24.546 23.738 23.549L23.83 23.408L23.961 23.303C24.397 22.954 24.922 22.668 25.535 22.444C25.875 22.32 26.39 22.173 27.08 22.003C28.185 21.731 28.984 21.447 29.477 21.152L29.537 21.115L29.602 21.088C30.688 20.622 31.509 19.892 32.066 18.898C32.633 17.886 32.838 16.756 32.682 15.508L32.679 15.487L32.678 15.466C32.509 13.444 31.726 11.603 30.328 9.942C28.895 8.241 27.084 7.054 24.895 6.38L24.848 6.366L24.802 6.346C22.735 5.485 20.327 5.126 17.576 5.268C14.857 5.409 12.643 5.992 10.933 7.018L10.845 7.071L10.748 7.106C9.571 7.526 8.508 8.125 7.559 8.903C6.619 9.672 5.844 10.574 5.233 11.606C3.927 13.813 3.522 16.241 4.018 18.889ZM14.059 28.03C14.41 28.168 14.761 28.291 15.113 28.397C15.093 28.625 15.066 28.851 15.032 29.076C14.935 29.722 14.777 30.386 14.559 31.068L15.724 31.068C15.758 30.434 15.855 29.758 16.015 29.04C16.041 28.923 16.071 28.795 16.106 28.656C16.793 28.805 17.483 28.895 18.176 28.926C18.12 29.139 18.074 29.327 18.037 29.49C17.825 30.447 17.745 31.294 17.797 32.03C17.799 32.055 17.8 32.079 17.8 32.104C17.8 32.39 17.699 32.634 17.497 32.837C17.294 33.039 17.05 33.14 16.764 33.14L13.064 33.14C12.922 33.14 12.786 33.112 12.656 33.056C12.393 32.944 12.208 32.754 12.102 32.489C11.996 32.223 11.999 31.959 12.112 31.696C12.391 31.044 12.61 30.415 12.768 29.81C11.628 30.451 10.296 30.772 8.772 30.772C7.099 30.772 5.657 30.385 4.447 29.612C3.832 29.219 3.349 28.758 2.999 28.229C2.605 27.634 2.408 27.002 2.408 26.332C2.408 25.745 2.559 25.187 2.861 24.658C3.063 24.901 3.276 25.132 3.503 25.349C3.817 25.65 4.146 25.919 4.492 26.155C4.484 26.213 4.48 26.272 4.48 26.332C4.48 26.894 4.841 27.405 5.562 27.866C6.433 28.422 7.503 28.7 8.772 28.7C10.041 28.7 11.111 28.422 11.982 27.866C12.156 27.754 12.31 27.64 12.442 27.523C12.884 27.65 13.423 27.819 14.059 28.03Z" /></svg>`,
    undo: (s) => svg(html`<path d="M6 3.8 3 6.8l3 3" /><path d="M3 6.8h7a3.3 3.3 0 0 1 0 6.6H8.2" />`, s),
    flag: (s) => svg(html`<path d="M3.8 14.2V2.4" /><path d="M3.8 2.8h8.6l-2 3 2 3H3.8" />`, s),
    // eye.slash: Set Aside, and a card set aside, as the app marks it.
    setAside: (s) =>
      svg(html`<path d="M1.8 8S4 3.6 8 3.6 14.2 8 14.2 8 12 12.4 8 12.4 1.8 8 1.8 8z" /><circle cx="8" cy="8" r="2" /><path d="m2.6 2.6 10.8 10.8" />`, s),
    close: (s) => svg(html`<path d="m4 4 8 8M12 4l-8 8" />`, s),
    // plus: the Cards window's New Deck… button, at the sidebar's foot (#606).
    plus: (s) => svg(html`<path d="M8 3v10M3 8h10" />`, s),
    // folder: a folder's row in the Cards window's sidebar (ADR 0052).
    folder: (s) => svg(html`<path d="M1.8 4.2a1 1 0 0 1 1-1h3.3l1.4 1.5h5.7a1 1 0 0 1 1 1v6.6a1 1 0 0 1-1 1H2.8a1 1 0 0 1-1-1z" />`, s),
    // folder.badge.plus: the sidebar's New Folder… button, beside New Deck… (ADR 0052).
    folderPlus: (s) =>
      svg(html`<path d="M7.4 12.3H2.8a1 1 0 0 1-1-1V4.2a1 1 0 0 1 1-1h3.3l1.4 1.5h5.7a1 1 0 0 1 1 1v2" /><path d="M12 9.4v4.4M9.8 11.6h4.4" />`, s),
    // square.and.arrow.down: the Cards window's Open Deck… row, at the sidebar's foot (#660).
    openDeck: (s) => svg(html`<path d="M5.4 6.4H3.6a1 1 0 0 0-1 1v5.2a1 1 0 0 0 1 1h8.8a1 1 0 0 0 1-1V7.4a1 1 0 0 0-1-1h-1.8" /><path d="M8 1.8v7.8M5.4 7.2 8 9.8l2.6-2.6" />`, s),
    // magnifyingglass: a search field's.
    search: (s) => svg(html`<circle cx="7" cy="7" r="4.4" /><path d="m10.3 10.3 3.4 3.4" />`, s),
    // ellipsis.circle: the review panel's ⋯ menu.
    more: (s) =>
      svg(html`<circle cx="8" cy="8" r="6.3" /><circle cx="5.2" cy="8" r=".8" fill="currentColor" stroke="none" />
        <circle cx="8" cy="8" r=".8" fill="currentColor" stroke="none" /><circle cx="10.8" cy="8" r=".8" fill="currentColor" stroke="none" />`, s),
    wifi: (s) =>
      svg(html`<path d="M2 6.2a8.6 8.6 0 0 1 12 0M4.1 8.4a5.6 5.6 0 0 1 7.8 0M6.2 10.6a2.6 2.6 0 0 1 3.6 0" /><circle cx="8" cy="12.6" r=".6" fill="currentColor" stroke="none" />`, s),
    battery: () =>
      html`<svg width="25" height="12" viewBox="0 0 25 12" fill="none" aria-hidden="true">
        <rect x=".75" y=".75" width="21" height="10.5" rx="3" stroke="currentColor" strokeOpacity=".45" strokeWidth="1" />
        <rect x="2.4" y="2.4" width="14" height="7.2" rx="1.6" fill="currentColor" />
        <path d="M23.2 4.2v3.6" stroke="currentColor" strokeOpacity=".45" strokeWidth="1.4" strokeLinecap="round" /></svg>`,
    play: (s) => svg(html`<path d="M5 3.2v9.6L12.6 8z" fill="currentColor" />`, s),
    pause: (s) => svg(html`<path d="M5.2 3.4v9.2M10.8 3.4v9.2" strokeWidth="2.2" />`, s),
    skip: (s) => svg(html`<path d="M3.5 3.6v8.8L9.6 8z" fill="currentColor" /><path d="M12.4 3.6v8.8" strokeWidth="1.8" />`, s),
  };

  // ---------------------------------------------------------------------
  // Controls.
  // ---------------------------------------------------------------------
  /** KeyLabel: a button's title and the key that presses it. */
  const KeyLabel = ({ title, k }) => html`<span>${title}</span>${k != null && html`<span className="key">${k}</span>`}`;

  /** Button with .bordered, .borderedProminent when `prominent`, or yellow .borderedProminent when `yellow`. */
  function Button({ title, k, prominent, yellow, wide, disabled, pressed, onClick, children, ...rest }) {
    const cls = ['btn', prominent && 'prominent', yellow && 'yellow', wide && 'wide', pressed && 'pressed']
      .filter(Boolean)
      .join(' ');
    return html`<button type="button" className=${cls} disabled=${disabled} onClick=${onClick} ...${rest}>
      ${children || html`<${KeyLabel} title=${title} k=${k} />`}</button>`;
  }
  /** An icon-only, borderless button, with its key in the tooltip. */
  const IconButton = ({ icon, label, onClick, disabled }) =>
    html`<button type="button" className="icon-btn" title=${label} aria-label=${label} disabled=${disabled}
      onClick=${onClick}>${icon()}</button>`;
  const Capsule = ({ children, tint }) => html`<span className=${tint ? 'capsule tint' : 'capsule'}>${children}</span>`;
  const Divider = () => html`<hr className="divider" />`;
  /**
   * DisclosureGroup: its label after a triangle, ▸ closed and ▾ open, which a
   * click on either toggles, as Space does once Tab gives it the focus, with
   * what it holds under it while it's open. `open` and `onChange` keep it in
   * the page's state, as `isExpanded` does in the app.
   */
  const DisclosureGroup = ({ label, open, onChange, children }) =>
    html`<details className="disclosure" open=${open} onToggle=${(e) => onChange(e.currentTarget.open)}>
      <summary>${label}</summary><div className="disclosure-content">${children}</div></details>`;
  /** Picker with .pickerStyle(.segmented). */
  const Segmented = ({ options, value, onChange, label }) =>
    html`<div className="segmented" role="group" aria-label=${label}>
      ${options.map(
        (o) => html`<button type="button" key=${String(o.value)} aria-pressed=${o.value === value}
          onClick=${() => onChange(o.value)}>${o.label}</button>`,
      )}</div>`;

  // ---------------------------------------------------------------------
  // The fake Mac.
  // ---------------------------------------------------------------------
  const ScreenContext = createContext({ scale: 1, w: 1280, h: 800, menuBar: 24, notch: false });
  const useScreen = () => useContext(ScreenContext);

  /**
   * Macs' screens, at macOS's default "looks like" size. A MacBook with a
   * notch has a taller menu bar, 37 points, with the notch in its middle.
   */
  const SCREENS = [
    { id: 'fit', label: 'Fit the window' },
    { id: 'air13', label: 'MacBook Air 13″ · 1470×956', w: 1470, h: 956, notch: true },
    { id: 'pro14', label: 'MacBook Pro 14″ · 1512×982', w: 1512, h: 982, notch: true },
    { id: 'pro16', label: 'MacBook Pro 16″ · 1728×1117', w: 1728, h: 1117, notch: true },
    { id: 'small', label: 'Small, no notch · 1280×800', w: 1280, h: 800, notch: false },
    { id: 'studio', label: '27″ display · 2560×1440', w: 2560, h: 1440, notch: false },
  ];
  const DOCK = 66; // The Dock's height, its margin included.

  /**
   * The screen. "Fit the window" fills the page, 1:1 when it's big enough
   * and scaled down when it isn't (a phone). A Mac's size keeps that size,
   * centered, scaled down only when the page is smaller.
   */
  function Stage({ minWidth = 1024, minHeight = 660, wallpaper = 'sky', screen = 'fit', onScale, children }) {
    const ref = useRef(null);
    // Nothing renders until the stage is measured, so windows place
    // themselves on the real screen size.
    const [box, setBox] = useState(null);
    useLayoutEffect(() => {
      const el = ref.current;
      const measure = () => setBox({ w: el.clientWidth || 1280, h: el.clientHeight || 800 });
      measure();
      const ro = new ResizeObserver(measure);
      ro.observe(el);
      return () => ro.disconnect();
    }, []);
    const preset = SCREENS.find((x) => x.id === screen && x.w);
    // Tells the mock's bar how much a Mac's size is scaled down, if at all.
    const shown = box && preset ? Math.min(1, box.w / preset.w, box.h / preset.h) : 1;
    useEffect(() => onScale && onScale(shown), [shown]);
    if (!box) return html`<div className="stage" ref=${ref} />`;
    let scale, w, h;
    if (preset) {
      scale = Math.min(1, box.w / preset.w, box.h / preset.h);
      w = preset.w;
      h = preset.h;
    } else {
      scale = Math.min(1, box.w / minWidth, box.h / minHeight);
      w = box.w / scale;
      h = box.h / scale;
    }
    const dx = Math.max(0, (box.w - w * scale) / 2);
    const dy = Math.max(0, (box.h - h * scale) / 2);
    const notch = !!(preset && preset.notch);
    const value = { scale, w, h, notch, menuBar: notch ? 37 : 24, preset };
    return html`<div className=${preset ? 'stage letterbox' : 'stage'} ref=${ref}>
      <${ScreenContext.Provider} value=${value}>
        <div className="mac" data-wallpaper=${wallpaper}
          style=${{ width: w, height: h, transform: `translate(${dx}px, ${dy}px) scale(${scale})` }}>${children}</div>
      </${ScreenContext.Provider}>
    </div>`;
  }

  /** The menu bar: the app in front and its menus, status items, the clock. */
  function MenuBar({ appName, menus = [], now, status, autohide }) {
    const { menuBar, notch } = useScreen();
    const bar = html`<div className=${autohide ? 'menubar autohide' : 'menubar'} style=${{ height: menuBar }}>
      ${notch && html`<span className="notch" style=${{ height: menuBar }} />`}
      <span className="item app">${appName}</span>
      ${menus.map((m) => html`<span className="item" key=${m}>${m}</span>`)}
      <span className="spacer" />
      ${status}
      <span className="item">${Icon.wifi(15)}</span>
      <span className="item">${Icon.battery()}</span>
      <span className="item clock">${formatClock(now)}</span>
    </div>`;
    // Over a full-screen app, the menu bar shows when the pointer reaches the top.
    return autohide ? html`<div className="menubar-zone">${bar}</div>` : bar;
  }

  /** The Dock, with a dot under the apps that are open. */
  function Dock({ running = [] }) {
    const apps = [
      ['files', '🗂️', 'linear-gradient(#7cc4ff, #2f8cf0)'],
      ['web', '🧭', 'linear-gradient(#ffffff, #dfe6ee)'],
      ['mail', '✉️', 'linear-gradient(#6fb6ff, #1a74e8)'],
      ['writer', '📝', 'linear-gradient(#fff6d6, #f5d36b)'],
      ['call', '📹', 'linear-gradient(#5fd38a, #20a356)'],
      ['video', '🎬', 'linear-gradient(#3b3b45, #15151a)'],
      ['ficha', '🗃️', 'linear-gradient(#fdfdfd, #e6e1d6)'],
      ['settings', '⚙️', 'linear-gradient(#c9ccd3, #8e939c)'],
    ];
    return html`<div className="dock glass" aria-label="Dock">
      ${apps.map(
        ([id, glyph, bg]) => html`<span key=${id} className=${running.includes(id) ? 'tile running' : 'tile'}
          style=${{ background: bg }}>${glyph}</span>`,
      )}</div>`;
  }

  /** A menu under the menu bar; a click anywhere else closes it. */
  function Menu({ left, onDismiss, children }) {
    const { menuBar } = useScreen();
    useEffect(() => {
      // Esc closes the menu and nothing else.
      const onKey = (e) => e.key === 'Escape' && (e.stopPropagation(), onDismiss());
      window.addEventListener('keydown', onKey, true);
      return () => window.removeEventListener('keydown', onKey, true);
    }, [onDismiss]);
    return html`<div style=${{ position: 'absolute', inset: 0, zIndex: 55 }} onPointerDown=${onDismiss} />
      <div className="menu glass" role="menu" style=${{ left, top: menuBar + 3 }}>${children}</div>`;
  }
  const MenuRow = ({ title, shortcut, disabled, onClick }) =>
    html`<button type="button" role="menuitem" className="row" disabled=${disabled} onClick=${onClick}>
      <span className="title">${title}</span>${shortcut && html`<span className="shortcut">${shortcut}</span>`}</button>`;
  const MenuSeparator = () => html`<div className="sep" />`;
  const MenuNote = ({ children }) => html`<div className="note">${children}</div>`;

  /**
   * A window: drag it by its title bar, resize it from its lower right
   * corner, and the green button takes it to full screen when `onZoom` is
   * given. The front one is active. A `toolbar` sits in the title bar, at
   * its trailing end, as SwiftUI's `.toolbar` and a `.searchable` field
   * placed in it do in a window with a unified toolbar, and a `principal`
   * in its center, as a `ToolbarItem(placement: .principal)` does, such as
   * the Cards window's switch (#689). With `fitsContent`,
   * it takes its content's height, as a SwiftUI window whose view has
   * `.fixedSize()` does, up to the screen's foot, where its content scrolls;
   * `height` then only places it.
   *
   * `size`, a percent, is the app's size, given to Ficha's windows (ADR
   * 0056): the window grows with it from its center, never past the screen,
   * its height too unless `growsHeight` is false, and its content is drawn
   * at it, while its title bar and its toolbar's buttons keep their size,
   * as macOS draws them. The content grows through
   * CSS `zoom` on the window's body, not a CSS variable each size reads:
   * zoom grows every length the body lays out, text, rows, controls, gaps
   * and cards alike, as the app's fonts, spacing and rows follow its size,
   * and lays the content out again at it, so a grid fits fewer tiles to a
   * row and text wraps anew, where a variable would need every size of
   * every window to read it, and `transform: scale` would only magnify a
   * layout made at 100%.
   */
  function Window({
    id, title, x, y, width, height, minWidth = 320, minHeight = 200, resizable = true, resizesWidth = true, full = false,
    active = true, fitsContent = false, size = 100, growsHeight = true,
    centeredTitle, toolbar, principal, onClose, onZoom, onFocus, z = 10, children,
  }) {
    const { scale, w: sw, h: sh, menuBar, notch } = useScreen();
    const zoom = size / 100;
    const [frame, setFrame] = useState({ x, y, w: width, h: height });
    const drag = useRef(null);
    const begin = (mode) => (e) => {
      onFocus && onFocus(id);
      if (mode === 'move' && e.target.closest('.traffic, .toolbar-items, .toolbar-principal')) return;
      e.stopPropagation();
      drag.current = { mode, sx: e.clientX, sy: e.clientY, f: frame };
      e.currentTarget.setPointerCapture(e.pointerId);
    };
    const move = (e) => {
      const d = drag.current;
      if (!d) return;
      // The frame is kept at 100%, so a resize at another size divides what
      // the pointer moved by it, and the corner follows the pointer.
      const grows = d.mode === 'resize';
      const dx = (e.clientX - d.sx) / scale / (grows ? zoom : 1);
      const dy = (e.clientY - d.sy) / scale / (grows && growsHeight ? zoom : 1);
      if (d.mode === 'move') setFrame({ ...d.f, x: d.f.x + dx, y: Math.max(menuBar, d.f.y + dy) });
      else setFrame({ ...d.f, w: resizesWidth ? Math.max(minWidth, d.f.w + dx) : d.f.w, h: Math.max(minHeight, d.f.h + dy) });
    };
    const end = () => (drag.current = null);
    const top = notch ? menuBar : 0;
    const fits = fitsContent && !full;
    // The window at the app's size: grown from its center, within the screen
    // under the menu bar.
    const grownW = Math.min(Math.round(frame.w * zoom), sw);
    const grownH = Math.min(Math.round(frame.h * (growsHeight ? zoom : 1)), sh - menuBar);
    const left = Math.max(0, Math.min(Math.round(frame.x - (grownW - frame.w) / 2), sw - grownW));
    const atY = Math.max(menuBar, Math.min(Math.round(frame.y - (grownH - frame.h) / 2), sh - grownH));
    const style = full
      ? { left: 0, top, width: sw, height: sh - top, zIndex: 35 }
      : fits
        ? { left, top: atY, width: grownW, maxHeight: sh - atY - 8, zIndex: z }
        : { left, top: atY, width: grownW, height: grownH, zIndex: z };
    const cls = ['window', !active && 'inactive', full && 'full', fits && 'fits'].filter(Boolean).join(' ');
    return html`<section className=${cls} aria-label=${title} style=${style} onPointerDown=${() => onFocus && onFocus(id)}>
      <div className=${centeredTitle ? 'titlebar centered' : 'titlebar'} onPointerDown=${full ? undefined : begin('move')}
        onPointerMove=${move} onPointerUp=${end}>
        <div className="traffic">
          <span className="r" title="Close" onClick=${onClose} /><span className="y" />
          <span className=${onZoom ? 'g zoom' : 'g'} title=${onZoom ? (full ? 'Exit Full Screen' : 'Enter Full Screen') : undefined}
            onClick=${onZoom} />
        </div>
        <span className="title">${title}</span>
        ${principal && html`<div className="toolbar-principal">${principal}</div>`}
        ${toolbar && html`<div className="toolbar-items">${toolbar}</div>`}
      </div>
      <div className="body" style=${zoom === 1 ? undefined : { zoom }}>${children}</div>
      ${resizable && !full && html`<div className="grip" aria-hidden="true" onPointerDown=${begin('resize')}
        onPointerMove=${move} onPointerUp=${end} />`}
    </section>`;
  }

  /** Scenery: a document someone is writing, behind everything. */
  function DocumentWindow(props) {
    return html`<${Window} ...${props} centeredTitle=${true}>
      <div style=${{ position: 'absolute', inset: 0, background: 'var(--doc-paper)', color: 'var(--doc-ink)',
        padding: '28px 44px', fontFamily: 'var(--font-serif)', fontSize: 15, lineHeight: 1.6, overflow: 'hidden' }}>
        <h2 style=${{ font: '600 22px var(--font-serif)', margin: '0 0 14px' }}>Mendoza, cuatro días</h2>
        <p style=${{ margin: '0 0 12px' }}>Salimos el jueves temprano. La idea es dormir dos noches en Chacras y dos
          en el Valle de Uco, y dejar un día libre por si llueve, aunque en Mendoza casi nunca llueve.</p>
        <p style=${{ margin: '0 0 12px' }}>Para el viernes: subir hasta Potrerillos y, si el cielo está limpio, ver el
          Aconcagua desde el mirador. Llevar abrigo: a esa altura el viento corta.</p>
        <p style=${{ margin: 0 }}>Pendiente: reservar la bodega del sábado, comprar el repelente y averiguar si el
          camino a Las Cuevas está abierto<span style=${{ borderLeft: '2px solid var(--accent)', marginLeft: 1 }} /></p>
      </div>
    </${Window}>`;
  }

  /** Scenery: a video playing, while the mock watches one. */
  function VideoWindow(props) {
    return html`<${Window} ...${props}>
      <div className="video">
        <div className="frame"><span className="caption">Las nubes, episodio 3</span></div>
        <div className="bar"><span>12:41</span><span className="track"><i /></span><span>48:10</span></div>
      </div>
    </${Window}>`;
  }

  /** Scenery: a video call, while the mock is in a meeting. */
  function CallWindow({ onLeave, ...props }) {
    const people = [
      ['AL', '#5e8bd6'],
      ['MR', '#c77d4a'],
      ['JP', '#4fa37a'],
      ['You', '#8c6cc9'],
    ];
    return html`<${Window} ...${props} onClose=${onLeave}>
      <div style=${{ position: 'absolute', inset: 0, background: 'var(--call-bg)', padding: 10, display: 'grid',
        gridTemplateColumns: '1fr 1fr', gridTemplateRows: '1fr 1fr auto', gap: 8 }}>
        ${people.map(
          ([who, c]) => html`<div key=${who} style=${{ background: 'var(--call-tile)', borderRadius: 10, display: 'grid',
            placeItems: 'center', position: 'relative' }}>
            <span style=${{ width: 44, height: 44, borderRadius: '50%', background: c, color: '#fff', display: 'grid',
              placeItems: 'center', fontWeight: 600, fontSize: 13 }}>${who}</span>
            <span style=${{ position: 'absolute', left: 8, bottom: 6, fontSize: 10, color: 'var(--call-label)' }}>${who}</span>
          </div>`,
        )}
        <div style=${{ gridColumn: '1 / 3', display: 'flex', justifyContent: 'center', paddingTop: 2 }}>
          <button type="button" className="btn" style=${{ background: 'var(--red)', color: '#fff' }} onClick=${onLeave}>
            Leave</button>
        </div>
      </div>
    </${Window}>`;
  }

  // ---------------------------------------------------------------------
  // MenuContent: Ficha's menu in the menu bar (#541): while no card waits,
  // a line at its top on when the next card comes (ADR 0052, #601),
  // "Next card around 16:40", "That's all for today" or "That's all for
  // now", as NextCard.menuLine says; Review now, the deck in progress, the
  // queue's first deck with new cards left, with how many of its cards are
  // met, as its row in the Cards window counts them, none while no deck has
  // new cards left; then Cards…, Statistics…, which opens the Cards
  // window on Statistics, with All Decks chosen (#675, #689), Settings… and
  // Quit.
  // ---------------------------------------------------------------------
  function MenuContent({ app, onReviewNow, onCards, onStatistics, onSettings, dismiss }) {
    const due = app.dueCount();
    const next = app.menuLine(due);
    const current = app.currentDeck();
    const total = current ? app.deckCards(current.id).length : 0;
    const run = (fn) => () => {
      dismiss();
      fn && fn();
    };
    return html`
      ${next && html`<${MenuNote}>${next.around != null ? `Next card around ${formatTime(next.around)}`
        : next.allForNow ? "That's all for now" : "That's all for today"}</${MenuNote}><${MenuSeparator} />`}
      <${MenuRow} title=${due ? `Review now (${due} due)` : 'Review now'} onClick=${run(onReviewNow)} />
      <${MenuSeparator} />
      ${current && html`<${MenuNote}>${current.name} · ${total - app.newLeft(current.id)} of ${total}</${MenuNote}>`}
      <${MenuRow} title="Cards…" disabled=${!onCards} onClick=${run(onCards)} />
      <${MenuRow} title="Statistics…" disabled=${!onStatistics} onClick=${run(onStatistics)} />
      <${MenuRow} title="Settings…" shortcut="⌘ ," disabled=${!onSettings} onClick=${run(onSettings)} />
      <${MenuSeparator} />
      <${MenuRow} title="Quit" shortcut="⌘ Q" disabled=${true} />`;
  }

  // ---------------------------------------------------------------------
  // ReviewPanelView.
  // ---------------------------------------------------------------------
  /**
   * The panel's two faces. The new one, ADR 0039's, the app's since #517:
   * the card alone, and once it's flipped three buttons, Forgot for Again, a
   * yellow Kind of for Hard and Got it for Good, named New to me, Kind of and
   * Knew it on a new card's first flip; keys 1, 2 and 3 press them, Space
   * Got it too, and 4 rates nothing. 'today', the app's before #489, ADR
   * 0025's, kept as a variant: the deck and tags, the icons, and Anki's four
   * buttons with their intervals, on keys 1 to 4. Both store Anki's ratings.
   * `digit` is a button's rating key, where its label shows another.
   */
  const FACES = {
    new: [
      { g: 1, name: 'Forgot', first: 'New to me', key: '1' },
      { g: 2, name: 'Kind of', first: 'Kind of', key: '2', yellow: true },
      { g: 3, name: 'Got it', first: 'Knew it', key: 'space', digit: '3', prominent: true },
    ],
    today: [
      { g: 1, name: 'Again', key: '1' },
      { g: 2, name: 'Hard', key: '2' },
      { g: 3, name: 'Good', key: '3' },
      { g: 4, name: 'Easy', key: '4' },
    ],
  };
  const isTyping = (el) => el && (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT');

  /**
   * A card's image, such as a painting's in Pinturas. The mock's decks
   * carry no images, so it draws a stand-in where one goes; a page that
   * publishes a mock with the decks' pictures, small, sets `FichaPictures`
   * (each deck's id to its cards' image URLs, in the deck's order), and then
   * it draws the card's own. `className` sizes it where it goes, and
   * `maxHeight`, in points at 100%, where the review panel gives it one.
   */
  function CardPicture({ card, className = 'card-picture', maxHeight = null } = {}) {
    const src = card && root.FichaPictures && (root.FichaPictures[card.deckId] || [])[card.order];
    // The review panel gives the picture its tallest (ADR 0057); the stand-in
    // keeps its 4:3 shape within it.
    const fit = maxHeight == null ? undefined : { maxHeight: `${maxHeight}px`, maxWidth: `${(maxHeight * 4) / 3}px` };
    if (src) {
      const real = maxHeight == null ? undefined : { maxHeight: `${maxHeight}px` };
      return html`<img className=${`${className} real`} src=${src} style=${real} alt="The card's image" />`;
    }
    return html`<div className=${className} style=${fit} role="img" aria-label="The card's image">Image</div>`;
  }

  /**
   * "You've met them all", when this panel met a deck's last new card: the
   * next deck in the queue starts, or, with none left, one of Ficha's decks
   * is offered (#491, provisional).
   */
  function MetThemAll({ app, state, onOfferDeck }) {
    const ids = state.panel.metAll;
    const next = app.currentDeck();
    const offer = !next && state.decks.find((d) => d.ficha && !d.added);
    return html`<div className="met-all">
      ${ids.map((id) => {
        const d = app.deck(id);
        return html`<div key=${id} className="met-title">You've met them all: ${d.emoji} ${d.name}</div>`;
      })}
      ${next
        ? html`<div className="muted">Next in the queue: ${next.emoji} ${next.name}. Its first card comes with the next new one.</div>`
        : offer
          ? html`<div className="met-offer"><span className="muted">Nothing waits in the queue. Another of Ficha's decks?</span>
              <${Button} title=${`${offer.emoji} ${offer.name}…`} onClick=${() => onOfferDeck && onOfferDeck(offer.id)} /></div>`
          : html`<div className="muted">Nothing waits in the queue.</div>`}
    </div>`;
  }

  /**
   * The ⋯ menu in the panel's corner, as the app's (`moreMenu(of:)` in
   * `App/ReviewPanelView.swift`, with `ReviewPanelState`'s `cardActions` and
   * `menuOffersUndo`): Flag… and Set Aside, then Undo and Close. While a
   * note is being written, Close alone; once the cards are done, Undo and
   * Close. Its items show no keys, as the app's don't: M, E, ⌘Z and Esc work
   * with the menu closed.
   */
  function MoreMenu({ app, panel, onFlag, onClose }) {
    const item = (title, fn, disabled) => html`<button type="button" role="menuitem" className="row" disabled=${disabled}
      onClick=${() => (onClose(), fn())}><span className="title">${title}</span></button>`;
    const onACard = !panel.done && !panel.mode;
    return html`<div className="more-cover" onPointerDown=${onClose} />
      <div className="menu more-menu glass" role="menu">
        ${onACard && html`${item('Flag…', onFlag)}
          ${item('Set Aside', () => app.setCurrentCardAside())}
          <div className="sep" />`}
        ${!panel.mode && item('Undo', () => app.undo(), !panel.undo.length)}
        ${item('Close', () => app.close())}
      </div>`;
  }

  /**
   * The review panel, centered 40 points under the menu bar. ⌘+, ⌘− and ⌘0
   * change the card's size: its text grows, and the panel widens above 100%,
   * while its buttons keep their size. Above 100%, a card's picture gives
   * way to its text where the card wouldn't fit in two thirds of the
   * screen's free height (ADR 0057), and a card taller than that even so
   * scrolls, its buttons staying in view. `face` is
   * 'new' or 'today', as FACES has them.
   */
  function ReviewPanelView({ app, state, face = 'new', dock = true, onOfferDeck }) {
    const { w, h, menuBar } = useScreen();
    const [panel, leaving] = usePresence(state.panel);
    const [text, setText] = useState('');
    const [more, setMore] = useState(false);
    // The keys read whether the ⋯ menu is open, so Esc closes it first.
    const moreOpen = useRef(false);
    moreOpen.current = more;
    const field = useRef(null);
    // The card as the panel shows it once flipped, with its picture at no
    // height, hidden, which the panel measures to give the picture the room
    // its text leaves (ADR 0057), as the app's `measuredRest(of:_:isNew:isAhead:in:)`;
    // and its height, for the card it's of, at 100%.
    const restRef = useRef(null);
    const [rest, setRest] = useState(null);
    useLayoutEffect(() => {
      const copy = restRef.current;
      if (!copy) return;
      // With the panel's margins, 20 points above and below.
      const measured = { cardId: copy.dataset.card, height: copy.offsetHeight + 40 };
      if (!rest || rest.cardId !== measured.cardId || rest.height !== measured.height) setRest(measured);
    });
    const buttons = FACES[face] || FACES.new;
    // The keys read the face's buttons, which the bar above can change.
    const faceButtons = useRef(buttons);
    faceButtons.current = buttons;

    // The keys, as the real panel takes them while it has the keyboard.
    useEffect(() => {
      if (!state.panel) return;
      const onKey = (e) => {
        const p = app.state.panel;
        if (!p) return;
        const typing = isTyping(e.target);
        const handled = () => {
          e.preventDefault();
          e.stopPropagation();
        };
        if (typing) {
          if (e.key === 'Escape' && p.mode) {
            handled();
            app.setMode(null);
          }
          return;
        }
        if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'z') return handled(), app.undo();
        if ((e.metaKey || e.ctrlKey) && ['+', '=', '-', '0'].includes(e.key)) {
          return handled(), app.setSize(e.key === '=' ? '+' : e.key);
        }
        if (e.metaKey || e.ctrlKey || e.altKey) return;
        if (e.key === 'Escape' && moreOpen.current) return handled(), setMore(false);
        if (e.key === 'Escape') return handled(), p.mode ? app.setMode(null) : app.close();
        if (p.kind === 'empty' || p.done) {
          // Enter is the panel's See more where it shows one: at the end while See more has cards to
          // bring (#589), and in an empty review now once today's are done (#580); it closes otherwise.
          const offersSeeMore = p.done ? app.canSeeMore() : app.waitingForAnotherDay();
          if (e.key === 'Enter') handled(), offersSeeMore ? app.seeMore() : app.close();
          // Space presses Done at the end (ADR 0050).
          if (e.key === ' ' && p.done) handled(), app.close();
          return;
        }
        if (e.key === ' ') return handled(), p.flipped ? app.rate(3) : app.flip();
        // Each button's rating key records its rating: 1 to 3 in the new face,
        // where 4 rates nothing (ADR 0039), and 1 to 4 in 'today'.
        const rated = p.flipped && faceButtons.current.find((b) => (b.digit || b.key) === e.key);
        if (rated) return handled(), app.rate(rated.g);
        const k = e.key.toLowerCase();
        if (k === 'm') return handled(), setMore(false), setText(''), app.setMode('flag');
        if (k === 'e') return handled(), setMore(false), app.setCurrentCardAside();
      };
      window.addEventListener('keydown', onKey, true);
      return () => window.removeEventListener('keydown', onKey, true);
    }, [!!state.panel]);

    useEffect(() => {
      if (panel && panel.mode && field.current) field.current.focus();
    }, [panel && panel.mode]);
    useEffect(() => setMore(false), [panel && panel.index, !!panel]);

    if (!panel) return null;
    // The panel at the app's size (ADR 0056): 400 points wide at 100%, its
    // card, text, buttons and gaps grown with it through CSS `zoom`, as
    // Window's content is, never wider than the screen. Zoom grows the
    // panel's own left, top and limits too, so they're given at 100%.
    const zoom = state.size / 100;
    const width = Math.min(400, Math.floor((w - 32) / zoom));
    const maxHeight = Math.floor(((h - menuBar - (dock ? DOCK : 0)) * 2) / 3 / zoom);
    const style = {
      left: Math.round((w - width * zoom) / 2 / zoom),
      top: Math.round((menuBar + 40) / zoom),
      width,
      maxHeight,
      zoom,
    };
    const cls = `panel glass${leaving ? ' leaving' : ''}`;
    // The end waits while the pointer is over the panel (ADR 0050).
    const hover = { onMouseEnter: () => app.pointerOver(true), onMouseLeave: () => app.pointerOver(false) };
    const toast = state.toast && html`<div className="toast glass">${state.toast.text}</div>`;
    const close = html`<${IconButton} icon=${Icon.close} label="Close (esc)" onClick=${() => app.close()} />`;
    const undo = html`<${IconButton} icon=${Icon.undo} label="Undo (⌘Z)" disabled=${!panel.undo.length}
      onClick=${() => app.undo()} />`;
    const flag = () => (setText(''), app.setMode('flag'));
    const moreButton = html`<${IconButton} icon=${Icon.more} label="More" onClick=${() => setMore(!more)} />`;
    const moreMenu = more && html`<${MoreMenu} app=${app} panel=${panel} onFlag=${flag} onClose=${() => setMore(false)} />`;

    // Once today's reviews a day are all had and cards wait past them, the
    // panel says how many, with See more, as the app's ReviewPanelState's
    // waitingForAnotherDay (#580).
    const waiting = (panel.kind === 'empty' || panel.done) && app.waitingForAnotherDay();
    const seeMore = html`<div className="flip-row"><${Button} prominent title="See more" k="↩" onClick=${() => app.seeMore()} /></div>`;
    if (panel.kind === 'empty') {
      if (waiting) {
        return html`<div className=${cls} style=${style} role="dialog" aria-label="Review" ...${hover}>
          <div className="header"><div className="lead"><span className="done-title">Today's ${waiting.reviewsADay} ${waiting.reviewsADay === 1 ? 'is' : 'are'} done.</span>
            <div className="muted">${waiting.waiting} more ${waiting.waiting === 1 ? 'is' : 'are'} waiting.</div></div>
            <div className="icons">${close}</div></div>
          ${seeMore}${toast}</div>`;
      }
      return html`<div className=${cls} style=${style} role="dialog" aria-label="Review" ...${hover}>
        <div className="header"><div className="lead"><span className="done-title">No cards to review right now.</span></div>
          <div className="icons">${close}</div></div>${toast}</div>`;
    }
    // At the end, the panel offers See more while it has cards to bring, as
    // the app's `.done` state does where ReviewPanelState.canSeeMore holds
    // (#589), and Done otherwise. It says when the next card comes, as
    // ReviewPanelState.nextCard, read as the end showed (ADR 0052, #601):
    // as its title, or under what See more? says.
    if (panel.done) {
      const canSeeMore = app.canSeeMore();
      // Done on Space, and on Return too where See more isn't offered (ADR 0050).
      const done = html`<${Button} prominent=${!canSeeMore} title="Done" k=${canSeeMore ? 'space' : 'space ↩'} onClick=${() => app.close()} />`;
      const next = panel.nextCard;
      const nextTitle = !next ? null
        : next.around != null ? `Next card around ${formatTime(next.around)}.`
        : next.allForNow ? "That's all for now." : "That's all for today.";
      const moreTomorrow = next && next.tomorrow != null ? `More tomorrow, from ${formatTime(next.tomorrow)}.` : null;
      return html`<div className=${cls} style=${style} role="dialog" aria-label="Review" ...${hover}>
        <div className="header"><div className="lead">${canSeeMore
          ? html`<span className="done-title">See more?</span>
            <div className="muted">${waiting
              ? `That's today's ${waiting.reviewsADay}. ${waiting.waiting} more ${waiting.waiting === 1 ? 'is' : 'are'} waiting.`
              : 'You went through every card. More can come: the ones that didn\'t fit, then the closest to being due.'}</div>
            ${nextTitle && html`<div className="muted">${nextTitle}${moreTomorrow && html`<br />${moreTomorrow}`}</div>`}`
          : nextTitle
            ? html`<span className="done-title">${nextTitle}</span>${moreTomorrow && html`<div className="muted">${moreTomorrow}</div>`}`
            : html`<span className="done-title">You went through every card.</span>`}</div>
          <div className="icons">${face === 'new' ? moreButton : html`${undo}${close}`}</div></div>
        ${panel.metAll && panel.metAll.length ? html`<${MetThemAll} app=${app} state=${state} onOfferDeck=${onOfferDeck} />` : null}
        <div className="flip-row end-buttons">${done}${canSeeMore ? html`<${Button} prominent title="See more" k="↩" onClick=${() => app.seeMore()} />` : null}</div>
        ${moreMenu}${toast}</div>`;
    }

    const card = app.card(panel.queue[panel.index]);
    const deck = app.deck(card.deckId);
    const isNew = card.state === 'new';
    const writing = panel.mode;
    const submit = () => {
      app.flag(text.trim());
      setText('');
    };
    const icons = face === 'new'
      ? moreButton
      : html`${!writing && html`${undo}
            <${IconButton} icon=${Icon.flag} label="Flag… (m)" onClick=${flag} />
            <${IconButton} icon=${Icon.setAside} label="Set Aside (e)" onClick=${() => app.setCurrentCardAside()} />`}
          ${close}`;
    let controls;
    if (writing) {
      controls = html`<form className="writing controls" onSubmit=${(e) => (e.preventDefault(), text.trim() && submit())}>
        <textarea ref=${field} id="panel-writing" className="field" rows="2" value=${text}
          placeholder="What needs fixing?"
          onInput=${(e) => setText(e.target.value)}
          onKeyDown=${(e) => e.key === 'Enter' && !e.shiftKey && (e.preventDefault(), text.trim() && submit())} />
        <div className="actions">
          <${Button} title="Cancel" k="esc" onClick=${() => app.setMode(null)} />
          <${Button} prominent title="Flag" k="↩" disabled=${!text.trim()}
            onClick=${submit} />
        </div>
      </form>`;
    } else if (!panel.flipped) {
      controls = html`<div className="flip-row"><${Button} prominent title="Flip" k="space" onClick=${() => app.flip()} /></div>`;
    } else {
      controls = ratings();
    }
    // The answer buttons, as they show once the card is flipped, and in the
    // hidden copy the panel measures.
    function ratings() {
      if (face === 'new') {
        return html`<div className="ratings controls" style=${{ '--count': buttons.length }}>
          ${buttons.map((b) => html`<${Button} key=${b.g} wide prominent=${b.prominent} yellow=${b.yellow}
            title=${isNew ? b.first : b.name} k=${b.key} onClick=${() => app.rate(b.g)} />`)}
        </div>`;
      }
      const previews = E.preview(card, state.now, app.scheduler);
      return html`<div className="ratings controls" style=${{ '--count': buttons.length }}>
        ${buttons.map(
          (b) => html`<div className="rating" key=${b.g}>
            <span className="ivl">${E.formatInterval(previews[b.g].wait)}</span>
            <${Button} wide title=${b.name} k=${b.key} onClick=${() => app.rate(b.g)} />
          </div>`,
        )}</div>`;
    }
    // The picture's height, the same on the front and once flipped, from the
    // panel's tallest, the size and the rest of the card (ADR 0057), at 100%,
    // since the panel's zoom grows it.
    const pictureMax = card.picture
      ? E.pictureHeight(
          state.size,
          maxHeight * zoom,
          rest && rest.cardId === card.id ? rest.height * zoom : 0,
          1,
        ) / zoom
      : null;
    // The card's upper side: beside the icons, or, with a picture, under
    // them, so the picture centers in the panel's width, as the app has it (#642).
    const upperOf = (picture) => html`${card.picture && picture}
      ${card.front && html`<div className="upper">${card.front}</div>`}`;
    const upper = upperOf(html`<${CardPicture} card=${card} maxHeight=${pictureMax} />`);
    const header = (upperSide) => html`<div className="header">
        <div className="lead">
          ${face === 'today' && html`<div className="topline">
            <${Capsule}>${deck.emoji} ${deck.name}</${Capsule}>
            ${card.tags.map((t) => html`<${Capsule} key=${t}>${t}</${Capsule}>`)}
            ${isNew && html`<${Capsule} tint>New</${Capsule}>`}
          </div>`}
          ${!card.picture && upperSide}
        </div>
        <div className="icons">${icons}</div>
      </div>`;
    const lower = html`<div className="lower"><${Divider} /><div className="text">${card.back}</div></div>`;
    // The copy the panel measures: the flipped card, its picture keeping its
    // place with no height, the panel's margins included.
    const restUpper = upperOf(html`<div className="picture-place" />`);
    const restCopy = html`<div className="panel-rest" aria-hidden="true" ref=${restRef} data-card=${card.id}>
      ${header(restUpper)}
      ${card.picture && html`<div className="upper-side">${restUpper}</div>`}
      ${lower}
      ${ratings()}
    </div>`;
    return html`<div className=${cls} style=${style} role="dialog" aria-label="Review" ...${hover}
      onPointerDown=${() => app.touch()}>
      <div className="sides">
      ${header(upper)}
      ${card.picture && html`<div className="upper-side">${upper}</div>`}
      ${panel.flipped && lower}
      </div>
      ${controls}
      ${restCopy}
      ${moreMenu}${toast}
    </div>`;
  }

  /** A note on the desktop, under the menu bar, when no panel is open. */
  const DeskToast = ({ state }) =>
    state.toast && !state.panel ? html`<div className="desk-toast glass">${state.toast.text}</div>` : null;

  // ---------------------------------------------------------------------
  // MockControls: the bar under the fake Mac. Not part of Ficha.
  // ---------------------------------------------------------------------
  const SPEEDS = [
    { value: 1, label: 'Real time' },
    { value: 60, label: '1 min/s' },
    { value: 600, label: '10 min/s' },
    { value: 3600, label: '1 h/s' },
  ];
  function HudGroup({ label, children, grow }) {
    return html`<div className=${grow ? 'hud-group grow' : 'hud-group'}><span className="hud-label">${label}</span>
      <div className="hud-row">${children}</div></div>`;
  }
  function HudChoice({ options, value, onChange, label }) {
    return html`<div className="hud-choice" role="group" aria-label=${label}>
      ${options.map(
        (o) => html`<button type="button" key=${String(o.value)} aria-pressed=${o.value === value}
          onClick=${() => onChange(o.value)}>${o.label}</button>`,
      )}</div>`;
  }
  const BUSY = [
    { value: null, label: 'Free' },
    { value: 'meeting', label: 'Meeting' },
    { value: 'video', label: 'Video' },
    { value: 'fullScreen', label: 'Full-screen app' },
  ];
  const WALLPAPERS = [
    { value: 'sky', label: 'Sky' },
    { value: 'dunes', label: 'Dunes' },
    { value: 'forest', label: 'Forest' },
  ];
  function nextLine(app, state) {
    if (state.panel) return 'The panel is open';
    const next = app.nextAppearance();
    if (!next) return 'Nothing to bring yet';
    // The Welcome page holds every appearance back while it's open, due or not (engine.js, maybeAppear).
    if (state.welcomeOpen) return 'Held back: the Welcome page is open';
    if (next.heldBack && next.at <= state.now) return `Held back: ${E.SUPPRESSIONS[state.suppression]}`;
    return `Next appearance ${formatWait(next.at - state.now, next.at)}`;
  }
  const HudSelect = ({ id, label, value, options, onChange }) =>
    html`<select id=${id} className="hud-select" aria-label=${label} value=${value} onChange=${(e) => onChange(e.target.value)}>
      ${options.map((o) => html`<option key=${o.value} value=${o.value}>${o.label}</option>`)}</select>`;

  /** The browser's own full screen, for the whole page. */
  function useFullscreen(onRefused) {
    const [full, setFull] = useState(!!document.fullscreenElement);
    useEffect(() => {
      const on = () => setFull(!!document.fullscreenElement);
      document.addEventListener('fullscreenchange', on);
      return () => document.removeEventListener('fullscreenchange', on);
    }, []);
    const toggle = () => {
      if (document.fullscreenElement) return document.exitFullscreen();
      const el = document.documentElement;
      const request = el.requestFullscreen || el.webkitRequestFullscreen;
      if (!request) return onRefused();
      try {
        const done = request.call(el);
        if (done && done.catch) done.catch(onRefused);
      } catch (_) {
        onRefused();
      }
    };
    return [full, toggle];
  }

  function MockControls({ app, state, look, setLook, screen, setScreen, screenScale = 1, variants, about, onReset }) {
    const [open, setOpen] = useState(null);
    const [hidden, setHidden] = useState(false);
    const refused = () => {
      app.toast("The browser didn't allow full screen here. Open the mock in a tab of its own.");
      app.emit();
    };
    const [full, toggleFull] = useFullscreen(refused);
    // Full screen hides the bar, and leaving it brings the bar back.
    useEffect(() => setHidden(full), [full]);
    const toggle = (what) => setOpen(open === what ? null : what);
    if (hidden) {
      return html`<button type="button" className="hud-pill" title="Show the mock's bar" onClick=${() => setHidden(false)}>
        Mock ▴</button>`;
    }
    return html`<footer className="hud">
      ${open === 'log' &&
      html`<div className="hud-pop" role="log">
        <strong>What happened</strong>
        ${state.log.length
          ? html`<ol>${state.log.map(
              (l, i) => html`<li key=${i} data-kind=${l.kind}><time>${formatTime(l.t)}</time> ${l.text}</li>`,
            )}</ol>`
          : html`<p>Nothing yet. Speed the clock up, or skip to the next appearance.</p>`}
      </div>`}
      ${open === 'about' && html`<div className="hud-pop">${about}</div>`}
      <div className="hud-inner">
        <span className="hud-badge" title="Everything in this bar is the mock's, not Ficha's">Mock</span>
        <${HudGroup} label="Clock">
          <button type="button" className="hud-btn icon" aria-label=${state.paused ? 'Run the clock' : 'Pause the clock'}
            onClick=${() => app.togglePause()}>${state.paused ? Icon.play(14) : Icon.pause(14)}</button>
          <${HudChoice} label="Speed" options=${SPEEDS} value=${state.paused ? null : state.speed}
            onChange=${(v) => app.setSpeed(v)} />
        </${HudGroup}>
        <${HudGroup} label=${nextLine(app, state)} grow>
          <button type="button" className="hud-btn" onClick=${() => app.skipToNextAppearance()}
            disabled=${!!state.panel}>${Icon.skip(13)} Skip to it</button>
          <${HudChoice} label="What you're doing" options=${BUSY} value=${state.suppression}
            onChange=${(v) => app.setSuppression(v)} />
        </${HudGroup}>
        ${variants}
        <${HudGroup} label=${screenScale < 1 ? `Screen · shown at ${Math.round(screenScale * 100)}%` : 'Screen'}>
          <${HudSelect} id="mock-screen" label="Screen size" value=${screen} onChange=${setScreen}
            options=${SCREENS.map((x) => ({ value: x.id, label: x.label }))} />
          <button type="button" className="hud-btn" aria-pressed=${full} onClick=${toggleFull}>
            ${full ? 'Exit full screen' : 'Full screen'}</button>
        </${HudGroup}>
        <${HudGroup} label="Size">
          <div className="hud-choice">
            <button type="button" aria-label="Smaller (⌘−)" onClick=${() => app.setSize('-')}>−</button>
            <button type="button" aria-label="Normal size (⌘0)" title="⌘0" onClick=${() => app.setSize('0')}>
              ${state.size}%</button>
            <button type="button" aria-label="Larger (⌘+)" onClick=${() => app.setSize('+')}>+</button>
          </div>
        </${HudGroup}>
        <${HudGroup} label="Look">
          <${HudChoice} label="Appearance" value=${look.theme} onChange=${(theme) => setLook({ ...look, theme })}
            options=${[{ value: 'auto', label: 'Auto' }, { value: 'light', label: 'Light' }, { value: 'dark', label: 'Dark' }]} />
          <${HudSelect} id="mock-wallpaper" label="Wallpaper" value=${look.wallpaper} options=${WALLPAPERS}
            onChange=${(wallpaper) => setLook({ ...look, wallpaper })} />
        </${HudGroup}>
        <div className="hud-group end">
          <button type="button" className="hud-btn" aria-pressed=${open === 'log'} onClick=${() => toggle('log')}>
            Log ${state.log.length ? html`<span className="hud-count">${state.log.length}</span>` : null}</button>
          <button type="button" className="hud-btn" aria-pressed=${open === 'about'} onClick=${() => toggle('about')}>
            About</button>
          <button type="button" className="hud-btn" onClick=${onReset}>Reset</button>
          <button type="button" className="hud-btn" title="Hide this bar" onClick=${() => setHidden(true)}>Hide ▾</button>
        </div>
      </div>
    </footer>`;
  }

  /** Sets the page's light or dark, putting back the viewer's own on Auto. */
  function useTheme(theme) {
    const original = useRef(document.documentElement.getAttribute('data-theme'));
    useEffect(() => {
      const el = document.documentElement;
      if (theme === 'auto') {
        if (original.current) el.setAttribute('data-theme', original.current);
        else el.removeAttribute('data-theme');
      } else el.setAttribute('data-theme', theme);
    }, [theme]);
  }

  root.FichaUI = {
    html,
    CardPicture,
    Icon,
    useStore,
    useClock,
    usePresence,
    useScreen,
    useTheme,
    formatClock,
    formatTime,
    formatDay,
    sameCalendarDay,
    formatDayRange,
    formatWait,
    Button,
    IconButton,
    KeyLabel,
    Capsule,
    Divider,
    DisclosureGroup,
    Segmented,
    Stage,
    MenuBar,
    Menu,
    MenuRow,
    MenuSeparator,
    MenuNote,
    Window,
    Dock,
    DocumentWindow,
    VideoWindow,
    CallWindow,
    SCREENS,
    DOCK,
    MenuContent,
    ReviewPanelView,
    DeskToast,
    MockControls,
    HudGroup,
    HudChoice,
    FACES,
    formatFinish,
    metBy,
  };
})(window);
