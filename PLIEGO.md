# Pliego of Ficha

What the method's commands read about Ficha (`.claude/method/method.md`), approved by Lucas on 2026-11-23. Each item is ✓ decided, ◐ provisional (it holds until a debate changes it) or ○ open. An item points at the file that already holds its details, and that file is where they change. A quoted name, such as "A window's picture", is a section of `docs/development.md`.

## What it is

- ✓ A macOS menu-bar app, for anyone, Lucas first, that shows its user a tiny flashcard every so often and spaces each card with FSRS, as Anki does. The cards stay on the user's devices and in their own iCloud, and leave in a deck's file only when the user shares it (`README.md`, ADR 0017, ADR 0025, ADR 0044).
- ✓ It sells once on the App Store, the Mac and the iPhone together, after seven free days (ADR 0029, #160). Lucas's friend tries it first, through TestFlight, with no paywall; the paywall comes after it (#459), and switches off for the builds he gives her (ADR 0048, #359). The iPhone app is Ficha Dev with the sample cards for now (#97).
- ✓ For a few small things the user wants to remember, which come to them while they work; for volume, Anki, which Ficha names once, honestly. Anki inside: FSRS and the four ratings each review stores; its packages neither come in nor go out. A deck travels as a `.ficha` file of Ficha's own, with its emoji and its description, which any deck can have: a double-click or Open Deck… brings one in, Share Deck… sends one. Ficha outside: the card alone with three buttons, Forgot, Kind of and Got it; a pace with its finish date, new cards coming from one deck at a time, at 85%; Ficha's day, which starts at 4:00, as Anki's does, and active hours that may cross midnight, with a bar of Ficha's day under them in Settings; at most 20 reviews a day, or the number the user sets, so that coming back after a break looks like a normal day; a deck that says whether it's in the user's reviews, with Set Aside in sight, and when its next card comes; a card's review log in the panel's three answers, with no Easy, its latest entries first, in parts, and, provisional, one way at a time for a card whose log holds both; eight small decks of Ficha's own, in three folders, in Spanish for now, each picture card with a question under its picture and a back with formatting, seen whole before they're added, one deck at the Welcome page (provisional), which offers the folders first and then a folder's decks, or one deck or a whole folder from the Cards window, which lists them by folder too, or a deck of the user's own; a Welcome page that says welcome, what Ficha is and how it works, shows it working and what each answer does, and, after one of Ficha's decks, ends with its first card; one size for the whole Mac app, which ⌘+, ⌘− and ⌘0 change from any window, and Settings in which each setting says what it does, in a line under its name or in its section's footer, and shows it in a small animation that a click on its ⓘ opens; a card's picture giving way to its text in the review panel, so the card stays whole while it can as the size grows; folders that hold decks (provisional: one level), and a card that can be in several decks, with one progress; formatting as in Notes, the same on every Mac, which an agent writes in HTML, as Anki's fields hold it (provisional: a side keeps it beside its text); the panel's end and the menu saying when the next card comes, or that's all for today; a deck's cards shown as cards, with their front's picture, and folders and decks alone on the face, with no tags, card types, Capture or inbox; cards that come into a deck of the user's from a text file or pasted text, seen as cards before they come in; Statistics, inside the Cards window, for all of Ficha, a folder or one deck, with four numbers, a calendar of the year's days the user reviewed, which keeps no streak, the hardest cards and the list of every card, beside which the chosen card's place widens as the user drags its edge; one way into it in sight, the Statistics button in a deck's bar or a folder's, with no switch and no line in the menu, a Cards button in that place to go back, and the bar's name, which leads up a level, to the folder and to all of Ficha; the app's UI in English alone (ADR 0032 to ADR 0036, decided on 2026-11-24 in the artifact "Hacia dónde va Ficha"; ADR 0039, the three buttons, on 2026-11-26 in "Tres botones en el panel"; ADR 0040, the three decks, on 2026-11-26 in "Los mazos de Ficha: decisión"; ADR 0041, small decks shown as cards, on 2026-11-26 in "Ficha más simple: decisión"; ADR 0044, a deck's `.ficha` file, on 2026-11-27 in "Emoji y descripción: decisión"; ADR 0045, Ficha's day at 4:00 and active hours across midnight, on 2026-11-27 in "Decisión del horario nocturno"; ADR 0046, at most 20 reviews a day, on 2026-11-28 in "Volver después de una pausa: decisión"; ADR 0052, the friend's beta's big ideas, on 2026-12-01 in "Ideas de la beta: decisión"; ADR 0053, the small fixes of build 232's try, on 2026-12-04 in "Arreglos del 232: decisión"; ADR 0054, the second edition of Ficha's decks, on 2026-12-04 in "Mazos, segunda edición: decisión"; ADR 0055, the small fixes of build 239's try, on 2026-12-05 in "Arreglos del 239: decisión"; ADR 0056, the big improvements of that try, on 2026-12-05 in "Mejoras del 239: decisión"; ADR 0057, a card whole in the review panel as the size grows, on 2026-12-06 in "Tarjeta entera con ⌘+"; ADR 0058, cards from a text file and the Statistics window, on 2026-12-06 in "Importar y estadísticas: decisión"; ADR 0059, the review log's three answers and a deck's next card, on 2026-12-06 in "Mejoras tras probar Statistics: decisión"; ADR 0060, Statistics inside the Cards window, on 2026-12-07 in "Statistics dentro de Cards: decisión"; ADR 0061, the review log in parts and one way at a time, and the chosen card's place in Statistics, on 2026-12-07 in "Registro y panel de Statistics: decisión"; ADR 0062, the one way into Statistics, the bar's name leading up a level, and an ⓘ on each setting, on 2026-12-07, from "Entrar y salir de Statistics: decisión").

