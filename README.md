# Ficha

Ficha is a small Mac app that lives in the menu bar and, every so often, shows you a tiny card: a word, a concept, a quote or a question. You flip it, say how well you knew it, and go back to what you were doing. Each card comes back around when you'd start to forget it: soon while it's new to you, and less and less often as you learn it. Your cards stay on your Mac, and in your own iCloud if you turn on sync.

<p align="center">
  <img src="docs/images/review-panel.png" width="496" alt="Ficha's review panel, a small translucent panel, showing the card “¿Por qué el cielo es azul?” turned over to its back, with three buttons below, Forgot, a yellow Kind of and Got it.">
</p>

The cards in these pictures are samples, in Spanish. Yours can be in any language.

## A card every so often

You don't sit down to study. When some of your cards are due, or a new one is waiting for you, a small panel shows up near the top of the screen with up to five cards: the ones due, and a new one when there's room. It only comes during the hours you set, 9 to 22 unless you change them, or 20 to 3 if you're up at night, at least half an hour after the last one, and never during a meeting, a video or a full-screen app. Add Ficha's filter to a Focus in System Settings, turn on "Hold back appearances", and it waits while that Focus is on too.

It doesn't catch what you're typing: it waits until you stop for a moment, or until you click it. If now isn't a good time, press Esc, and the cards wait for the next one. Left alone, it closes after ten minutes.

You can also open it yourself, whenever you like, with "Review now" in Ficha's menu, which says how many cards are due, or from the Shortcuts app, Spotlight or a keyboard shortcut you set there. The menu also shows the deck you're meeting, with how many of its cards you've met, and Cards… opens the Cards window, where the green Statistics button above a deck's or a folder's cards shows its Statistics: four numbers of your answers, for all your decks, a folder or the deck you pick in the sidebar: the cards you've seen, your answers, the share you remembered and the days you answered, and under them a calendar of the year, January to December, a day greener the more you answered, with no streak to keep, and under it your hardest cards, the five you forgot most. Show All lists every card with its numbers, sorted by any column's title you click, and a click on a card shows it beside them as the Cards view does, to edit it right there, while a double click, or Return, takes you to it among its deck's cards. Statistics… in a deck's or a folder's menu does what its button does, and ⌘2 too; there the button reads Cards, in blue, and leads back to the cards, as ⌘1 does, and All Decks has its own bar with it. The name above them leads up a level: in "All Decks › Ciencias › Naturales", a click on Ciencias shows the folder's, and on All Decks everything's; above a deck's cards, "Ciencias › Naturales" leads to the folder's cards.

<p align="center">
  <img src="docs/images/menu.png" width="364" alt="Ficha's menu, with the items Review now (3 due), a line naming the deck in progress with how many of its cards are met, Cards…, Settings… and Quit.">
</p>

In Settings you pick the hours, how many cards come at a time and how far apart, and whether Ficha starts when you log in.

## Flip, then rate

<p align="center">
  <img src="docs/images/card-front.png" width="49%" alt="The review panel showing only the front of a card, the quote “Caminante, no hay camino, se hace camino al andar.”, with a Flip button.">
  <img src="docs/images/card-back.png" width="49%" alt="The same card turned over: Antonio Machado wrote it in “Campos de Castilla”, and its meaning, with the buttons Forgot, Kind of and Got it.">
</p>

A card shows its front first. Try to remember what's on the back, press Space to turn it over, and say how well you remembered it: 1 for "Forgot", 2 for "Kind of", when it came back with effort, or Space for "Got it". The panel shows the card alone, with those three buttons. It takes a few seconds, and everything you do with a card has its key, so you never need the mouse; 3 is "Got it" too, as in Anki. A card you haven't met yet comes the same way, its buttons named "New to me", "Kind of" and "Knew it": try to remember its back too, even if you can't yet, and say which.

A card can also go both ways, as a word and its translation do. Once you've met it, it comes back first too, marked "Back first": the back on top, and you try to remember the front. Each way is spaced on its own, and the first time it comes back first its buttons say "New to me", "Kind of" and "Knew it" too.

