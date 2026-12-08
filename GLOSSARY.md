# Ficha

An app that shows its user small cards to remember, every so often, on the Mac, from the menu bar, and on the iPhone, and spaces each one out by how well they know it. Anyone can use it, Lucas too, who builds it. Terms are in English, as the code and the app name them.

## Language

### Cards

**Card**:
One small thing the user wants to remember, with a front and a back. Each side holds text, with its formatting if it has one, an image, a sound, or any of them together, with one image and one sound at most.
_Avoid_: flashcard, note, item

**Card type**:
What a card holds, if it has one: a word, a concept, a quote or a question, the four Ficha comes with, or one the user makes, with a name and an emoji of their choice. The database keeps a card's type, which a file or the `ficha` CLI gives it, and the app no longer shows it anywhere: a card shows its decks alone.
_Avoid_: kind, category, note type

**Front**:
The side of a card the user sees first, except back first.

**Back**:
The side of a card the user turns to after trying to remember it, except back first.
_Avoid_: answer, solution

**Both ways**:
A card the user also reviews back first, which each card can be set to. Each way has its own progress, as a card of its own would: its own reviews, interval and due time.
_Avoid_: reverse, reversed card, sibling

**Back first**:
The other way of reviewing a card that goes both ways: the user sees its back first, and its front when they flip it.
_Avoid_: reverse

**Sound**:
What the user hears on one side of a card, from a file they added or imported, such as an excerpt of an aria or a word's pronunciation. It plays only when they ask for it.
_Avoid_: audio, clip, recording

**Formatting**:
How a side's text looks, as in Notes: bold, italics, a color, a list, one of four fonts, System, Serif, Rounded and Mono, the system's own designs, and one of three sizes, Title, Body and Small, which grow with the app's size. Every Mac and iPhone has those fonts, so a card looks the same on another Mac; in dark mode a color lightens, the same hue, until it reads on the dark card. The user writes it with the formatting bar over Front and Back, in New Card and as they edit a card, a list as lines that start with a bullet or a number; the review panel and the Cards window show it, and the widget and the iPhone the plain text (provisional). A side keeps its formatting as HTML beside its plain text, which search and duplicates read, and an agent writes it in HTML through `ficha add` and `ficha fix` (ADR 0052).
_Avoid_: style, styling, rich text, markup

**Size**:
How large the user chooses to see Ficha on a Mac: its text, its rows and its cards, in every window, with ⌘+, ⌘− and ⌘0 from any of them, also set in Settings (ADR 0056; provisional word, in place of card size), not one of a side's three sizes (Formatting). One for the whole app, set by hand, from 80% to 200% (provisional): the review panel and the Cards window no longer have a card size each, as ADR 0050 gave them. What macOS draws, such as the title bar and the menus, keeps its own. In the review panel, a side's image may grow less, so its card fits (Review panel). Each Mac keeps its size, none per display, and the iPhone follows the system's text size.
_Avoid_: zoom, text size, scale, card size

**Deck**:
The subject a card lives in, like "historia" or "Great Works of Art". Each card lives in one, its home deck, and can show in others too, as a song sits in several playlists, with one progress and one review. A deck sits in one folder or in none, and no deck sits inside another (ADR 0052).
_Avoid_: collection, category, nested deck, subdeck, parent

**Folder**:
What sorts the user's decks in the Cards window, as "Flores" holds Flores de Argentina and Flores nocturnas: a folder holds decks, no cards of its own and no other folder. Choosing one, in the sidebar or by its name in the bar of one of its decks (ADR 0062), shows its decks' cards, or, in the Statistics view, their numbers, each card once (ADR 0060), and each of its decks still takes its own turn of new cards. Deleting a folder deletes no deck: its decks stay, in no folder (ADR 0052). Ficha's decks come in three folders, and each comes into its own, made when the user has none by that name (ADR 0054). The Welcome page's line over them, "Pick a category, or make your own deck.", calls them categories, Lucas's word, and nothing else does (ADR 0055, provisional).
_Avoid_: collection, group, parent deck, category, but in that line