## Areas

✓ Each node is a label, named with its path and colored as its top area, and each issue carries exactly one.

- `Mac` (blue): the Mac app, and what its windows share: its size, one for the whole app, which ⌘+, ⌘− and ⌘0 change (ADR 0056).
  - `Mac › Review`: the review panel, with how tall it shows a card's picture (ADR 0057), appearances and what holds them back, Review now.
  - `Mac › Cards`: the Cards window: folders and decks, with their descriptions, and their cards, shown as cards, a card in several decks, Ficha's decks seen whole before they're added, and by folder, one deck or a whole folder (ADR 0054, ADR 0055), the card form, with its formatting bar, flagged cards in their decks, with their flags, and cards set aside, on their own or with their decks, a deck saying above its cards whether it's in the user's reviews (ADR 0055) and when its next card comes, and a card's review log, which names each review by the panel's answer (ADR 0059), shows in parts, its latest entries first, and, provisional, one way at a time for a card whose log holds both (ADR 0061); the window's Statistics view, and, in a deck's bar and a folder's, the button that turns between the window's two views, the three buttons' colors and the name that leads up a level, are Mac › Statistics' (ADR 0060, ADR 0062); New Deck… (ADR 0050), and How fast?, as a deck with cards comes in (ADR 0034, ADR 0055); a card's tags, type and source stay in the database, and show nowhere (#538, ADR 0050, ADR 0052).
    - `Mac › Cards › Import`: a deck's `.ficha` file, coming in and going out: Ficha's own decks, eight in three folders, with their cards and their photos (ADR 0054), Open Deck…, a double-click in Finder, and the file Share Deck… sends (ADR 0044); and Import Cards…, which brings a text file's cards, or pasted text's, into a deck of the user's, seen as cards before they come in (ADR 0058). Other zips and Anki's packages don't come in, and nothing goes out as text (provisional; ADR 0041, ADR 0058).
  - `Mac › Statistics`: Statistics, inside the Cards window: the ways in and out, the Statistics button in a deck's bar and a folder's, the one way in in sight, and the Cards button that takes its place in the Statistics view and leads back, with the colors of the bar's buttons, and, provisional, ⌘1 and ⌘2 and Statistics… among a deck's or a folder's actions; the bar's name, a path that leads up a level, to the folder and, in the Statistics view, to All Decks; what the sidebar lists and picks while the Statistics view shows, All Decks, with a bar of its own, a folder or a deck; four numbers, a calendar of a year's days the user reviewed, which keeps no streak, the hardest cards, and the list of every card, where a click shows the card as the window's Cards view does, with its actions, in a place the user widens by dragging its edge, and, provisional, a double click goes to it in its deck (ADR 0058, ADR 0060, ADR 0061, ADR 0062).
  - `Mac › Menu`: the menu bar item and its menu, with the deck in progress (#541) and when the next card comes (ADR 0052); the Welcome page, with its step on what each answer does (ADR 0056) and its Preview… of one of Ficha's decks (ADR 0053), which it offers by folder, the folders first and then a folder's decks, one deck to pick (provisional; ADR 0054, ADR 0055); and the app icons, Ficha's and Ficha Dev's, and Ficha's menu-bar icon, wherever it shows (ADR 0051).
  - `Mac › Settings`: the Settings window's tabs, Panel among them, and the rows each holds, each setting saying what it does, in a line under its name or in its section's footer (ADR 0056), and showing it in an animation that a click on its ⓘ opens, in a popover, five scenes with a script for each setting (ADR 0062), as FichaData's `SettingsTabs.swift` decides, how tall and how wide it shows them, as `SettingsHeight.swift` and `SettingsWidth.swift` decide, and Photo credits…, the list of the photos of Ficha's decks (ADR 0033, ADR 0041, ADR 0050, ADR 0056, ADR 0062).
  - `Mac › Widget`: the Next Card widget.
  - `Mac › CLI`: the `ficha` command.
- `iPhone` (amber): the iPhone app.
  - `iPhone › Review`: appearances as notifications, the Review tab.
  - `iPhone › Cards`: the Cards tab.
  - `iPhone › Settings`: Settings and the debug tools.
- `Core` (orange): what both apps share, in FichaKit (ADR 0019).
  - `Core › Scheduling`: FSRS, the learning steps, where a card stands, which cards show up and when, Ficha's day (ADR 0045), and the reviews a day (ADR 0046).
  - `Core › Cards`: what a card holds: its sides, images, sounds, formatting, both ways.
  - `Core › Data`: the database and its migrations, the engine, backups.
  - `Core › Sync`: sync through the user's iCloud.
- `Launch` (green): selling Ficha.
  - `Launch › App Store`: its page, name, pictures, keywords and positioning.
  - `Launch › Price`: the free days and the payment (ADR 0029).
  - `Launch › Beta`: TestFlight's testers.
  - `Launch › Research`: the market research (`docs/research/`).
- `Environment` (pink): how agents build Ficha.
  - `Environment › Method`: the skills, this pliego, `CLAUDE.md`, the documents agents read, the method's page kit and its map, and `mockups/`, the web mocks and the Lab.
  - `Environment › Guards`: CI, the `Makefile`, the hooks, the permissions, the subagents' types.
  - `Environment › Hands-free`: the tools that drive, see and test Ficha, and the hand checks.
  - `Environment › Publishing`: `make upload`, the try of each build in Ficha Dev before it (ADR 0053, provisional), TestFlight, the tags, iCloud's schema.

## How it's drawn

- ✓ A Mac window: `make render ARGS="<window>"`, offscreen, with Ficha Dev's sample cards ("A window's picture"), on the Mac Where it runs names.
- ✓ The iPhone: `make render-iphone`, its opening screen alone ("The iPhone's screen").
- ✓ The widget and the README's pictures: a throwaway package each ("The widget's pictures", "The README's pictures").
- ✓ A PR that changes what Lucas sees: each window or screen in English ("The PR's pictures"; ADR 0036).
- ✓ A proposal, before any Swift: the web mock kit, whose mock decides the look and FichaCore the logic, and the Ficha Lab, in `mockups/` (its README).
- ✓ An artifact: the method's page kit and its inspection (`.claude/method/kit/README.md`). The kit's pieces are published as [Piezas tipo](https://claude.ai/artifact/XBpjqRitWfAVa5Xrx4tXb1), and the method's map as [Mapa del método](https://claude.ai/artifact/N2frymfBZC9onSxQGXJfNq).
- ✓ An artifact's sources: the Claude project's shared folder, `/mnt/project-files/` in its sessions, a folder per artifact, such as `preparar/`.

## Hands-free

- **Drives it**
  - ✓ `ficha`, the CLI: cards, added straight into their decks with `ficha add` (ADR 0043), decks, tags, types, fixes, the pace and the queue; a deck's description and its `.ficha`, with `ficha deck description`, and `ficha deck export`, which writes it to standard output (provisional). Agents run Ficha Dev's through `scripts/ficha-dev.sh` on a scratch folder ("Agents' runs of Ficha Dev's `ficha`").
  - ✓ `make render`'s clicks, keys and typing in a window; `make preview-import` for an import; `xcrun simctl` for the simulator.
  - ○ Ficha Dev's Debug menu (the sample cards, its clock, an appearance now, the second device) takes clicks only: #474 brings it to the command line.
  - ○ Dragging, right-clicks, double-clicks, menus and popovers: `make render` can't; #293's driver would, on Lucas's screen.
  - ○ The iPhone takes no taps or typing (#136).
- **Sees it**
  - ✓ `make render` and `make render-iphone`'s pictures, in English (ADR 0036).
  - ✓ The log, subsystem `com.lucastkacz.ficha`, with `/usr/bin/log` or `simctl spawn … log`; `make last-crash`; the samples `make test` leaves in `.build/hangs`; `make preview-import`'s numbers.
  - ○ A window described as text, in place of its picture but for colors and the look: what each element says, where it is and its size, the focus, the selection, and what's cut off or overlaps (#139).
- **Tests it**
  - ✓ `make test` while building, and `make check` before the PR is ready, on Lucas's Mac: every step in the `Makefile`'s `CHECKS +=` lines, warnings as errors. From the cloud: Where it runs.
  - ✓ CI, `.github/workflows/check.yml`: on each PR, unless all its files are Markdown, as Where it runs says; and `make check` on each push to `main`, a run that stays, since it alone saves the cache the PRs' runs read.
  - ✓ They run on a Mac, GitHub's or Lucas's (Where it runs).

What stays by hand waits in the one open "Hand checks" issue, as "Hand checks" in `docs/agents/issue-tracker.md` says. ○ An agent runs the checks its tools already reach (#473); the rest wait for a tool, or need Lucas's Mac: meetings, Focus, logging in, the widget on the desktop, TestFlight.

## Where it runs

Cloud first (`.claude/method/method.md`), as ADR 0031 decides for Ficha.

- **The session in the cloud**: Linux, with no Swift or Xcode, so it builds, tests and draws none of Ficha: FichaKit imports Apple's frameworks, and FichaCore links fsrs-rs as an XCFramework. It has Node and Playwright's Chromium, which draw the web mocks (`mockups/`) and run the inspection of the method's pages. It writes, reviews and pushes. Its network reaches GitHub and npm's registry: it reads and writes GitHub through the session's own tools, and searches it with `gh api`'s REST routes, such as `search/issues`, since GraphQL, and so `gh issue`, `gh pr` and `gh search`, is refused. It comes with Lucas's Claude plan.
- **GitHub's Macs**: CI's `macos-26` runners, standard ones with 3 cores, free on a public repo ([GitHub's billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions)). A full `make check` takes about 24 minutes, `make test` alone about 8.
- **Lucas's Mac**: 10 cores, and his accounts, his signing and his screen. A cloud session runs work on it only through Remote Control, after his OK on its card, in the `ficha` folder, and it costs the Mac on and its cores while it runs. ✓ The `ficha` folder is in Remote Control: Lucas added it in the Claude app on 2026-11-23.

Each kind of work, as a cloud session does it by `CLAUDE.md`'s Shipping:

- ✓ Issues, debates, decisions, the reviews and the recorridas: the cloud.
- ✓ Building a node: the cloud, unless Lucas starts the session on his Mac.
  - ○ A change to `.github/workflows/`: GitHub refuses a cloud session's push there, since its token has no `workflow` scope, so it's pushed from Lucas's Mac through Remote Control ("A workflow change from the cloud").
  - ✓ `.claude/hooks/`, `.claude/settings.json`, `.claude/agents/`, the `Makefile`, `scripts/data-changes.sh` and `project.yml`: GitHub took a cloud session's push to them, in #471 on 2026-11-21 and #494 on 2026-11-24.
  - ○ The last paths `.claude/hooks/merge-gate.sh` lists, the `.entitlements` files and `CLI/Info.plist`: no cloud session has tried a push to them yet; the next `/preparar` does.
- ✓ The tests while building, in two rounds per node (ADR 0031): from the cloud, GitHub's Macs; on Lucas's Mac, `make test`.
  - ◐ From the cloud, each push to the node's draft PR with no conflict runs a round, CI's `tests` job, `make test` alone, which the session reads as `CLAUDE.md`'s Shipping says; marking the PR ready runs the full `check`.
- ✓ The three checks' tests and CI: from the cloud, the last round on the draft PR, then CI's `check` once it's ready; on Lucas's Mac, `make check`, then CI.
- ✓ The web mocks' pictures, with `mockups/tools/shoot.js`, the mocks' engine test, `mockups/tools/check-engine.js`, the inspection of the method's pages, with `.claude/method/kit/inspect.js`, and the kit's test, `.claude/method/kit/test.js`, which a change to the kit passes: the cloud.
- ✓ Fetching the images of Ficha's decks from Wikimedia Commons: the cloud, in Lucas's environment `ficha`, which reaches `commons.wikimedia.org` and `upload.wikimedia.org`; the built-in one refuses both (ADR 0040). Its client names the repository's public address as its contact, and no email address, as Wikimedia's User-Agent policy asks (ADR 0054).
- ○ The pictures of Ficha: GitHub's Macs, if the probe shows they draw Ficha's windows (#480); until then, Lucas's Mac, through Remote Control.
- ✓ The hand checks an agent can run (#473): Lucas's Mac, through Remote Control.
- ✓ The try of a build in Ficha Dev, from scratch, before its upload (ADR 0053): Lucas's Mac, through Remote Control, from `main` in the main folder, brought up to date first ("Try a build in Ficha Dev").
  - ◐ With `make try`, on the scratch run `try` (ADR 0053's provisional names).
- ○ An agent's runs of Ficha, with `ficha`, `make render`'s clicks or the simulator: Lucas's Mac, through Remote Control, as the hand checks; GitHub's Macs, if the probe shows they can (#480).
- ✓ An acceptance criterion's proof: `test` runs where the tests do, `review` where the reviews do, `picture` where its picture is made, above, and `hand` on Lucas's Mac, from the Hand checks issue.
- ◐ In the cloud, a node's branch is the one the session is given.
- ○ The guards: no hook of the repo ran in a cloud session on 2026-11-23, and none matches the session's GitHub tools (#479). Until they do, a cloud session keeps them itself.

What stays on Lucas's Mac: `make upload` and `make install-iphone`, which sign with his team and reach App Store Connect and his iPhone; the try of each build before its upload (ADR 0053); and the checks by hand, which need his hands, his meetings and his accounts.

## Model and effort

✓ Each command and agent type runs with its own model and effort, named in its frontmatter, which `/preparar` asks for (ADR 0049). Until #594 is built, each agent type runs with its session's, or within a command's typed turn, that command's.

- ✓ `/preparar`, `/debate` and `/decision`: Fable 5.2 (`fable`), high.
- ✓ `/idea`: extra high (`xhigh`).
- ◐ `/idea` and `/recorrida` on Opus 5.5 (`opus`), `/recorrida` at high.
- ✓ `/construir` and `/entregar`: Opus 5.5, medium.
- ✓ `reviewer`: Opus 5.5, medium.
- ◐ `builder`: Opus 5.5, medium.
- ◐ `clerk`, and a cloud session's chore agent: Sonnet 5.5 (`sonnet`), medium.
- ◐ Each model by its alias, so a line's new model comes in with no change; another line or effort, by running `/preparar` again.
- ◐ Past a command's turn, the session's own: `/construir` asks Lucas once to set the session to its own, and a command goes on when he types it again. `/entregar` says what the first command after the merge ran with, which also shows whether its model took, since in plan mode, in auto mode or under model restrictions Claude Code may keep the session's.

## What waits for Lucas's OK

- ✓ A PR that changes a path `.claude/hooks/merge-gate.sh` lists carries `risk:high`, and Lucas merges it: `.claude/hooks/`, `.claude/settings.json`, `.claude/agents/`, `.github/workflows/`, `Makefile`, `*.entitlements`, `CLI/Info.plist`, `project.yml`, `scripts/data-changes.sh`. Where this list and the hook differ, the hook holds.
- ✓ Dependabot's update PRs carry it too (`.github/dependabot.yml`).
- ✓ GitHub's ruleset on `main`: a PR, a green `check`, a linear history, no bypass (ADR 0006).
- ✓ `make upload`, `make install-iphone` and `ficha restore` ask first (`.claude/settings.json`).

## When publishing

- ✓ Before `make upload`, Lucas tries the build in Ficha Dev, from scratch, as someone new would, and the upload follows once he says the try was good (ADR 0053, "Try a build in Ficha Dev").
  - ◐ `/entregar` offers the try after a merge that changes what he sees; from a node's branch, before its merge, it runs only when he asks (ADR 0053).
- ✓ `make upload`, from `main` in the main folder: the real Ficha to TestFlight, for its internal and external testers (ADR 0048), and to the App Store only once Lucas submits a version there, tagged `v<version>-<build>`, listing the commits since the last tag that changed a path in `scripts/data-changes.sh`, the cards' database and the scheduler ("Upload to TestFlight").
- ✓ A new iCloud record type or field deploys to Production first ("A new record type or field in iCloud").
- ✓ `site/` publishes itself on GitHub Pages when it changes on `main` (`.github/workflows/pages.yml`).

## Plano

What `project.yml` builds, which generates the Xcode project with both apps:

```
Ficha.app (App/): the Mac app        iPhone (iPhone/): Ficha Dev, for now
├─ ficha (CLI/), in Contents/Helpers
├─ FichaWidget (Widget/), in Contents/PlugIns
└─ SVGDrawer (SVGDrawer/), in Contents/XPCServices
```

Who uses whom, with what each takes from outside:

```
Ficha ───────> FichaICloud, FichaData, FichaSVG, FichaCore
ficha ───────> FichaCLI, FichaData
FichaWidget ─> FichaData, FichaCore
SVGDrawer ───> FichaSVG
iPhone ──────> FichaData, FichaCore
FichaICloud ─> FichaData                     CloudKit
FichaCLI ────> FichaData, FichaCore          swift-argument-parser
FichaData ───> FichaSVG, FichaCore           GRDB, ZIPFoundation
FichaCore ───> FichaFSRS ─> CFichaFSRS       fsrs-rs, from Rust/
FichaSVG                                     WebKit
```

The executables:

- ✓ **Ficha** (`App/`): the Mac app, thin, built as the real Ficha or as Ficha Dev, which alone has the Debug menu. It declares the `.ficha` file type, which the real Ficha owns and Ficha Dev opens as an alternate, through a build setting of each configuration in `project.yml`, opens it from Finder and Open Deck…, and hands a deck's to macOS's Share menu with Share Deck… (ADR 0044).
- ✓ **ficha** (`CLI/`): runs FichaCLI's commands in a sandbox of its own, inside the app.
- ✓ **FichaWidget** (`Widget/`): the Next Card widget, inside the app.
- ✓ **SVGDrawer** (`SVGDrawer/`): an XPC service inside the app, the only part with the network entitlement WebKit needs in the sandbox (ADR 0018).
- ✓ **iPhone** (`iPhone/`): the iPhone app, for now only Ficha Dev (#97). Ficha Dev, on the Mac and the iPhone, and the real Ficha on the Mac sign with Lucas's paid team, whose ID is in `iPhone/Local.xcconfig`, which git ignores.
- ✓ What they share from `App/`: the CLI, the widget and the iPhone app compile `App/AppVariant.swift` too; the widget also `App/WidgetHandover.swift` and `App/MenuBarSymbolImage.swift`, and takes `App/Symbols.xcassets`, with the real Ficha's menu-bar icon (ADR 0051); the iPhone app takes `App/AppIcon-Dev.icon`.

The libraries, in `Packages/FichaKit/`, a Swift package for macOS and iOS:

- ✓ **FichaCore**: the rules, as pure functions: scheduling, the planners, where a card stands, reading a text file of cards, or pasted text, and telling a first row of titles from a card (ADR 0058), Statistics' sums over the review log, its four numbers, the calendar year's days and the first review's year, and how many times each card was forgotten (`Statistics.swift`, `StatisticsCalendar.swift`, `StatisticsForgot.swift`, ADR 0058, ADR 0060), and reading and writing a side's formatting as HTML, with a reader and a writer of its own on Foundation alone, and its dark-mode colors (ADR 0052); the apps turn it into SwiftUI's attributes as they draw it.
- ✓ **FichaFSRS**: fsrs-rs's arithmetic for FichaCore, from our crate in `Rust/`, which `make fsrs` builds into an XCFramework (ADR 0026).
- ✓ **FichaData**: the engine: SQLite through GRDB, a deck's `.ficha`, in and out, and a text file's cards, or pasted text's, in alone, into a deck of the user's (ADR 0041, ADR 0044, ADR 0058, provisional: it writes a deck as one, reads one, and brings one in, and brings a text's cards in after the Import Cards sheet shows them), sync's logic behind `ICloudSyncEngine`, backups, the windows' states, the Cards window's with its two views, Cards or Statistics, which its bars' button turns, and the bar's name as a path that leads up a level (`CardsWindowBarPath.swift`, ADR 0062), and Statistics' within it (`CardsWindowStatistics.swift`, `StatisticsState.swift`, with its list's Back in `StatisticsBack.swift`, ADR 0060, and its chosen card's place, whose divider drags, in `StatisticsCardPlace.swift`, ADR 0061), and how a card's review log shows in its detail, in parts and one way at a time (`CardsWindowReviewLog.swift`, ADR 0061), the scenes a setting's ⓘ shows, the panel's, the day's, the new cards over days, a card over time, the backups' and iCloud's, each frame of a script from the scheduler's and the planners' own decisions, with the user's values of Settings (`SettingsPanelScene.swift`, `SettingsDayScene.swift`, `SettingsPanelBehavior.swift`, `SettingsNewCardsScene.swift`, `SettingsCardScene.swift`, `SettingsBackupsScene.swift`, `SettingsICloudScene.swift`, `SettingValues.swift`, ADR 0062), Ficha Dev's sample cards, and a scratch run of Ficha Dev started over, for the try of a build before its upload.- ✓ **FichaSVG**: draws an import's SVGs with WebKit: in the app, through the SVGDrawer service; in `swift test`, in the process.
- ✓ **FichaICloud**: the thin adapter that puts CloudKit's `CKSyncEngine` behind FichaData's `ICloudSyncEngine`; the only part that loads CloudKit, and the Mac app alone links it.
- ✓ **FichaCLI**: the `ficha` command's commands, with swift-argument-parser (ADR 0008).

The rest:

- ✓ Ficha's decks: a deck's `.ficha` each, in `App/FichaDecks/`, which the app bundles, with each image's license, and its whole name, emoji and description in its `deck.json`, which come in as any deck's file does; #458 brought them, and #554 made them `.ficha` files (ADR 0035, ADR 0040, ADR 0044). Eight, in three folders, each naming its folder in its whole name, a picture card's question on its front and its back formatted, every photo 4:3 and a painting whole on a 4:3 ground (#644, ADR 0054). Their sources are in the Claude project's shared folder (An artifact's sources), in two folders: `/mnt/project-files/mazos-ficha/build/`, the first edition's, which Pinturas, Palabras lindas and Flores de florería are still built from; and `/mnt/project-files/mazos-ficha-2/`, with the new decks' sources and `build/build_decks.py`, which builds all eight, and `mockups/kit/decks.js`'s lines of them.
- ✓ `scripts/`: the app icons' tool, in Node, which renders their layers from the SVG sources beside it, in `icons/layers/`, into the Icon Composer documents in `App/` (ADR 0051, provisional; "The app icons"); the render tools and the import-preview tool, which reach FichaKit by path (the render tool compiles `App/`'s files too); the hook tests; the watchdog for hung runs, with its tests; the build of fsrs-rs's XCFramework; the wrapper `make` runs `xcodebuild` through; what unregisters an app's other copies from LaunchServices, with its tests; the reader of Ficha Dev's last crash, with its tests; the runner of its `ficha` on a scratch folder; the cleanup after a merge, with its tests; the list of what changed the cards' data since the last upload, with its tests; the check that an upload's app holds English alone, with its tests; and the check that the clock and the review log's IDs come from their sources.
- ✓ `docs/`: `development.md`, how to build, draw, test and publish; `agents/`, what agents read about the issues and the domain; `adr/`; `app-review-notes.md`, what App Review is told; `research/`; `prototypes/`; and `images/`, the README's pictures.
- ✓ `.claude/`: the permissions, the hooks, the rules, the method's seven skills and what they share (`method/`), with its page kit (`method/kit/`) and its map, and the subagents' types.
- ✓ `.github/`: CI, the workflow that publishes `site/` on GitHub Pages, Dependabot and the issue forms.
- ✓ `mockups/`: the web mock kit, the desktop mock and the Ficha Lab, with their tools in Node (its README).
- ✓ `site/`: the privacy policy, the one page GitHub Pages publishes, which Settings links to, at the foot of its General tab.
- ✓ `CODING_STANDARDS.md`: the standards `/construir`'s review checks every change against.
- ○ `.out-of-scope/`: ideas Lucas decided against, from before ADR 0030; no command reads it.

Rules that don't break:

1. ✓ Everything is driven and seen without hands: a new screen gets a `make render` window, a new behavior a `ficha` command, a Debug action an agent reaches or a test; what can't yet is a Task in `Environment › Hands-free`.
2. ✓ FichaCore is pure: Foundation, the standard library and FichaFSRS; the time from `TimeSource`, the review log's IDs from `IDSource` (ADR 0005, ADR 0026, `CODING_STANDARDS.md`, Layers and Time and IDs).
3. ✓ The apps are thin: what a window decides lives in FichaData, as a `Sendable` state (`CODING_STANDARDS.md`, Layers).
4. ✓ One way in: where a card stands, the cards that show up, flags, and cards set aside on their own, which the engine keeps as burials (`CODING_STANDARDS.md`, Where a card stands).
5. ✓ The OS enters through protocols, so the logic is tested without it (`CODING_STANDARDS.md`, Layers).
6. ✓ CloudKit lives in FichaICloud alone, which the Mac app alone links (ADR 0017, `Packages/FichaKit/Package.swift`).
7. ✓ No network of Ficha's own; only the SVG drawer may use it, drawing files already on the Mac (ADR 0001, ADR 0017).
8. ✓ Each executable runs in its sandbox (ADR 0018).
9. ✓ `project.yml` is the project; the Xcode project is generated, never edited (ADR 0005).
10. ✓ No crashes by design, and errors that say what to do; each dependency pinned, a new one with an ADR (`CODING_STANDARDS.md`, Errors and crashes, Dependencies).

## Words

- ✓ Ficha's: `GLOSSARY.md`. The method's: `.claude/method/method.md`.

## How we work

- ✓ Lucas reads Spanish; the repo and GitHub are in English, except the commands' descriptions and an issue's body above its folded part, which are in Spanish; the apps' UI is in English alone, its texts through String Catalogs as `CODING_STANDARDS.md`'s UI says (ADR 0036).
- ✓ Decisions: `docs/adr/`, one per decision, never rewritten: a later one says which it replaces, changes in part or makes obsolete, and, for records from ADR 0032 on, the older one gets a line under its title that says so, "Replaced by", "Changed in part by" or "Obsolete since", with the link.
- ✓ The default branch is `main`. On Lucas's Mac, a node's branch is named after its path, such as `mac-cards-import`, in a worktree of its own (`CLAUDE.md`, Shipping); in the cloud, Where it runs.
- ✓ The standards: `CODING_STANDARDS.md`.
- ✓ A PR merges itself after the three checks, with auto-merge; a `risk:high` PR, and a Markdown-only one that waited as a draft, wait for Lucas (`CLAUDE.md`, Shipping).
- ✓ After a merge: `/entregar`, then `make clean-merged` from the main folder ("Cleaning up after a merge").
- ✓ The order of the work: the issue "Roadmap: the Mac app in the new direction, then the iPhone" (#160), node by node.
- ✓ A mechanical chore goes to a `clerk`, or in a cloud session to a `general-purpose` agent (`CLAUDE.md`, Shipping); building to `builder`s; the reviews to `reviewer`s (`.claude/agents/`).
- ✓ Where each kind of work runs, and on which machine: Where it runs (ADR 0031).

## Open

- ○ A web page where people share decks, which Lucas would like now that Ficha's decks are built, and a folder of nature among Ficha's decks, birds, trees and mammals: an `/idea` each when he brings it (ADR 0035, ADR 0054).
- ○ The pictures from GitHub's Macs (#480), and the guards in a cloud session (#479): Where it runs.
- ○ A change to `.github/workflows/` from a cloud session, pushed from Lucas's Mac while the session's token has no `workflow` scope: the `/debate` that takes it up; Where it runs.
- ○ Whether a cloud session can push to the `.entitlements` files and `CLI/Info.plist`, the guards' last untried paths: the next `/preparar`; Where it runs.
- ○ The hands-free gaps, for `/construir`: the checks an agent runs (#473), the Debug menu by command (#474) and the window as text (#139), which Lucas chose to build first; then the driver for dragging and right-clicks (#293) and taps on the iPhone (#136).
- ○ The Idea issue type: Lucas creates it in his account's settings; then, as a chore handed out as `CLAUDE.md`'s Shipping says, the open issues get their types and areas, and lose the old triage labels (ADR 0030).
- ○ `.out-of-scope/`: whether it stays, moves into the issues or goes.
- ○ What the paywall leaves the user in place of Export, so their cards are never hostage, whether Share Deck… stays once the free days are over, and how it switches off for the builds Lucas gives his friend (ADR 0029, ADR 0041, ADR 0044, ADR 0048), a CSV out among what it weighs (ADR 0058): #459's own `/debate`.
- ○ Where a project's model and effort live once the method's skills move to a repository of their own, such as a plugin, whose files `/preparar` can't write for one project (ADR 0049): decided at the move.
- ○ The app's new look, tried as many options in the web mock; and the codebase's structure once ADR 0041's nodes are built, a `/debate` of its own (ADR 0041).