A side with a sound shows a ▶ under it. A sound never plays on its own: press R to hear the card's, the lower side's once you've turned it over, or the upper side's when the lower one has none, or click a side's ▶. Press R or the ■ again to stop it. It keeps playing as you turn the card over, and stops as you answer the card, write about it or leave it, and as the panel closes.

When a card is wrong or unclear, press M and write what to fix: it leaves your reviews until it's fixed, waiting in its deck with its flag, and then comes back where it was. A card you keep forgetting is often a badly written one, so the eighth time you answer "Forgot" to it once it has graduated, outside its learning and relearning steps, Ficha offers to flag it, its note already saying so: press Enter to flag it, or Esc to keep it. Settings changes that number, or turns the offer off. When you want a card out of the way, press E to set it aside: it won't show up until you put it back in the Cards window, where its deck still lists it, dimmed. The ⋯ menu at the top of the panel offers the same two, with Undo and Close. ⌘Z undoes the last thing you did, and then the one before. ⌘+ and ⌘− make all of Ficha larger or smaller, from any of its windows: its text, its rows and its cards, from 80% to 200%. ⌘0 returns it to its normal size, and Settings' Size sets it too; the title bars and the menus keep the size macOS draws them at.

## Why each card waits its own time

Memory fades unless you go back to what you learned, and each time you recall something just as it's slipping away, it lasts longer. So reviewing a card you know well every day is wasted time, and leaving one you barely know for a month means starting over. This is spaced repetition, the idea behind many flashcard apps.

Ficha spaces each card as Anki does, with FSRS, Anki's modern scheduler, worked out by the same library Anki ships:

```mermaid
flowchart LR
    new["New"] --> l1["1 hour"] --> l2["4 hours"] --> g["Days, more each time you know it"]
    g -- "Forgot" --> r["1 hour"] --> g
```

A new card goes through two learning steps. "Got it" moves it to the next one, "Forgot" sends it back to the first, and "Kind of", Anki's "Hard", waits a little more before it comes back. Once it's past them, it graduates: from every answer you gave it, FSRS works out how many days it can wait while you'd still remember it 85 times out of 100, to start, so a card you know well waits longer each time, and one you find hard comes back sooner. "Forgot" on a graduated card sends it to relearn, back an hour later, and then it waits fewer days than before. "Kind of" still counts as remembered: it stretches the card's wait too, less than "Got it" does. Even a card that waits weeks still comes back now and then, so you keep it.

Of the graduated cards, Ficha brings at most 20 reviews a day, or the number you set in Settings' Interruptions tab, or no limit, so coming back after a break looks like a normal day: the others stay due and come over the next days, and new cards wait until none is left.

The steps, how sure you want to be to remember a card, the longest it may wait, and the hour your day starts at, 4:00 as in Anki, can be changed in Settings' Advanced tab.

## Your cards

Ficha's Cards window shows your decks, and each deck's cards as cards, with their front's picture or text and a dot for the ones you've met and the ones due, and it's where you add them, and open a deck someone shares; an AI agent can also add them from a terminal. A card you select says when it's back, such as "Back on Tue, Dec 15", and how many times you've seen it, with FSRS's numbers, when it was created and last edited, and its reviews under Details. As Ficha's size grows, its cards grow with the rest of the window, fewer to a row.

**New Card.** Write a card yourself: its front and back, each with its formatting if you like, bold, italics, a color, a list, a font and a size, the deck it goes in, and Both ways, so that it comes back first too. The review panel and the Cards window show a card with its formatting, its colors lightened in dark mode. As in Anki's Add window, the deck starts as the one you're looking at in the sidebar, or else the one you last added a card to on this Mac, and New Deck… there makes another. New Deck… at the foot of the sidebar, or ⇧⌘N, makes a new one before it has any card, last in line for new cards, or first with Put it first, and a deck with no card offers New Card right where its cards would show. The form stays open for the next card, and tells you when a front repeats one of your cards. Editing a card can move it to another deck too.