**Default**:
The home deck of a card the user didn't put in a deck, or of one that came in with none. It can't be renamed or deleted.
_Avoid_: no deck, unsorted, inbox

**Ficha's decks**:
The eight small decks Ficha comes with, in Spanish for now, in three folders: Flores, with Flores de Argentina, Flores de florería and Flores del mundo; Arte argentino, with Pinturas and Esculturas; and Palabras, with Palabras lindas, Lunfardo and Originarias (ADR 0054). A card with a picture asks under it what it shows, as "¿Qué flor es?", and its back has formatting. The user picks one deck at the Welcome page (provisional), which offers the folders first and then a folder's decks, or later, one deck or a whole folder, with Add All…, in the Cards window, which lists them by folder too (ADR 0055); they see all of a deck's cards before adding it, there or with Preview… at the Welcome page. Once added, a deck is the user's like any other, and an update of the app doesn't touch it. The user has added one while any of its cards, front and back, is among theirs, in whatever deck; deleting all of them offers it again.
_Avoid_: sample cards, starter deck, preset

**Description**:
One or two lines a deck has on what it holds, such as which years Pinturas spans, which the user sees as they choose a deck and above its cards. Any deck can have one, Ficha's or the user's, and the user writes or changes it in place, with Description… among the deck's actions, as they give a deck its emoji with Emoji….
_Avoid_: blurb, about, summary, subtitle

**Deck's file**:
A deck as one file, named after it with `.ficha`: its cards, with their formatting, their images and sounds, its emoji and its description, never the user's progress. Ficha's decks come as one; Share Deck… sends one to someone else, who opens it with a double-click or Open Deck…, and an agent makes one with `ficha deck export`.
_Avoid_: package, zip, bundle

**Tag**:
A label a card carries, which can cross decks, like "Renaissance" or "inflación"; a card can have several, or none. The database keeps a card's tags, which a file or the `ficha` CLI gives it, and the app no longer shows them anywhere: a card shows its decks alone.
_Avoid_: topic, category, deck

**Set aside**:
Taking a card out of the user's reviews for now, flagged or not, as when they no longer want to see it; or every card of a deck, also those that move in later, except one still in a deck that isn't set aside, as when they're done with a subject. Nothing is deleted: a card keeps its progress and its review log, and its deck still lists it, a card set aside on its own dimmed. Putting it back, in the Cards window or through the `ficha` CLI, puts each card where it would stand without it, so a card stays set aside while it, or each deck it's in, still is. In the Cards window, the bar above a deck's cards, Default's too, says under its name whether it's in the user's reviews, after a green dot, or set aside, in gray, with a Set Aside button, red (ADR 0060), beside its Actions menu, Put Back while it's set aside, and, while it is, a line above its cards that says Ficha doesn't show them and keeps their progress; the deck's menu holds Set Aside too, ticked in step (ADR 0055). After where the deck stands, the bar says, small, when the deck's next card comes: the soonest of its cards in the user's reviews that they met, as "Next card today at 3:00 PM" (ADR 0059). Provisional: its words; that it goes by each card's own time, not by the day's limit of reviews, with the active hours counted only in whether today still brings a new card; "Next card today" while new cards come from the deck and today still brings one, unless one of its cards is due now; that its new cards wait their turn, for a deck of new cards alone while new cards come from another; and nothing more for a deck set aside, with no cards, or with none that comes, as when all its cards are out of the user's reviews.
_Avoid_: bury, pause, suspend, archive, hide, inactive

**Source**:
Where what a card holds comes from, like a book, a podcast, or a photo's page on Wikimedia Commons in Ficha's decks. The database keeps a card's source, which a file or the `ficha` CLI gives it, and the app no longer asks for it or shows it anywhere (ADR 0050).
_Avoid_: origin, reference, citation

### Reviewing

**Review panel**:
The small floating window on the Mac where cards show up and the user goes through them. It shows a card whole while it can: as the size grows, a side's image gives way to the card's text, down to its height at 100% (provisional), and a card that doesn't fit even so scrolls (ADR 0057). At its end, it says when the next card comes, or that's all for today, by Ficha's day, as the menu does while no card waits (ADR 0052).
_Avoid_: popup, window, notification

**Widget**:
A small view of Ficha on the Mac's desktop or in Notification Center, with the next card to review, on the side the review panel shows first, or when the next one comes, which opens the review panel on that card.
_Avoid_: tile, complication

**Review**:
One pass over one card: the user sees its front, or back first its back, flips it to check the other side, and rates it.
_Avoid_: attempt, study, answer, but as Statistics' label for reviews

**Rating**:
How well the user says they knew a card in a review, kept as one of Anki's four: again, hard, good or easy. Hard means they remembered it, with effort; only again means they didn't. The review panel shows three buttons, Forgot for again, Kind of for hard and Got it for good. Nothing on the Mac writes easy now: the panel's key 4 and Anki's packages did, and Ficha Dev's iPhone still does, from a card notification (#160). How a card's review log names a rating is in Review log.
_Avoid_: grade, score, ease

**Review log**:
Every review, with when the user answered, whether an appearance or a review now brought the card, which way it went, their rating, the interval it set, and how long they took, except from a card notification; and the reviews from Anki an import brought before Anki's packages stopped coming in (ADR 0041), with the interval and due time the import gave a card where they fall short of how Anki had it: before them, when Anki kept none of the card's first reviews; after them, as after Anki's Set Due Date; or alone, when none came. A card's progress and due time are worked out from it. In the Cards window, a card's Details show it, each review by the panel's answer, Forgot, Kind of or Got it, and never by Anki's names; a new card's first review reads the same, and one stored as easy reads Got it (both provisional; ADR 0059). Its Details show it in parts, the latest entries first (ADR 0061). Provisional: the latest 20, and a button, Show More, that adds the 20 before them; a chart of the same entries the list shows; and, for a card whose log holds entries of both ways, one way's at a time, Front first or Back first, which a control over the chart picks.
_Avoid_: history, review history

**Review now**:
The user reviewing on their own, outside an appearance: from the menu bar, the Shortcuts app or a widget on the Mac, or the Review tab on the iPhone. It brings the due cards within today's reviews a day, and its counts, on the Mac and the iPhone, count those.
_Avoid_: manual session, study mode

**See more**:
The user asking for more cards once an appearance or a review now is done: the due cards that didn't fit, past the reviews a day too, then reviews ahead, never a new card.
_Avoid_: continue, extra session

**Review ahead**:
A review of a card that isn't due yet, which the user asks for.
_Avoid_: cram, study ahead, extra practice

**Flag**:
Marking a card with a note on what to fix. It stays out of reviews until it's fixed, and its deck still lists it, with its flag, and its note in its detail.
_Avoid_: mark, report

**Fix**:
Editing a flagged card, as its note asks, in the Cards window or through the `ficha` CLI, which takes its flag off and brings it back to the user's reviews unless it's set aside.
_Avoid_: correct

**Forgotten often**:
A card with eight lapses, or as many as the user set, since its front or back last changed, counting each way apart. The review panel offers to flag it, so it gets fixed, unless the user turned that off.
_Avoid_: leech, hard card, but in Hardest cards

**Standing**:
Where a card stands, the first of these that holds: set aside on its own; flagged, waiting to be fixed; set aside with every deck it's in; or in the user's reviews: new, in its learning or relearning steps, or graduated, until it's due. Out of their reviews, a card keeps its progress, or stays new, and returns to them that way.
_Avoid_: status, state

### Managing cards