**Open Deck.** Someone sends you a deck as a `.ficha` file, its cards with their pictures and sounds, its emoji and its description: double-click it in Finder, or choose Open Deck… in the Cards window, at the foot of its sidebar, by right-clicking the Your Decks title, or with ⌘O. Ficha asks how fast new cards come, one pace for all your decks, before it comes in, and Start brings it in with its emoji and description. When you already have a deck by its name, yours keeps its own emoji and description, and takes only the cards it lacks: your cards and your progress stay as they were. Ficha opens a deck's `.ficha` file alone, and a text file's cards come in as Import Cards says. Ficha's own decks come the same way. The Cards window lists those you haven't added under their folders, Flores, Arte argentino and Palabras: choose one to see all its cards and add it, or choose a folder and Add All… to bring its decks at once, after one How fast? for all of them, with the date its last deck is all met.

**Import Cards.** Cards you keep in a spreadsheet or a list come into a deck of yours: choose Import Cards… in its menu, by right-clicking it or from the Actions menu above its cards, or in a deck with no card yet, beside New Card. Drop a CSV, TSV or text file on the sheet, choose one, or paste the text with ⌘V: each line's first two columns are a card's front and back. Before they come in, you see them as cards, with how many are new and how many you already have, dimmed, and the date the deck is all met with them. First row is titles leaves out a first line such as "Front, Back", and Ficha ticks it when it looks like one; Swap front and back turns them around. Import brings the new ones in, at the deck's pace, asking nothing; a copy of your cards is saved first, in Backups. A file Ficha can't read says how to save it, such as UTF-8 from Excel.

**Share Deck.** A deck says what it holds in a line or two above its cards, its description, which Description… in its menu writes or changes right there. Choose Share Deck… on any deck you've added, Ficha's too, by right-clicking it or from the Actions menu above its cards, to pass it on through macOS's Share menu, by AirDrop, Messages or Mail, or to save it with Save to File… at the menu's end: a `.ficha` named after the deck, with its cards, their pictures and sounds, its emoji and its description, never your progress, which another Ficha opens as Open Deck says.

**From a terminal.** An AI agent that runs commands on your Mac, such as Claude Code, can make you a deck in a session you start: give it the path of the command-line tool inside Ficha, `/Applications/Ficha.app/Contents/Helpers/ficha`, and it adds the cards straight into their decks with `ficha add`, with an image or a sound from your Downloads folder on a side if you like, gives the deck a description with `ficha deck description`, and writes its `.ficha`, for you to share, with `ficha deck export`. [The `ficha` command](docs/development.md#the-ficha-command) says more.

## From something you read to a card

Many cards come from what you come across: a word in a book, a line in a podcast, a question you couldn't answer.

```mermaid
flowchart LR
    new["New card"] -- "You meet it" --> reviews["Your reviews"]
    reviews -- "Flag" --> flagged["Flagged,<br/>in its deck"]
    flagged -- "Fix" --> reviews
    reviews -- "Set aside" --> aside["Set aside"]
    aside -- "Put back" --> reviews
```

**New Card.** When you have a moment, open the Cards window and add it with New Card, in the deck you choose: a front and a back. If its front repeats a card you already have, the form says so, and shows you that card.

**Flag and fix.** A card that needs fixing, flagged in the review panel or in the Cards window, stays in its deck with its flag, and your note in its detail, out of your reviews until you fix it.

**Set aside.** Done with a deck, or not in the mood for it? Above its cards, under its name, the deck says whether it's in your reviews. Set Aside, beside its Actions menu, takes its cards out of them, keeping their progress, and Put Back brings them back where they were.

## Your cards stay yours

Ficha has no account and no tracking, and it makes no network connections of its own. Your cards are kept on your Mac. When you turn on sync, in Settings' Sync tab, they, or only those in the decks you choose, also go to your private iCloud, which the developer can't see. Ficha backs them up on its own, once a day unless you pick another frequency, in a folder next to them, and Settings' Advanced tab lists the copies and restores any of them. There's no AI inside the app either: an AI sees your cards only if you give them to it, and its cards come in only when you let it run Ficha's command-line tool on your Mac, or when you open a deck's `.ficha` file it made.

---

To build and run Ficha from its source, see [the development guide](docs/development.md).