**Cards window**:
The window where the user sees their decks, each deck's cards as cards, with their fronts, flagged ones with their flag, creates cards, and acts on them. It shows one of its two views beside the sidebar: the Cards view, a deck's or a folder's cards and the chosen card's detail, or the Statistics view (ADR 0060). The button in a deck's bar or a folder's turns between them, Statistics, green, in the Cards view, and Cards, blue, in the Statistics view, and no switch does (ADR 0062). The name in that bar is a path whose parts lead up a level: in the Cards view, a deck's folder, and in the Statistics view, All Decks too.
_Avoid_: browser, card list

**Edit**:
Changing the content of a card. It keeps its progress and its review log.
_Avoid_: modify, update

**Delete**:
Taking a card out of Ficha for good, with its review log, which setting it aside keeps. Deleting a deck deletes every card in it, except one that's in another deck too, which stays there. Deleting a tag, or a card type, which the `ficha` CLI does, deletes no card: it only comes off the cards that carry it, a tag with every tag inside it.
_Avoid_: remove, erase

**Import**:
Bringing cards into Ficha: a deck's, from its `.ficha` file, after Open Deck…, a double-click in Finder or Add Deck… on one of Ficha's decks; or a text file's, or pasted text's, into a deck the user has, with Import Cards… among the deck's actions, which shows them as cards before they come in, the first two columns their front and back (ADR 0058). Those that repeat none of the user's come in as new, and the rest are skipped. Other zips and Anki's packages don't come in (ADR 0041).
_Avoid_: load, refine

**Duplicate**:
A card created or imported whose front matches another card's, or a card added with `ficha add` whose front matches another card's or that of a card before it in its list, ignoring case, accents, superscripts and subscripts: "H₂O" matches "H2O", and a minus sign, "−", matches "-". The ñ isn't an accent: "año" doesn't match "ano". An imported card's front counts its image too: two fronts that each have an image match only when it's the same image, so a front with only an image matches one with only that image. Otherwise a front without text, with only an image or a sound, matches none.

**Export**:
Writing a deck's cards to its `.ficha` file, those that show in it from another deck too, as Share Deck… does: what the cards say, with their formatting, their tags, and which go both ways, with their images and sounds and the deck's emoji and description, never the user's progress. Cards don't go out as text files or zips (ADR 0041).
_Avoid_: backup, share

**Share**:
Passing a deck on to someone as its deck's file, with Share Deck… among the deck's actions, which opens macOS's Share menu, such as AirDrop, Messages or Mail, and ends in Save to File…, which saves the file where the user picks. Any deck the user has added can be shared, Ficha's too, and the file never holds their progress.
_Avoid_: export, send, publish

### Spacing

**FSRS**:
How Ficha spaces a card once it graduates, as Anki does: from the card's reviews it estimates how likely the user is to remember it, and has it wait until that falls to the desired retention.
_Avoid_: algorithm, formula, ladder

**Interval**:
How long a card waits after a review before it's due again, which that review set: a learning or relearning step, or the days FSRS gave a graduated card.
_Avoid_: wait, delay

**Learning steps**:
The short intervals, each under a day, a new card goes through before it graduates: 1 hour and 4 hours, or as the user sets them.
_Avoid_: first steps

**Relearning steps**:
The short intervals a graduated card goes through after a lapse, before it graduates again: 1 hour, or as the user sets them.

**Graduate**:
A card leaving its learning or relearning steps, so that FSRS spaces it in days from then on.

**Lapse**:
A review rated again of a graduated card: the user forgot what they had learned.
_Avoid_: failure, miss

**Desired retention**:
How likely the user wants to be to remember a card when it comes due: 85% to start, or as they set it.
_Avoid_: target, success rate

**Stability**:
How long the user's memory of a card lasts, as FSRS estimates it from the card's reviews: the days it takes their chance of remembering it to fall to 90%, whatever their desired retention.

**Difficulty**:
How hard a card is for the user, as FSRS estimates it from their ratings.

**Retrievability**:
How likely the user is to remember a card right now, as FSRS estimates it.
_Avoid_: recall, memory

**Settings that decide progress**:
The learning and relearning steps, the desired retention, the longest interval a card can get, FSRS's parameters, how many new cards a day the user meets, which the pace sets, after how many lapses a card is forgotten often, and the hour Ficha's day starts at, one set for every deck. They sync, so a card's progress means the same on each device; the user's other settings stay each device's own.
_Avoid_: synced settings, review settings, preset

**Due**:
A card whose interval is over.
_Avoid_: pending, ready

**New**:
A card the user hasn't reviewed yet, and that no import brought with its progress.
_Avoid_: unseen, fresh

**Pace**:
How many new cards a day the user meets, one pace for all decks, as How fast? says under its title, and Settings' Pace tab too: Chill, Steady or Faster. Ficha asks it as a deck with cards comes in, and once at the Welcome page, for whatever deck is picked there (provisional); a deck the user makes in the Cards window, with no card, asks none (ADR 0055).
_Avoid_: speed, rhythm, daily limit

**Reviews a day**:
How many reviews of graduated cards a day the user has at most, by Ficha's day: 20 unless they set another number, or no limit. The due cards past it stay due, and come in the next days, or now with See more; new cards wait while any is left. A new card's first review and the learning and relearning steps don't count. Each device keeps its own.
_Avoid_: cap, daily limit, review limit, max reviews

**Ficha's day**:
The day Ficha counts by: from 4:00, or as the user sets it, to the same hour the next day, so that a night that crosses midnight is one day. How many new cards a day the user meets, the reviews a day, the finish date and the days Ficha names, such as "today", count by it. A new card counts toward the day its first review is answered in. A card's due time doesn't follow it.
_Avoid_: calendar day, study day, rollover

**Queue**:
The decks waiting their turn for new cards, each on its own, also two in one folder: new cards come from the first alone until the user has met all of its cards, then from the next. A card in several decks comes once, with the first of its decks whose turn comes; a deck set aside takes no turn. Cards already met keep coming from every deck.
_Avoid_: playlist, order, schedule

**Finish date**:
When the user will have met all of a deck's cards, worked out from the pace and the decks ahead of it in the queue, and shown as a range, such as mid-December. For a folder of Ficha's decks as it comes in, its last deck's (ADR 0054). It moves later when days go by without appearances.
_Avoid_: deadline, ETA, forecast

### Appearances

**Appearance**:
A time Ficha shows up on its own, with the cards that are due or about to be: the review panel on the Mac, a card notification for each card on the iPhone.
_Avoid_: session, prompt, popup, presentation

**Card notification**:
A notification on the iPhone with one card of an appearance, and the buttons to go through it: the card's front, or back first its back, and the other side when the user presses and holds it, to rate it.
_Avoid_: alert, push, banner

**Look-ahead**:
How far ahead an appearance looks: it brings along the cards due within it, whose reviews count as on time.
_Avoid_: buffer, window

**Active hours**:
The hours in which appearances may happen, such as 9 to 22, or 20 to 3, which crosses midnight. Each device keeps its own.
_Avoid_: schedule, work hours

**Separation**:
The least time between appearances, counted from when the last appearance or review now closed.
_Avoid_: cooldown, gap, interval

**Snooze**:
Putting off an appearance, or what's left of a review now, without rating its cards, which stay due. On the iPhone, it's also leaving a card notification without rating it, or swiping it away.
_Avoid_: dismiss, skip, postpone

**Auto-close**:
The Mac's review panel closing on its own: once it's been untouched for a while, a few seconds after its end shows once the user went through every card (ADR 0050), or as the Mac or its screens go to sleep. It counts as a snooze, unless the user had gone through every card it brought.
_Avoid_: timeout, expiry

**Suppression**:
A situation in which Ficha holds back appearances on the Mac so as not to interrupt: a meeting, a video, a full-screen app, or a Focus of macOS in which the user turned on Ficha's filter. The user turns the first three off in Settings, and the Focus's in System Settings.
_Avoid_: exception, block, do not disturb

**Focus mode**:
Whether the Mac's review panel takes the keyboard when it shows up on its own: never, once the user is idle, or always. It has nothing to do with the Focus of macOS or iOS.
_Avoid_: Focus, keyboard grab

**Appearance log**:
Every appearance, and every review now that brought cards, with when it showed and closed and how: finished, snoozed or auto-closed; on the iPhone, from its first card notification to the last card the user went through or the one they swiped away, snoozed until none is left, and closed as it showed when they never touched them. An appearance a suppression held back goes in once too, with the suppression.
_Avoid_: history, session log

### Statistics

**Statistics**:
The Cards window's Statistics view, which tells the user how they're doing, for what the sidebar chose, All Decks, a folder or one deck: four numbers, the calendar, the hardest cards, and the list of every card with its numbers, where a click shows the card beside it as the Cards view shows a chosen card, with Edit, in a place the user widens by dragging its edge (ADR 0058, ADR 0060, ADR 0061). It shows across the width beside the sidebar, whose first row is then All Decks, every card once, and which then lists none of Ficha's decks the user hasn't added. The Statistics button in a deck's bar or a folder's, green, before Set Aside and the Actions menu, shows it for that deck or folder, and nothing else in sight does: neither a switch in the toolbar nor a line in the menu bar's menu (ADR 0062). While it shows, the button in that place reads Cards, blue, and leads back to the cards, and All Decks has a bar of its own, with that button. The bar's name leads up a level there: "All Decks › Ciencias › Naturales", where Ciencias shows the folder's and All Decks everything's. Provisional: ⌘1 and ⌘2 show the Cards view and the Statistics view; Statistics… stays among a deck's and a folder's actions; a double click on a row, or Return, goes to the card in its deck, in the Cards view; all the detail's actions show, not only Edit; and the chosen card's place starts at half the width beside the hardest cards and a third beside the list, and keeps the width the user gave it, on that Mac. Its four numbers are the cards met, those with a review, which it labels cards seen; the reviews, which it labels answers; the share remembered; and the days with a review, by Ficha's day. Each device works them out from the review log.
_Avoid_: stats page, dashboard, insights

**Remembered**:
The share of the user's reviews of cards already met that they didn't rate again, as Statistics shows it; the first review of each way of a card, "New to me", a back-first way's too, isn't one of them (provisional rule). Not the desired retention, which the user sets.
_Avoid_: retention, accuracy, success rate

**Calendar**:
Statistics' drawing of a calendar year, January to December, across its width, a cell for each of Ficha's days, greener the more reviews it had and gray with none, with two buttons beside the year: one steps back a year, as far as the year of the first review of what's picked, and the other forward, as far as this year (ADR 0060). It counts no days in a row, sets no goal and says nothing of an empty day (ADR 0058). Provisional: the year moves the calendar alone, not the four numbers, the hardest cards or the list, and a day to come is drawn empty.
_Avoid_: heatmap, streak, activity

**Hardest cards**:
The five cards Statistics shows with the most reviews rated again, which the review panel's Forgot gives. A review of a card in its learning steps counts too, so more than the card's lapses, and the first review of each way of a card never does (provisional rule). Not the cards of highest difficulty, nor a card forgotten often, which the review panel offers to flag.
_Avoid_: leech, difficult card, worst cards

### Settings

**Setting's animation**:
The small animation that shows what a setting does over time, as the Welcome page shows Ficha working: a click on the ⓘ beside the setting opens it, in a popover, over the line that says what the setting does. Each of the 31 rows of Settings that hold a setting has one, and the rows that hold none, such as the version, don't (ADR 0062). Provisional: its popover shows that line under it, it loops while the popover is open and holds still under Reduce Motion, and the line under a setting's name stays (ADR 0056).
_Avoid_: help video, tutorial, tour, tooltip

**Scene**:
One of the five drawings the settings' animations share: the day, the panel, a card over time, iCloud and the backups (ADR 0062). A setting's script says what moves in its scene and when; provisional: what each script shows, and that it reads the setting's own value.
_Avoid_: template, storyboard, slide

### Backups

**Backup**:
A copy of everything Ficha keeps, images and sounds included, as it was at one moment, which Ficha saves on its own every day, or as often as the user sets, or when they ask. Ficha keeps the last 7, or as many as they set, and each device keeps its own.
_Avoid_: snapshot, export

**Copy before an update**:
A copy Ficha saves before a new version changes the database. Ficha never deletes it on its own.

**Copy before a restore**:
A copy of everything as it was just before a restore, so restoring it undoes the restore. Ficha never deletes it on its own.

**Copy before an import**:
A copy of everything as it was just before an import, so restoring it undoes the import. Ficha never deletes it on its own.

**Copy before taking iCloud's copy**:
A copy of everything as it was just before a device took the cards another device restored, in place of its own, as sync does, so the cards the restore removed can still be found. Ficha never deletes it on its own.

**Restore**:
Bringing back a backup, or another copy Ficha saved, in place of everything as it is now. On a device that syncs, it turns sync off, and once the user turns it on again, the restored copy replaces what syncs on their other devices.
_Avoid_: revert, roll back

### Sync

**Sync**:
Keeping the user's cards and their progress, every card or those in the decks they choose, along with the settings that decide progress, the same on each of their devices, through their own iCloud. Each device keeps working without a connection and catches up later; it isn't a backup, since deleting a card that syncs deletes it on every device.
_Avoid_: cloud, mirror, upload

**Selective sync**:
Syncing only the cards in the decks the user chose, a card in several when any of them is, instead of all of them, so the rest never go up to iCloud. Which decks sync is one choice for all their devices, and changing it deletes no card: one that stops syncing leaves iCloud, and each device keeps its copy.
_Avoid_: partial sync, local cards, offline decks

**Up to date**:
What the Sync tab says when nothing waits on this device to go up to iCloud: no change Ficha recorded to send, a deletion's included, and no image or sound iCloud lacks. It speaks of this device alone, since it can't know what another hasn't sent.
_Avoid_: in sync, all synced

### First launch

**Welcome page**:
The one page Ficha shows the first time it opens on a Mac, which shows it working, a card coming from the menu bar into the review panel, says welcome, what Ficha is and how it works, naming FSRS, and where to look for its icon in the menu bar, shows what each answer does, a card hopping along a line of time as Got it and Forgot are pressed, the second of its steps (ADR 0056, provisional place), offers Ficha's decks by folder, the folders first and then, after a click, a folder's decks (ADR 0055), saying they come with it, but none whose cards reach the user while it's open, as from another device, which it names, each deck with Preview…, which shows the deck in the page itself (ADR 0053), one deck to pick (ADR 0055, provisional), or a deck of one's own, then asks How fast? for it, then whether it opens at login, and, after one of Ficha's decks, when a review now would bring its first card, Shall we begin?, whose Show Me a Card brings that card at once, before any other, and whose Later leaves it to come on its own (ADR 0052); Skip passes it with no deck, straight to the question on login.
_Avoid_: setup page, onboarding, tutorial

### Buying Ficha

**Purchase**:
The one payment that gives the user Ficha for good, on their Mac and their iPhone alike.
_Avoid_: subscription, license, unlock

**Trial**:
The seven days the user has all of Ficha for free before the purchase, counted from the first card they review, not from the download.
_Avoid_: demo, free tier

**Paywall**:
What Ficha shows in place of everything else once the trial is over, until the purchase, such as Buy and Restore Purchases. It deletes nothing, and the purchase brings everything back as it was. A build for a tester can leave it out (ADR 0048).
_Avoid_: lock screen, upgrade page
