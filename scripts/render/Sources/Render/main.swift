import AVFoundation
import AppKit
import Carbon.HIToolbox
import FichaCore
import FichaData
import SQLite3
import SwiftUI

// Draws one of the app's windows as a PNG, with Ficha Dev's sample cards,
// without showing anything on screen: `make render ARGS="cards --dark"`. The
// window goes below the desktop picture, where macOS still draws it but nobody
// sees it and nothing takes the mouse or the keyboard; the tool clicks, presses
// keys and types in it where it's told, as Lucas would, and takes its picture
// with `screencapture`. `docs/development.md` explains how to use it.
//
// This file shares its module with `App/`'s files, which the target compiles
// through `Sources/Render/App`, so a top-level name here that `App/` also uses
// breaks the build, even when `App/`'s is `private`: in #116, a `modifierNames`
// table here broke the file of a shortcut #540 removed. Give what you add at
// the top level a name of its own.

/// A window the tool can draw, by the name its arguments give it, which the
/// usage lists.
enum Window: String, CaseIterable {
    /// The Cards window as it opens, on Default, the first deck of the queue
    /// new cards come from, with its four cards as tiles: petricor, which
    /// Lucas met, and the three made by hand, the flag's picture first. The
    /// bar above them says "In your reviews", after a green dot, under the
    /// deck's name, and beside it when its next card comes, as the sample
    /// has it (#691), with Set Aside beside the Actions menu (#665).
    case cards
    /// The Cards window on the sample's graduated card that waits longest,
    /// selected in its deck, its detail saying in words when it's back, on a
    /// later day, and how many times it was seen, with Details closed.
    case cardsCard = "cards-card"
    /// The same with Details open and its detail scrolled to its end, below
    /// its interval, due time, stability, difficulty and retrievability, when
    /// it was last seen, its reviews and when it was made: its review log, in
    /// a chart and in full.
    case cardsCardDetails = "cards-card-details"
    /// The Cards window on a sample card forgotten hundreds of times, its
    /// log of 350 entries made by hand, as Lucas's simulated reviews forgot
    /// one 342 times, with Details open and its detail scrolled to its end:
    /// its chart and list of its latest 20 entries alone, and under them
    /// "Latest 20 of 350" with Show More (#696).
    case cardsLongLog = "cards-long-log"
    /// The same once Show More was pressed, as the tool's clicks press no
    /// button: its latest 40 entries, "Latest 40 of 350" and Show More.
    case cardsLongLogMore = "cards-long-log-more"
    /// The Cards window with no cards at all, as a new user's opens: it
    /// offers New Card and Open Deck… in plain sight, and its
    /// sidebar's Ficha's Decks section lists the eight by folder, read from
    /// the repo's `App/FichaDecks/`.
    case cardsEmpty = "cards-empty"
    /// The Cards window on Recetas, a deck with no card the tool makes beside
    /// the sample's: "No cards in Recetas", "Add its first card." and New
    /// Card, prominent, with Import Cards… beside it (#674), in the grid's
    /// place, and at the sidebar's foot, under New Deck… and New Folder…, the
    /// row Open Deck… with ⌘O (#660).
    case cardsEmptyDeck = "cards-empty-deck"
    /// The Cards window on Idiomas › Español, a deck in the folder Idiomas,
    /// with its own color and emoji (`giveSampleDecksLooks(in:)`), its bar
    /// showing its name as a path, "Idiomas › Español", whose Idiomas is a
    /// link, in the accent color, which chooses the folder (#699).
    case cardsDeckInFolder = "cards-deck-in-folder"
    /// The Cards window on Idiomas › Español with Import Cards…'s sheet over
    /// it, as the deck's menu opens it, which the tool can't open (#674): its
    /// title, the box a file is dropped on, Choose File…, Paste with ⌘V, and
    /// Import 0 Cards, off.
    case cardsImport = "cards-import"
    /// The same once the sheet read a CSV file the tool writes in its
    /// scratch home, palabras.csv, as Choose File… would give it, since the
    /// tool can't drive the open panel: its row of titles, Palabra and
    /// Significado, left out, as First row is titles guessed; its cards as
    /// tiles, the first chosen and shown whole, one the sample cards already
    /// have dimmed, with "You already have it"; "5 cards in palabras.csv",
    /// "4 new · 1 you already have", the deck's finish date, one line left
    /// out, and Import 4 Cards.
    case cardsImportPreview = "cards-import-preview"
    /// The same with Swap front and back ticked: each card's meaning on its
    /// front.
    case cardsImportSwapped = "cards-import-swapped"
    /// The Cards window on the folder Idiomas, which holds three of the
    /// decks the sample's cards sit in, with its sidebar's Your Decks
    /// section: Default first, then every deck with cards in the reviews in
    /// the order of the queue new cards come from, the rest after them and
    /// those set aside last, a folder where its first deck would be, one
    /// level, with its decks under it by their names past it, as Español ›
    /// Rioplatense; each deck with how many of its cards are due, Idiomas ›
    /// Español and Ciencias › Naturales with a color and an emoji of their
    /// own, which no other deck shows; Ciencias and Humanidades closed, so
    /// that the deck Sociedad shows, set aside and grayed, beside the folder
    /// Sociedad, whose deck isn't (ADR 0052); and two of the folder's cards
    /// selected, from two of its decks, which `--key cmd+d` asks to move in
    /// the Change Deck sheet.
    case cardsDecks = "cards-decks"
    /// The Cards window on Idiomas › Español, with the question Delete… in
    /// its menu asks, which the tool can't open, counting the cards it
    /// deletes, the deck's alone.
    case cardsDeleteDeck = "cards-delete-deck"
    /// The Cards window on Idiomas › Español with the card form on a new
    /// card, which starts in that deck, the focus in its front: its Deck
    /// field, the formatting bar, front and back and Both ways, with no
    /// type, no tags and no source (#538, #607).
    case cardsNewCard = "cards-new-card"
    /// The Cards window on Idiomas › Español with the card form on a new
    /// card, which starts in that deck, and the New Deck sheet that New Deck…
    /// in the form's Deck field opens, which the tool can't open, over it,
    /// the focus in its name field.
    case cardsNewDeck = "cards-new-deck"
    /// The Cards window with How fast? over it, once Open Deck… read a deck's
    /// `.ficha` with three cards of Arte, a deck the sample cards don't have,
    /// which would come in last, behind the decks they're meeting: each pace
    /// with when Arte's all met, where it goes in the queue, and Put it first.
    case cardsHowFast = "cards-how-fast"
    /// The Cards window with the New Deck sheet over it, as New Deck… in the
    /// sidebar opens it, which the tool can't press (#662): its name field,
    /// with the focus, where the new deck goes in the queue, after the decks
    /// with new cards the sample cards are meeting, Put it first, and
    /// Create, off while the name is blank.
    case cardsSidebarNewDeck = "cards-sidebar-new-deck"
    /// The Cards window with How fast? over it, once Add Deck… on Pinturas,
    /// one of Ficha's decks, which the sidebar's Ficha's Decks section
    /// listed, read from the repo's `App/FichaDecks/`: "One pace for all your
    /// decks." under its title, each pace's finish date, where the deck goes
    /// in the queue, behind the decks the sample cards are meeting, and Put
    /// it first (#662).
    case cardsHowFastFichaDeck = "cards-how-fast-ficha-deck"
    /// The Cards window with How fast? over it, once Open Deck… read a
    /// deck's `.ficha` the tool writes in its scratch home, Capitales.ficha,
    /// as another Ficha shares one, with its emoji and five cards, which the
    /// tool can't choose in the open panel: "5 cards · from
    /// Capitales.ficha", the deck coming in last, behind the decks the sample
    /// cards are meeting, with each pace's finish date, where it goes in the
    /// queue, and Put it first.
    case cardsHowFastDeckFile = "cards-how-fast-deck-file"
    /// The Cards window with How fast? over it, once Add Deck… on Flores de
    /// florería, one of Ficha's decks, which the sidebar's Ficha's Decks
    /// section listed, read from the repo's `App/FichaDecks/`, asked it after
    /// the deck's cards came into the tool's engine, as iCloud brings them
    /// from another Mac where the user added it (#641): none of its cards
    /// would come in, so "You already have all 30 cards", never "0 cards",
    /// with the paces.
    case cardsHowFastAlreadyYours = "cards-how-fast-already-yours"
    /// A deck's menu in the Cards window, Idiomas › Español's, as its row's
    /// context menu in the sidebar and the Actions menu above the grid hold
    /// it, its content drawn in a window, since the tool can't open the menu:
    /// only the deck's own actions, Move to Folder ▸, Description…, Import
    /// Cards… (#674) and Share Deck… among them, with neither New Deck… nor Open Deck… (#606, ADR
    /// 0052).
    case cardsDeckMenu = "cards-deck-menu"
    /// The Cards window on the folder Idiomas with the New Folder sheet over
    /// it, which New Folder… opens, whose button the tool's clicks don't
    /// press: the folder's name field, which has the focus, and its first
    /// deck's (ADR 0052).
    case cardsNewFolder = "cards-new-folder"
    /// The Cards window on the folder Idiomas with the rename sheet over it,
    /// which the folder's Rename… opens, which the tool can't open, its field
    /// on the folder's name.
    case cardsRenameFolder = "cards-rename-folder"
    /// The Cards window on the folder Idiomas with the question its Delete
    /// Folder… asks, which the tool can't open: its decks leave it, deleting
    /// none.
    case cardsDeleteFolder = "cards-delete-folder"
    /// A folder's menu in the Cards window, Idiomas', as its row's context
    /// menu in the sidebar and the Actions menu above the grid hold it, its
    /// content drawn in a window, as `cards-deck-menu` draws a deck's:
    /// Rename… and Delete Folder… (ADR 0052).
    case cardsFolderMenu = "cards-folder-menu"
    /// The Cards window on Pinturas, one of Ficha's decks, in its folder Arte
    /// argentino, which the tool adds to the sample cards from the repo's
    /// `App/FichaDecks/`: its description, from its `deck.json`, in the bar
    /// above its cards.
    case cardsDeckDescription = "cards-deck-description"
    /// The same once Description… in its menu, which the tool can't open,
    /// opened the field in the description's place, with Cancel and Done.
    case cardsDescriptionField = "cards-description-field"
    /// The Cards window on Default once the Set Aside button above its
    /// cards, which the tool's clicks don't press, set it aside, as `cards`
    /// opens on it while it's in the reviews: "Set aside" in gray under its
    /// name, Put Back, prominent, beside the Actions menu, and the line that
    /// says Ficha doesn't show its cards and keeps their progress (#665),
    /// with no next card (#691).
    case cardsDeckSetAside = "cards-deck-set-aside"
    /// The Cards window on Palabras lindas, one of Ficha's decks, which its
    /// sidebar's Ficha's Decks section lists after Your Decks under its
    /// folder, Palabras, with the other seven under theirs, all eight read
    /// from the repo's `App/FichaDecks/`, its sidebar
    /// scrolled to the deck's row: its emoji, its name and how many cards it
    /// brings in the grid's place, with Add Deck…, which `--key return` asks
    /// How fast? for, and under them all its cards as tiles, in its file's
    /// order, with no dot (#598), each word in Serif, and the first chosen,
    /// and shown whole in the detail's, with its formatting (#644): the word
    /// in Serif, and its back, what it means, then where it comes from in
    /// italics.
    case cardsFichaDeckWords = "cards-ficha-deck-words"
    /// The same on Pinturas, with its description under its name, whose
    /// tiles are paintings, each whole on its 4:3 ground, and the first
    /// chosen: its front the painting with "¿Qué cuadro es?" under it, and
    /// its back the painting's title, in bold, painter, year and museum, and
    /// its credit, small and gray.
    case cardsFichaDeckPicture = "cards-ficha-deck-picture"
    /// The same on Flores de Argentina (#644), whose tiles are photos of
    /// flowers, all 4:3, and the first chosen, the ceibo: its front its photo
    /// with "¿Qué flor es?" under it, small and gray, and its back the
    /// flower's name in bold, its scientific name in green italics, a line
    /// about it and the photo's credit, small and gray.
    case cardsFichaDeckFlower = "cards-ficha-deck-flower"
    /// The Cards window on Arte argentino, one of Ficha's folders, which its
    /// sidebar's Ficha's Decks section lists by folder, each folder with a
    /// disclosure, open, Finder's folder symbol and its first deck's emoji
    /// before its name, and its decks under it, all eight read from the
    /// repo's `App/FichaDecks/`, its sidebar scrolled to the folder's row
    /// (#645): its name in the grid's place, with "2 decks · " and the cards
    /// of Pinturas and Esculturas, which the sample cards haven't added, Add
    /// All…, which `--key return` asks How fast? for, and its two decks as
    /// tiles, each with its emoji, name and cards.
    case cardsFichaFolder = "cards-ficha-folder"
    /// The same with How fast? over it, once Add All… on Arte argentino:
    /// "Arte argentino · 2 decks · " and its cards, one pace for all decks, each
    /// pace's finish date, the folder's last deck's, behind the decks the
    /// sample cards are meeting, where its decks go in the queue, and Put it
    /// first.
    case cardsHowFastFichaFolder = "cards-how-fast-ficha-folder"
    /// Settings, on its Advanced tab, scrolled to its foot, where Backups
    /// shows, as "Last backup failed" in the menu opens it, with Back up's
    /// and Backups to keep's ⓘ (#710).
    case backups
    /// The same once a backup failed.
    case backupsFailed = "backups-failed"
    /// Settings, on its Pace tab, at Steady, on the sample cards, with the
    /// line that says one pace is for all decks under How fast? (#662), its
    /// paces and the queue of decks new cards come from, with an ⓘ on How
    /// fast?'s heading and on Up next's (#709).
    case pace
    /// Settings, on its Interruptions tab, with When Ficha shows up and
    /// Hold appearances back during, a line under each setting's name but
    /// Meetings' and Videos', which say theirs (#663).
    case interruptions
    /// The same with active hours from 20:00 to 3:00, which End at says are
    /// the next day's, whole in the bar of Ficha's day, from 4:00 to 4:00.
    case interruptionsNight = "interruptions-night"
    /// The same from 22:00 to 6:00, which pass the start of Ficha's day: the
    /// bar shows them split at its ends, with the warning and the button that
    /// starts the day at 6:00.
    case interruptionsPastTheDay = "interruptions-past-the-day"
    /// Settings, on its Panel tab, with The review panel's three rows, each
    /// with its ⓘ and its line, Take the keyboard's saying what Once you're
    /// idle does, and the section's footer (#663, #709).
    case settingsPanel = "settings-panel"
    /// Settings, on its Advanced tab, at its top, with the settings that
    /// decide progress in the database not Ficha's: the learning and
    /// relearning steps, the desired retention, the longest interval, Next
    /// day starts at, at 5:00, and the forgotten-often count, each with its
    /// ⓘ, the steps' on their headings (#710).
    case advanced
    /// The same scrolled to its foot, with the button that opens
    /// Diagnostics.
    case advancedFoot = "advanced-foot"
    /// Settings, on its Sync tab, once the Mac synced, with its settings'
    /// ⓘs (#711).
    case sync
    /// Settings, on its Sync tab, on a Mac signed out of iCloud.
    case syncNoAccount = "sync-no-account"
    /// Settings, on its Sync tab, while iCloud is full.
    case syncFull = "sync-full"
    /// Settings, on its Sync tab, once the user turned sync off, with 800 MB
    /// of images and sounds for turning it on to send.
    case syncOff = "sync-off"
    /// Settings, on its Sync tab, once the user deleted Ficha's data in
    /// iCloud's settings, which turned sync off.
    case syncPurged = "sync-purged"
    /// Settings, on its Sync tab, once the user restored a copy, which
    /// turned sync off.
    case syncRestored = "sync-restored"
    /// Settings, on its Sync tab, once the Mac synced only the cards in the
    /// decks the user chose, among every deck, each alone: Ciencias ›
    /// Naturales and Idiomas › Español, and not Idiomas › Español ›
    /// Rioplatense, whose name starts with its (ADR 0052).
    case syncChosenDecks = "sync-chosen-decks"
    /// Settings, on its Sync tab, off since the Mac held cards before it ever
    /// synced, as the update that brought selective sync leaves Lucas's.
    case syncFirst = "sync-first"
    /// The menu under Ficha's icon while iCloud is full, its content drawn in
    /// a window, since the tool can't open the menu offscreen, with no line
    /// on the next card, since cards wait.
    case menuICloudFull = "menu-icloud-full"
    /// The menu's content, drawn as `menu-icloud-full` draws it, at 9:00 on
    /// a Mac whose only card, met then, is due at 10:00, so no card waits:
    /// "Next card around 10:00" at its top, in the Mac's time format, above
    /// Review now (#601).
    case menuNextCard = "menu-next-card"
    /// The same at 21:00 on a Mac with three new cards, whose first two
    /// were met, Easy, the day's two new cards, so the third waits for
    /// Ficha's next day: "That's all for today" at its top, and the line of
    /// the deck in progress, with the third's deck (#601).
    case menuAllForToday = "menu-all-for-today"
    /// The same on a new user's Mac, with no cards, at 9:00, so no
    /// appearance is planned until the user adds some: "That's all for now"
    /// at its top (#601).
    case menuAllForNow = "menu-all-for-now"
    /// Settings, on its General tab, in Ficha Dev, which never starts at
    /// login, an ⓘ after each setting's name (#709), with About at its foot,
    /// and Photo credits… there.
    case general
    /// The list Photo credits… opens over Settings, in a window of its own,
    /// since the tool can't open the sheet: every photo of Ficha's decks,
    /// read from the repo's `App/FichaDecks/`, by deck, with its card, its
    /// author, its license and its links (#610).
    case photoCredits = "photo-credits"
    /// The content of the popover a setting's ⓘ opens (ADR 0062), in a
    /// window of its own, since the tool keeps no popover open: the
    /// setting's animation, which `--setting` names, at the moment of its
    /// loop `--frame` gives, or 1.5 seconds in, and under it its line, on
    /// the sample cards' settings, Ficha's defaults, and a new install's
    /// other values, but the count beside the icon, which Show how many
    /// cards are due's picture shows on, since that's what it's about.
    case settingAnimation = "setting-animation"
    /// The same at Reduce Motion's still frame, which the tool draws without
    /// turning the setting on.
    case settingAnimationStill = "setting-animation-still"
    /// The Welcome page the real Ficha shows the first time it opens on a
    /// Mac, on its first step (#597), 732 by 590 points at 100%, as each of
    /// the page's windows is, grown with `--size` up to the largest size
    /// that fits the tool's screen (`CardSize.largestFitting(_:within:)`),
    /// or the tool stops and says which step isn't (#639, ADR 0056): its
    /// animation, 660 by 300 at 100%, at its first frame, the storm and
    /// the strip like the menu bar with Ficha's icon, the panel still up in
    /// it, or at the time `--frame` gives, which names the PNG, under it
    /// "Welcome to Ficha", what Ficha is and how it works, naming FSRS, and,
    /// smaller, where to look for Ficha's icon, which the sentence draws
    /// (#638), and Next, which `--key return` presses, on to Ficha's decks.
    case welcome
    /// The same with the animation at Reduce Motion's still frame, the card
    /// in the panel, nothing pressed, which the tool draws without turning
    /// the setting on.
    case welcomeStill = "welcome-still"
    /// The Welcome page's second step, what each answer does (#664): "Your
    /// answer sets when a card comes back", on the storm a line of time whose
    /// stops say now and each span the scheduler gives a new card at a new
    /// install's settings, rounded to its word, the card hopping along it
    /// with its line under it, and the review panel's three buttons, at 4.5
    /// seconds into its loop, the second Got it's hop, or at the time
    /// `--frame` gives, which names the PNG; under it what the three buttons
    /// do, and Back, which `--key escape` presses, back to the animation, and
    /// Next, which `--key return` presses, on to Ficha's decks.
    case welcomeAnswers = "welcome-answers"
    /// The same drawn still, as with Reduce Motion, which the tool draws
    /// without turning the setting on: the line of time, the card at now,
    /// and each answer's line with its arrow.
    case welcomeAnswersStill = "welcome-answers-still"
    /// The Welcome page past its animation and what each answer does: "What do you want to
    /// remember?", "These decks come with Ficha, ready to start. Pick a
    /// category, or make your own deck." (#638, #651), with the folders of
    /// Ficha's decks, read from the repo's `App/FichaDecks/`, as tiles, two a
    /// row, Flores, Arte argentino and Palabras, each with its decks' emoji,
    /// its name and how many decks and cards it brings, as Flores' "3 decks
    /// · 90 cards", then Make my own deck, Skip, and Next, off until a pick.
    case welcomeDecks = "welcome-decks"
    /// The same once Flores de florería's cards came into the tool's
    /// engine while the page was open, as iCloud brings them from another
    /// Mac where the user added it, and the page offered Ficha's decks again,
    /// as the app's change to the cards has it do (#641): Flores' tile with
    /// two decks and their cards, and under the tiles "You already have
    /// Flores de florería.".
    case welcomeDecksAlreadyYours = "welcome-decks-already-yours"
    /// The Welcome page's folders once every one of Ficha's decks was the
    /// user's when it opened, as another Mac brought them (#651): "What do
    /// you want to remember?", "Pick a category, or make your own deck.",
    /// and Make my own deck as the one tile, Skip, and Next, off.
    case welcomeDecksNone = "welcome-decks-none"
    /// The Welcome page's folders once Make my own deck was picked and
    /// named Mis palabras (#651): its tile picked, the name field under the
    /// tiles, and Next on, which `--key return` presses, on to How fast?.
    case welcomeOwnDeck = "welcome-own-deck"
    /// The Welcome page's folder Flores, which its tile opens, since the
    /// tool's clicks don't press buttons (#651): "Flores", "Pick your first
    /// deck. The others wait in the Cards window, for whenever you want
    /// them.", its three decks as tiles, each with its emoji, name,
    /// description, how many cards it brings and Preview…, Flores de
    /// Argentina picked, and Back, which `--key escape` presses, back to the
    /// folders with nothing picked, and Next, which `--key return` presses,
    /// on to How fast?.
    case welcomeFolder = "welcome-folder"
    /// The Welcome page on How fast? when macOS already starts the real Ficha
    /// at login, once Make my own deck was picked and named Mis palabras,
    /// with "One pace for all your decks. Changing it here changes it for all
    /// of them." under its title (#662): its Continue makes the deck and ends
    /// the page, since no question is left to ask and no Shall we begin?
    /// follows the user's own deck.
    case welcomeOneButton = "welcome-one-button"
    /// The Welcome page on How fast?, once Palabras lindas was picked: its
    /// emoji, name and "N cards · one of Ficha's decks", "One pace for all
    /// your decks. Changing it here changes it for all of them." under its
    /// title (#662), the three paces, each with when the deck's all met, the
    /// hint that Settings' Pace tab changes it, and Back and Next, which
    /// `--key return` presses, on to whether Ficha opens at login.
    case welcomeHowFast = "welcome-how-fast"
    /// The Welcome page past How fast?, once Flores de florería was
    /// picked and Next went on: "Open Ficha when you log in?", under it that
    /// Ficha shows cards only while it's open and that Settings changes it,
    /// and Not Now, which `--key escape` presses, and Open at Login, which
    /// `--key return` presses, each printing that the app keeps the answer at
    /// once, on to Shall we begin?.
    case welcomeLogin = "welcome-login"
    /// The Welcome page's preview of Flores de florería, in the page in
    /// place of the folder Flores' decks, which Preview… on the deck's tile
    /// opens, since the
    /// tool's clicks don't press buttons (#598, #640): the deck's emoji and
    /// name, and its count of cards, at the top; its cards as tiles at the
    /// leading side, a dozen in view, and its first card, chosen as the
    /// preview opens, shown whole at the trailing side, with its formatting
    /// (#644): "¿Qué flor es?" small and gray under its photo, and its back
    /// the flower's name in bold, its scientific name in green italics, its
    /// line and its credit, small and gray; from which `--key down` chooses
    /// the card below it, since the grid takes the keyboard as the preview
    /// opens; and Done, which `--key escape` presses, back to the folder's
    /// decks with nothing picked, and Pick This Deck, which `--key return`
    /// presses, back to them with Flores de florería picked.
    case welcomePreview = "welcome-preview"
    /// The same on Pinturas, with the card that draws tallest at the
    /// trailing side chosen, by its picture and its text, which the tool
    /// works out from the sizes of the file's images and the lines of the
    /// cards' text at the card's width, with their formatting, as the card
    /// lays them out (`tallestCard(in:)`, #644): a painting on its 4:3
    /// ground, at the most the preview's 200 points tall, whose question and
    /// back take the most height under it, so the picture shows whether the
    /// deck's tallest card fits whole at the trailing side without scrolling
    /// (#640).
    case welcomePreviewTallest = "welcome-preview-tallest"
    /// The Welcome page's last step, once Flores de florería was picked
    /// and Not Now answered, which added it to the tool's engine (#597):
    /// "Shall we begin?", "Your first card from Flores de florería is
    /// ready.", and Later, which `--key escape` presses, and Show Me a Card,
    /// which `--key return` presses, each printing what the app does then.
    case welcomeBegin = "welcome-begin"
    /// The Diagnostics window, while a Focus holds appearances back, once it
    /// held one back.
    case diagnostics
    /// The Cards window on Statistics with All Decks chosen, as ⌘2 shows it
    /// and the sidebar's All Decks is chosen (ADR 0060, ADR 0062), on the sample cards' twelve
    /// days of reviews, which the tool makes as it loads them
    /// (`sampleEngine(at:)`), and the cards it forgets on their last day
    /// (`statisticsEngine()`): no switch in the toolbar, All Decks first in
    /// the sidebar, no search field or New Card, All Decks' bar, its name
    /// and Cards, tinted blue (#698), the four numbers, cards seen, answers, remembered
    /// and days (#675), the calendar of this year under them, January to
    /// December, green on the days with answers and fainter on the days to
    /// come (#686), and Hardest cards under it, the five forgotten most,
    /// with Show All, beside "No card selected" (#683). `--key cmd+1` shows
    /// the Cards view, as ⌘1 does, on the deck chosen before.
    case statistics
    /// The same on Idiomas › Español, as its bar's Statistics shows it: the
    /// deck's bar above the numbers, its name the path "All Decks › Idiomas
    /// › Español" (#699), with Cards, blue, where Statistics was (#698), and
    /// the deck's own numbers and days (#690).
    case statisticsDeck = "statistics-deck"
    /// The same on the folder Idiomas: its bar, "All Decks › Idiomas", with
    /// Cards, and the sum of its decks' cards, each once.
    case statisticsFolder = "statistics-folder"
    /// The same on Idiomas › Español once the Set Aside button, which the
    /// tool's clicks don't press, set it aside: Cards, tinted blue, beside
    /// Put Back, prominent and blue (#698).
    case statisticsSetAside = "statistics-set-aside"
    /// The same on the sample cards with no review yet, as a new user's:
    /// zeros, a dash for remembered, "These fill in as you answer cards."
    /// under them, every day of the calendar gray, and "Nothing forgotten
    /// yet." under Hardest cards.
    case statisticsEmpty = "statistics-empty"
    /// Statistics as `statistics` draws it, with the first of Hardest cards
    /// chosen, shown beside them as the Cards view's detail shows its own,
    /// with its actions, Edit (⌘L) first (#688), which `--key cmd+l` edits
    /// there, in half the width they share, as before any drag of the
    /// divider between them (#700).
    case statisticsCard = "statistics-card"
    /// The same in a window `widerBy` wider than the Cards window's first
    /// width, within its screen, since the tool sets no window's width and
    /// can't drag: the card's place still half of it (#700).
    case statisticsCardWide = "statistics-card-wide"
    /// Statistics on All Decks once Show All showed the list of every card
    /// in its place, with Back above it: a row a card, its front's small
    /// picture and its name, its deck, Seen, Forgot and when it's back,
    /// sorted by Forgot, the most first, as it opens. `--click` on a
    /// column's header sorts it by that column, as a click there does, and
    /// again the other way (#683).
    case statisticsList = "statistics-list"
    /// The same on Idiomas › Español: that deck's cards alone, and no Deck
    /// column, which the list shows in All Decks and a folder alone.
    case statisticsListDeck = "statistics-list-deck"
    /// The same on All Decks with the sample's card with a picture on each
    /// side chosen, shown beside the list as the Cards view's detail shows
    /// it, both its pictures with it, in a third of the width they share,
    /// as before any drag of the divider between them (#700), and the
    /// list's five columns whole, Back in its short words, "Today 3:00 PM"
    /// or "Sep 27, 2028" (#705).
    case statisticsListCard = "statistics-list-card"
    /// The same in a window `widerBy` wider, as `statistics-card-wide`.
    case statisticsListCardWide = "statistics-list-card-wide"
    /// Statistics on All Decks, as `statistics` draws it, on the cards
    /// `cards-long-log` draws, with that card chosen, first in Hardest
    /// cards, Details open and the detail scrolled to its end: its latest 20
    /// entries, "Latest 20 of 350" and Show More (#696).
    case statisticsLongLog = "statistics-long-log"
    /// The review panel on a new card, alone, drawn on a gradient in a
    /// window, since the panel's own has nothing behind its Liquid Glass below
    /// the desktop picture. `--key space` flips it, showing its three buttons
    /// as a new card's first review names them, New to me, Kind of and Knew
    /// it.
    case panelCard = "panel-card"
    /// The same on the sample's graduated card that waits longest, once it's
    /// due, which `--key space` flips, showing its three buttons, Forgot, Kind
    /// of and Got it.
    case panelReview = "panel-review"
    /// The review panel done, as `panel-card` draws it, once its one card,
    /// the only one of Arte, a deck the tool adds to the sample and puts
    /// first in the queue new cards come from, was met, at 17:00 on the
    /// sample's last day: See more?, with more of the sample's cards to bring,
    /// and under what it says "Next card around 17:30.", since the day's
    /// second new card, the sample deck's, may come once the separation
    /// passed, and "You've met them all", with the sample's deck next in the
    /// queue (#601).
    case panelMetThemAll = "panel-met-them-all"
    /// The same at 9:00 on a new user's Mac, whose only cards are Arte's
    /// one, so nothing waits in the queue once it's met: "Next card around
    /// 13:00.", when Arte's card, met Got it, is due on its second learning
    /// step, and "Nothing waits in the queue. Another of Ficha's decks?",
    /// with a button for Flores de Argentina, the first of them, which the
    /// panel reads from the repo's `App/FichaDecks/` (#601, #644).
    case panelMetThemAllOffer = "panel-met-them-all-offer"
    /// The review panel at its plain end, as `panel-card` draws it, on a Mac
    /// whose only card, met at 9:00, it brought due at 10:00 and was
    /// answered Got it, so it's due again at 14:00: "Next card around
    /// 14:00.", in the Mac's time format, with Done on Space and Return
    /// alone, with no See more and no "You've met them all" (#602, #601).
    case panelDone = "panel-done"
    /// The same at 21:00, on a Mac whose three new cards' first two it
    /// brought and were answered Easy, the day's two new cards, so the third
    /// waits for Ficha's next day: "That's all for today.", with "More
    /// tomorrow, from 9:00." under it (#601).
    case panelDoneTomorrow = "panel-done-tomorrow"
    /// The review panel at its plain end, as `panel-done` draws it, on the
    /// same Mac, once its only card, which the panel brought due at 10:00,
    /// was answered Easy, which takes it out of its learning steps, due two
    /// days later at least, past Ficha's next day, with no new card left:
    /// "That's all for today." alone, with no "You've met them all", since a
    /// review meets no deck in full (#601).
    case panelDoneNotToday = "panel-done-not-today"
    /// The review panel at its plain end, as `panel-done` draws it, on the
    /// same Mac, once its only card, which the panel brought due at 10:00,
    /// was set aside from the panel's ⋯ menu, so no appearance is planned
    /// until the user does something: "That's all for now." (#601).
    case panelDoneAllForNow = "panel-done-all-for-now"
    /// The review panel done, as `panel-card` draws it, on a Mac back from
    /// thirteen weeks away, with 78 cards due, once an appearance brought
    /// the last of the day's 20 reviews: "See more?", with "That's today's
    /// 20. 58 more are waiting.", and under it "That's all for today." with
    /// "More tomorrow, from 9:00." (#580, #601).
    case panelWaiting = "panel-waiting"
    /// The same once the day's 20 were reviewed, as review now opens it,
    /// with no card: "Today's 20 are done." and "58 more are waiting.", with
    /// See more (#580).
    case panelReviewNowWaiting = "panel-review-now-waiting"
    /// The Cards window with a sample card that goes both ways selected, its
    /// back-first way answered Forgot and then Got it, its Details open and its
    /// detail scrolled to its end, below both ways' interval, due time,
    /// stability, difficulty and retrievability: the control over its chart
    /// on Front first, and the chart and list of that way's entries alone,
    /// with no dashed line and no badge, above the key, in the panel's
    /// answers (#687, #697).
    case cardsBothWays = "cards-both-ways"
    /// The same once the control shows Back first, as the tool's clicks
    /// press no button: the back-first way's two entries alone (#697).
    case cardsBothWaysBackFirst = "cards-both-ways-back-first"
    /// The review panel on a new card in Arabic, which the tool adds to the
    /// sample, as `panel-card` draws it: its text reads, and is aligned, right
    /// to left, in a window that reads left to right. `--key space` flips it.
    case panelArabic = "panel-arabic"
    /// The Cards window on Default with that card in Arabic selected, the
    /// last of its tiles, its detail showing it, which `--key cmd+l` edits
    /// in the detail's fields.
    case cardsArabic = "cards-arabic"
    /// The review panel on a new card with formatting, which the tool adds
    /// to the sample cards (#621): its front in Serif at Title, bold, and in
    /// italics, and, once `--key space` flips it, its back, a numbered list
    /// in four colors, lightened in dark mode, and a line in Mono and in
    /// Small.
    case panelFormatted = "panel-formatted"
    /// The review panel on the first card of Flores de Argentina, one of
    /// Ficha's decks, which the tool adds to the sample cards from the repo's
    /// `App/FichaDecks/` (#644): the ceibo, its photo with "¿Qué flor es?",
    /// small and gray, under it, which `--key space` flips to its back: the
    /// name in bold at Title, the scientific name in green italics, its line,
    /// and the photo's credit, small, gray and in italics.
    case panelFichaDeckFlower = "panel-ficha-deck-flower"
    /// The same on Pinturas' first painting, whole on its 4:3 ground, with
    /// "¿Qué cuadro es?", and its back's title, painter, year and museum.
    case panelFichaDeckPainting = "panel-ficha-deck-painting"
    /// The same on Esculturas' first sculpture, with "¿Qué escultura es?",
    /// and its back's title, sculptor, year and where it stands.
    case panelFichaDeckSculpture = "panel-ficha-deck-sculpture"
    /// The same on Lunfardo's first word, in Serif at Title, and its back,
    /// what it means, then where it comes from in italics.
    case panelFichaDeckLunfardo = "panel-ficha-deck-lunfardo"
    /// The Cards window on Default with that card selected, the last of its
    /// tiles, which shows its front's formatting, centered, its detail
    /// showing both sides', which `--key cmd+l` edits in the editor, with the
    /// formatting bar.
    case cardsFormatted = "cards-formatted"
    /// The Cards window on Default with the card form on a new card whose
    /// front and back hold that card's text and formatting, as the bar makes
    /// them, the focus in its front, under the formatting bar.
    case cardsNewCardFormatted = "cards-new-card-formatted"
    /// The review panel on a new card with a picture on each side, which the
    /// tool adds to the sample cards, as `panel-card` draws it: on its front,
    /// Argentina's flag hung upright, a narrow picture, centered in the
    /// panel's width, above its question, at the leading edge, which
    /// `--key space` flips to its back, the Sun of May, centered, above its
    /// answer (#642).
    case panelPicture = "panel-picture"
    /// The review panel on a new card whose front is a picture alone, that
    /// upright flag, centered, as a card of the user's own may be, which the
    /// tool adds to the sample cards (#642). `--key space` flips it.
    case panelPictureAlone = "panel-picture-alone"
    /// The Cards window on Default with that card with a picture on each
    /// side selected, the last of its tiles, its detail showing each
    /// picture centered above its side's text (#642), which `--key cmd+l`
    /// edits in the editor, whose wells hold each picture at their leading
    /// edge, beside its Remove button.
    case cardsPicture = "cards-picture"
    /// The Cards window on the deck of the sample's card set aside on its
    /// own, with that card selected: its tile dimmed, with an eye crossed out
    /// in its dot's place, the legend above the grid naming it, and its
    /// detail saying when it was set aside, with Put Back (#539).
    case cardsSetAside = "cards-set-aside"
    /// The Cards window on the deck of the sample's flagged card, with that
    /// card selected: its tile not dimmed, with its flag in its dot's place,
    /// the legend above the grid naming it, and its detail with Lucas's note
    /// on top and "Out of your reviews" (#540).
    case cardsFlagged = "cards-flagged"
    /// The Cards window on Idiomas › Español with the sample's card of
    /// serendipia selected, once the tool put it in Idiomas › Palabras
    /// prestadas too: its detail names both decks, its home first, and its
    /// actions offer Add to Deck… and Remove from This Deck (#622).
    case cardsTwoDecks = "cards-two-decks"
    /// The Cards window on Idiomas › Español with the sample's card of
    /// serendipia selected and the Change Deck sheet over it in its add
    /// mode, as Add to Deck… opens it: titled Add to Deck, on no deck, with
    /// Add off until one is chosen (#622).
    case cardsAddToDeck = "cards-add-to-deck"
    /// The Cards window on Idiomas › Español with the question Delete… in
    /// its menu asks, once the tool put the sample's card of serendipia in
    /// Idiomas › Palabras prestadas too: it counts the cards it deletes, in
    /// the deck alone, and says the one that stays in its other deck (#622).
    case cardsDeleteDeckStaying = "cards-delete-deck-staying"
}

extension Window {
    /// The review panel's windows on a card with a picture, which
    /// `--panel-tallest` draws growing up to a screen's share (ADR 0057).
    static let panelsWithATallest: [Window] = [
        .panelFichaDeckFlower, .panelFichaDeckPainting, .panelFichaDeckSculpture, .panelPicture, .panelPictureAlone,
    ]
}

/// The settings whose animation `setting-animation` draws, as `--setting`
/// names them (ADR 0062).
enum AnimatedSetting: String, CaseIterable {
    case meetings
    case videos
    case fullScreenApps = "full-screen-apps"
    case thenWait = "then-wait"
    case startAt = "start-at"
    case endAt = "end-at"
    case apart
    case cardsPerAppearance = "cards-per-appearance"
    case reviewsADay = "reviews-a-day"
    case bringAlong = "bring-along"
    case afterWaking = "after-waking"
    case startAtLogin = "start-at-login"
    case dueCount = "due-count"
    case size
    case howFast = "how-fast"
    case upNext = "up-next"
    case takeTheKeyboard = "take-the-keyboard"
    case idleFor = "idle-for"
    case closeWhenUntouched = "close-when-untouched"
    case learningSteps = "learning-steps"
    case relearningSteps = "relearning-steps"
    case desiredRetention = "desired-retention"
    case longestInterval = "longest-interval"
    case nextDayStartsAt = "next-day-starts-at"
    case offerToFlag = "offer-to-flag"
    case forgottenOftenAfter = "forgotten-often-after"
    case backUp = "back-up"
    case backupsToKeep = "backups-to-keep"
    case syncWithICloud = "sync-with-icloud"
    case cardsToSync = "cards-to-sync"
    case decksToSync = "decks-to-sync"

    /// Its row of Settings.
    var row: SettingsRow {
        switch self {
        case .meetings: .meetings
        case .videos: .videos
        case .fullScreenApps: .fullScreenApps
        case .thenWait: .waitAfterSuppression
        case .startAt: .activeHoursStart
        case .endAt: .activeHoursEnd
        case .apart: .separation
        case .cardsPerAppearance: .cardsPerAppearance
        case .reviewsADay: .reviewsADay
        case .bringAlong: .lookAhead
        case .afterWaking: .waitAfterWaking
        case .startAtLogin: .startAtLogin
        case .dueCount: .dueCountInMenuBar
        case .size: .size
        case .howFast: .pace
        case .upNext: .queue
        case .takeTheKeyboard: .takeTheKeyboard
        case .idleFor: .idleBeforeTakingTheKeyboard
        case .closeWhenUntouched: .closeWhenUntouched
        case .learningSteps: .learningSteps
        case .relearningSteps: .relearningSteps
        case .desiredRetention: .desiredRetention
        case .longestInterval: .longestInterval
        case .nextDayStartsAt: .nextDayStartsAt
        case .offerToFlag: .offerToFlag
        case .forgottenOftenAfter: .forgottenOftenAfter
        case .backUp: .backupFrequency
        case .backupsToKeep: .backupsKept
        case .syncWithICloud: .syncWithICloud
        case .cardsToSync: .cardsToSync
        case .decksToSync: .decksToSync
        }
    }
}

/// What the tool was asked to draw.
struct Request {
    var window: Window?
    var isDark = false
    /// The seconds into the Welcome page's animation `welcome` or
    /// `welcome-answers` draws it at, `--frame`'s, or nil for the window's
    /// own.
    var frame: Double?
    /// The app's size the window draws at, `--size`'s (ADR 0056).
    var size = CardSize.normal
    /// The setting whose animation `setting-animation` draws, `--setting`'s.
    var setting: AnimatedSetting?
    /// The tallest the review panel grows, `--panel-tallest`'s, as its window
    /// sets it by its screen in the app, or nil for none, where a card never
    /// scrolls and its picture is what the size asks (ADR 0057).
    var panelTallest: Int?
    /// What to do in the window before its picture, in order.
    var actions: [Action] = []
    /// Where the PNG goes.
    var output: URL?
}

/// Something the tool does in the window before its picture, as Lucas would.
enum Action: CustomStringConvertible {
    /// A click, with its modifier keys held down.
    case click(MouseClick)
    /// A key, pressed with its modifier keys held down.
    case key(KeyPress)
    /// Text, typed into what holds the focus.
    case type(String)
    /// A picture, copied to the tool's own pasteboard, for ⌘V to paste.
    case copyImage(SamplePicture)
    /// A sound file, copied to the tool's own pasteboard as Finder copies
    /// one, for ⌘V to paste.
    case copySound

    /// The action as its arguments ask for it, like `--key cmd+f`.
    var description: String {
        switch self {
        case .click(let mouseClick): "--click \(mouseClick.name)"
        case .key(let press): "--key \(press.name)"
        case .type(let text): "--type \"\(text)\""
        case .copyImage(let picture): "--copy-image \(picture.rawValue)"
        case .copySound: "--copy-sound"
        }
    }
}

/// Writes a tone to `file`, a WAV file, for the sample's card with a sound
/// and for `--copy-sound`, since the tool can't drag a file: an A, 440 Hz,
/// lasting `seconds`, at half its loudest.
func writeSampleTone(seconds: Double, to file: URL) throws {
    let frames = AVAudioFrameCount(44_100 * seconds)
    guard
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: 44_100, channels: 1, interleaved: false),
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
        let samples = buffer.floatChannelData
    else {
        throw RenderError(description: "Couldn't make the sample tone. \(whenMacOSRefuses)")
    }
    buffer.frameLength = frames
    for frame in 0..<Int(frames) {
        samples[0][frame] = Float(sin(2 * Double.pi * 440 * Double(frame) / 44_100) * 0.5)
    }
    // The file is written once it's let go, at the end of this scope.
    let wav = try AVAudioFile(
        forWriting: file,
        settings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
        ], commonFormat: .pcmFormatFloat32, interleaved: false)
    try wav.write(from: buffer)
}

/// The sample tone lasting `seconds`, added to `engine` as the Cards window
/// adds a sound dropped on a side: converted as every sound that comes in.
func addSampleTone(seconds: Double, to engine: Engine) async throws -> SoundName {
    let file = URL.temporaryDirectory.appending(path: "RenderTone-\(UUID().uuidString).wav")
    defer { try? FileManager.default.removeItem(at: file) }
    try writeSampleTone(seconds: seconds, to: file)
    return try await engine.addSound(Data(contentsOf: file), named: file.lastPathComponent)
}

/// What `work` returns, or throws, waited for on the main run loop. The
/// tool's top-level code stays synchronous, and doesn't await: awaiting
/// there would run all of it as one job of the main actor, during which
/// `wait(_:)` lets no other job of the main actor run, such as the window's
/// tasks, which read its cards.
func waitFor<Value>(_ work: @escaping () async throws -> Value) throws -> Value {
    let awaited = Awaited<Value>()
    Task {
        do {
            awaited.result = .success(try await work())
        } catch {
            awaited.result = .failure(error)
        }
    }
    while true {
        if let result = awaited.result {
            return try result.get()
        }
        RunLoop.main.run(until: Date.now.addingTimeInterval(0.05))
    }
}

/// What `waitFor(_:)` waits for, once it's there.
final class Awaited<Value> {
    var result: Result<Value, any Error>?
}

/// A picture the tool draws, for the sample's card with images, the cards
/// `addSamplePictureCards(in:)` adds and `--copy-image`, since it can't drag
/// a file nor reach a clipboard with an image on it.
enum SamplePicture: String, CaseIterable {
    /// Argentina's flag, 1,800 × 1,125 pixels, which Ficha shrinks as it
    /// comes in.
    case flag
    /// The flag's Sun of May alone, 600 × 600 pixels, on a transparent
    /// background, which Ficha keeps as a PNG.
    case sun
    /// Argentina's flag hung upright, 1,125 × 1,800 pixels, its stripes
    /// running down: a narrow picture, which a side shows narrower than its
    /// width, so where it sits in that width shows (#642).
    case upright

    /// The picture, as a PNG.
    func png() throws(RenderError) -> Data {
        let size =
            switch self {
            case .flag: CGSize(width: 1800, height: 1125)
            case .sun: CGSize(width: 600, height: 600)
            case .upright: CGSize(width: 1125, height: 1800)
            }
        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            throw RenderError(description: "Couldn't draw the sample picture \(rawValue). \(whenMacOSRefuses)")
        }
        switch self {
        case .flag:
            let stripe = size.height / 3
            context.setFillColor(CGColor(srgbRed: 0.455, green: 0.675, blue: 0.875, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: stripe, width: size.width, height: stripe))
            drawSunOfMay(in: context, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: stripe * 0.45)
        case .sun:
            drawSunOfMay(in: context, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: 290)
        case .upright:
            let stripe = size.width / 3
            context.setFillColor(CGColor(srgbRed: 0.455, green: 0.675, blue: 0.875, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: stripe, y: 0, width: stripe, height: size.height))
            drawSunOfMay(in: context, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: stripe * 0.45)
        }
        guard let image = context.makeImage(),
            let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else {
            throw RenderError(description: "Couldn't draw the sample picture \(rawValue). \(whenMacOSRefuses)")
        }
        return png
    }
}

/// Draws the Sun of May in `context`: a golden disk and 32 rays, the longest
/// reaching `radius` from `center`.
func drawSunOfMay(in context: CGContext, center: CGPoint, radius: CGFloat) {
    /// The point `distance` from `center` at `angle`, in radians.
    func point(_ distance: CGFloat, _ angle: CGFloat) -> CGPoint {
        CGPoint(x: center.x + distance * cos(angle), y: center.y + distance * sin(angle))
    }
    context.setFillColor(CGColor(srgbRed: 0.965, green: 0.706, blue: 0.055, alpha: 1))
    context.setStrokeColor(CGColor(srgbRed: 0.522, green: 0.204, blue: 0.039, alpha: 1))
    context.setLineWidth(radius * 0.02)
    let disk = radius * 0.45
    for index in 0..<32 {
        let angle = CGFloat(index) * .pi / 16
        let ray = CGMutablePath()
        ray.move(to: point(disk * 0.9, angle - .pi / 40))
        ray.addLine(to: point(index.isMultiple(of: 2) ? radius : radius * 0.8, angle))
        ray.addLine(to: point(disk * 0.9, angle + .pi / 40))
        ray.closeSubpath()
        context.addPath(ray)
        context.drawPath(using: .fillStroke)
    }
    context.addEllipse(in: CGRect(x: center.x - disk, y: center.y - disk, width: disk * 2, height: disk * 2))
    context.drawPath(using: .fillStroke)
}

/// A click, with the modifier keys held down, like `cmd+280,121`.
struct MouseClick {
    /// The click as its arguments name it.
    let name: String
    /// Where, in points from the window's top-left corner.
    let point: CGPoint
    let modifiers: NSEvent.ModifierFlags
}

/// A press of a key, with the modifier keys held down, like `cmd+f`.
struct KeyPress {
    /// The press as its arguments name it.
    let name: String
    let modifiers: NSEvent.ModifierFlags
    /// The key's code on a US keyboard, one of Carbon's `kVK_` constants.
    let code: Int
    /// The letter, digit, = or - the key types on a US keyboard, which the Mac's
    /// keyboard layout must type too, or nil for a key that types the same in
    /// every layout, like Return.
    let character: String?
}

/// The letters, digits, = and - the tool presses, with their keys' codes on a
/// US keyboard: ⌘= and ⌘- change the app's one size, which the Cards
/// window, Settings, Diagnostics, Statistics and the Welcome page follow at
/// once; the review panel and Photo credits draw at the size `--size` gave
/// them.
let characterKeyCodes = [
    "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E, "f": kVK_ANSI_F,
    "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J, "k": kVK_ANSI_K, "l": kVK_ANSI_L,
    "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O, "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R,
    "s": kVK_ANSI_S, "t": kVK_ANSI_T, "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X,
    "y": kVK_ANSI_Y, "z": kVK_ANSI_Z, "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3,
    "4": kVK_ANSI_4, "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9,
    "=": kVK_ANSI_Equal, "-": kVK_ANSI_Minus,
]

/// The other keys the tool presses, by name, with their keys' codes. Each one
/// types the same in every keyboard layout. The down arrow moves the choice
/// in a grid that has the keyboard, as the Welcome page's preview's has it
/// as it opens.
let namedKeys = [
    "return": kVK_Return, "escape": kVK_Escape, "tab": kVK_Tab, "space": kVK_Space, "delete": kVK_Delete,
    "down": kVK_DownArrow,
]

/// The modifier keys the tool holds down for a key or a click, by name.
/// Option goes only with a key that types the same in every keyboard layout,
/// like Return, for the card form's Option-Return: with a letter or a digit,
/// what it types depends on the keyboard. Control is left out: no window's
/// shortcut uses it.
let modifiersByName: [String: NSEvent.ModifierFlags] = ["cmd": .command, "shift": .shift, "option": .option]

/// The Edit menu's items that have a shortcut, as SwiftUI gives them to the
/// app on macOS 26: each one's title, action, key and the modifier keys held
/// for it. It's our own copy, since the tool doesn't run the app's `App`, so a
/// command the app adds with `.commands` needs adding here too. What AppKit
/// adds to the app's menu, like Emoji & Symbols, stays out: its shortcuts take
/// Control or fn, which the tool doesn't press, and open the system's windows.
let editMenuItems: [(title: String, action: String, key: String, modifiers: NSEvent.ModifierFlags)] = [
    ("Undo", "undo:", "z", .command), ("Redo", "redo:", "z", [.shift, .command]), ("Cut", "cut:", "x", .command),
    ("Copy", "copy:", "c", .command), ("Paste", "paste:", "v", .command), ("Select All", "selectAll:", "a", .command),
]

/// The level below the desktop picture, where macOS still draws a window but
/// nobody sees it: the window's, and each sheet's it opens.
let belowDesktop = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)

/// A request the tool can't draw, with what to do about it.
struct RenderError: Error, CustomStringConvertible {
    let description: String
}

/// What to do when AppKit or the Objective-C runtime refuses what the tool
/// asks, which they don't on the macOS the tool was written for.
let whenMacOSRefuses = "This doesn't fail on macOS 26, which the tool was written for: open an issue with this message."

/// The app's sizes, which `--size` takes, as the usage lists them.
let sizeSteps = CardSize.steps.map { String($0.percent) }.joined(separator: ", ")

let usage = """
    Usage: make render ARGS="<window> [--dark] [--size <percent>] [--panel-tallest <points>] [--frame <seconds>]
                             [--setting <setting>]
                             [--click <point> | --key <keys> | --type <text>]... [--out <file.png>]"
      <window>   one of these, which "A window's picture" in docs/development.md describes:
    \(indentedLines(listing: Window.allCases.map(\.rawValue), indent: 13, width: 118))
      --dark     dark mode instead of light
      --size     the app's size to draw the window at, a percent: \(sizeSteps), by default 100
      --panel-tallest  with \(Window.panelsWithATallest.map(\.rawValue).joined(separator: ", ")),
                 the tallest the review panel grows, in whole points, as its screen sets it, like 632, a laptop's,
                 where a card's picture gives way to its text, by default none
      --frame    with welcome, welcome-answers or setting-animation, the seconds into its animation to draw, like
                 2.5, which wraps past its loop, instead of its first frame, or setting-animation's 1.5
      --setting  with setting-animation and setting-animation-still, the setting whose animation it draws:
    \(indentedLines(listing: AnimatedSetting.allCases.map(\.rawValue), indent: 13, width: 118))
      --click    a click, in points from the window's top-left corner, after the modifiers held down: 280,121,
                 cmd+280,121, shift+280,145; on a row of a table or the sidebar, a column header, or a sheet
      --key      a key, after the modifiers held down: cmd+f, cmd+a, escape, return, shift+tab, option+return
                 keys: a-z, 0-9, =, -, return, escape, tab, space, delete, down; modifiers: cmd, shift, option,
                 which goes only with return, escape, tab, space, delete and down
      --type     text typed into what holds the focus, like a text field
      --copy-image  a picture, flag, sun or upright, copied to the tool's own pasteboard, for --key cmd+v to paste
      --copy-sound  a sound file, a tone of 12 seconds, copied to the tool's own pasteboard, for --key cmd+v
      --out      the PNG, by default .build/render/<window>-<light|dark>.png, or, with --frame,
                 .build/render/<window>-<seconds>-<light|dark>.png, so each frame keeps its own, and with a
                 --size other than 100, -size-<percent> before -<light|dark>, so each size keeps its own, and
                 with --panel-tallest, -tallest-<points> before -<light|dark> too, after any -size-<percent>
    --click, --key, --type, --copy-image and --copy-sound run in the order given, and after each one the tool
    prints what holds the focus.
    While the window has a sheet, an alert or a confirmation open, they go to it.
    """

/// `names`, separated by commas, in lines no wider than `width`, each
/// indented by `indent` spaces, as the usage lists the windows.
func indentedLines(listing names: [String], indent: Int, width: Int) -> String {
    var lines: [String] = []
    var line = ""
    for (index, name) in names.enumerated() {
        let word = index == names.count - 1 ? name : "\(name),"
        if !line.isEmpty, indent + line.count + 1 + word.count > width {
            lines.append(line)
            line = ""
        }
        line += line.isEmpty ? word : " \(word)"
    }
    lines.append(line)
    return lines.map { String(repeating: " ", count: indent) + $0 }.joined(separator: "\n")
}

/// Splits the modifier keys held down off `name`, an argument of `option`:
/// for `--key cmd+f`, Command and `f`.
func splitModifiers(off name: String, in option: String) throws(RenderError) -> (NSEvent.ModifierFlags, String) {
    var parts = name.split(separator: "+", omittingEmptySubsequences: false).map(String.init)
    let rest = parts.popLast() ?? ""
    var modifiers: NSEvent.ModifierFlags = []
    for part in parts {
        guard let modifier = modifiersByName[part] else {
            throw RenderError(description: "Unknown modifier \(part) in \(option) \(name).\n\(usage)")
        }
        modifiers.insert(modifier)
    }
    return (modifiers, rest)
}

/// The press `name` names, like `cmd+f` or `escape`.
func keyPress(named name: String) throws(RenderError) -> KeyPress {
    let (modifiers, key) = try splitModifiers(off: name, in: "--key")
    guard !key.isEmpty else {
        throw RenderError(description: "--key takes a key after its modifiers, like cmd+f or escape.\n\(usage)")
    }
    if let code = namedKeys[key] {
        // The keyboard sends an arrow key with the Function key's and the
        // numeric keypad's flags, which AppKit's events for it carry.
        let arrowFlags: NSEvent.ModifierFlags = code == kVK_DownArrow ? [.function, .numericPad] : []
        return KeyPress(name: name, modifiers: modifiers.union(arrowFlags), code: code, character: nil)
    }
    guard let code = characterKeyCodes[key] else {
        throw RenderError(description: "Unknown key \(key) in --key \(name).\n\(usage)")
    }
    guard !modifiers.contains(.option) else {
        throw RenderError(
            description: """
                --key \(name): Option with a letter, a digit, = or - types a symbol that depends on the keyboard: \
                hold it with return, escape, tab, space, delete or down.
                \(usage)
                """)
    }
    guard !modifiers.contains(.shift) || key.allSatisfy(\.isLetter) else {
        throw RenderError(
            description: "--key \(name): Shift with a digit types a symbol that depends on the keyboard.\n\(usage)")
    }
    return KeyPress(name: name, modifiers: modifiers, code: code, character: key)
}

/// The click `name` names, like `280,121` or `cmd+280,121`.
func mouseClick(named name: String) throws(RenderError) -> MouseClick {
    let (modifiers, point) = try splitModifiers(off: name, in: "--click")
    let coordinates = point.split(separator: ",", omittingEmptySubsequences: false)
    let numbers = coordinates.compactMap { Double($0) }
    guard coordinates.count == 2, numbers.count == 2 else {
        throw RenderError(
            description: """
                --click takes a point as <x>,<y>, after the modifiers held down, like 300,120 or cmd+300,120.
                \(usage)
                """)
    }
    return MouseClick(name: name, point: CGPoint(x: numbers[0], y: numbers[1]), modifiers: modifiers)
}

/// The request in the tool's arguments.
func request(from arguments: [String]) throws(RenderError) -> Request {
    var request = Request()
    var arguments = arguments[...]
    while let argument = arguments.popFirst() {
        switch argument {
        case "--dark":
            request.isDark = true
        case "--size":
            guard let text = arguments.popFirst(), let percent = Int(text), let size = CardSize(percent: percent)
            else {
                throw RenderError(
                    description: "--size takes one of the app's sizes, a percent: \(sizeSteps), like 200.\n\(usage)")
            }
            request.size = size
        case "--panel-tallest":
            guard let text = arguments.popFirst(), let points = Int(text), points > 0 else {
                throw RenderError(
                    description: """
                        --panel-tallest takes the tallest the review panel grows, in whole points, like 632, a \
                        laptop's.
                        \(usage)
                        """)
            }
            request.panelTallest = points
        case "--frame":
            guard let text = arguments.popFirst(), let seconds = Double(text), seconds.isFinite, seconds >= 0 else {
                throw RenderError(description: "--frame takes the seconds into an animation, like 2.5.\n\(usage)")
            }
            request.frame = seconds
        case "--setting":
            guard let name = arguments.popFirst(), let setting = AnimatedSetting(rawValue: name) else {
                throw RenderError(
                    description: """
                        --setting takes a setting with an animation: \
                        \(AnimatedSetting.allCases.map(\.rawValue).joined(separator: ", ")).
                        \(usage)
                        """)
            }
            request.setting = setting
        case "--click":
            request.actions.append(.click(try mouseClick(named: arguments.popFirst() ?? "")))
        case "--key":
            request.actions.append(.key(try keyPress(named: arguments.popFirst() ?? "")))
        case "--type":
            guard let text = arguments.popFirst(), !text.isEmpty else {
                throw RenderError(description: "--type takes the text to type.\n\(usage)")
            }
            request.actions.append(.type(text))
        case "--copy-image":
            guard let name = arguments.popFirst(), let picture = SamplePicture(rawValue: name) else {
                throw RenderError(description: "--copy-image takes a picture: flag, sun or upright.\n\(usage)")
            }
            request.actions.append(.copyImage(picture))
        case "--copy-sound":
            request.actions.append(.copySound)
        case "--out":
            guard let path = arguments.popFirst() else {
                throw RenderError(description: "--out takes the PNG's path.\n\(usage)")
            }
            request.output = URL(filePath: path)
        case _ where request.window == nil && !argument.hasPrefix("-"):
            guard let window = Window(rawValue: argument) else {
                throw RenderError(description: "Unknown window \(argument).\n\(usage)")
            }
            request.window = window
        default:
            throw RenderError(description: "Unknown argument \(argument).\n\(usage)")
        }
    }
    return request
}

/// When the sample starts, 9 in the morning of 8 October 2026, by its
/// calendar, Buenos Aires's.
func sampleStart() throws -> (calendar: Calendar, start: Date) {
    var calendar = Calendar(identifier: .gregorian)
    guard let buenosAires = TimeZone(identifier: "America/Argentina/Buenos_Aires") else {
        throw RenderError(description: "This Mac doesn't know Buenos Aires's time zone.")
    }
    calendar.timeZone = buenosAires
    guard let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 8, hour: 9)) else {
        throw RenderError(description: "Couldn't make the sample's start date.")
    }
    return (calendar, start)
}

/// An engine in memory with no cards, at the sample's start, as a new user's
/// Ficha opens the first time: the Welcome page's, whose How fast? says when
/// one of Ficha's decks is all met from then, the same on every run.
func newUsersEngine() throws -> Engine {
    let (calendar, start) = try sampleStart()
    return try Engine(
        location: .inMemory, time: ManualTimeSource(now: start), ids: CountingIDSource(), calendar: calendar)
}

/// The Welcome page for the real Ficha on `model`'s engine, a new user's, as
/// it opens the first time, asking whether it opens at login when `asks`
/// says so, with Ficha's decks read from the repo, on `step`: its animation,
/// moving as `animation` says; what each answer does, its drawing moving so
/// too (#664); past it, the folders of Ficha's decks,
/// without `arriving` once its cards came into the engine, as iCloud brings
/// them, and the page offered the decks again, when it names a deck; the
/// folder of `choosing`, with it picked, when it names a deck (#651); or
/// the folders with Make my own deck picked and named Mis palabras, when
/// `makingOwnDeck`; the folders of a user who has all of Ficha's decks
/// already, when `allAdded`; or the preview in the folder's place, open on
/// `previewing` with its first card chosen, when it names a deck, or, when
/// `choosingTallestCard`, the card that draws tallest at its trailing side,
/// by its picture and its text (`tallestCard(in:)`); How fast?, once
/// `picking`, one of Ficha's decks, or, when it's nil, the user's own deck,
/// named Mis palabras, was picked and Next went on; whether
/// Ficha opens at login, once Next went on from How fast?, when the page
/// asks; or Shall we begin?, once Not Now added the deck picked. A button's
/// keyboard shortcut prints what the page did, as the app would take it. The
/// page hears of no change to the cards but those the tool tells it of. It
/// stops when the window isn't 732 by 590 points grown with `model`'s size,
/// up to the largest that fits the tool's screen, as every step of the page is
/// (`SizedWindow.welcomePage`, #639, ADR 0056).
func welcomeWindow(
    model: AppModel, asks: Bool, on step: WelcomePageState.Step = .intro,
    animation: WelcomeAnimation.Motion = .frozen(at: 0), picking deck: FichaDeck? = .palabrasLindas,
    previewing: FichaDeck? = nil, choosingTallestCard: Bool = false, arriving: FichaDeck? = nil,
    choosing: FichaDeck? = nil, makingOwnDeck: Bool = false, allAdded: Bool = false
) throws -> NSWindow {
    let opening = AppOpening(appMayStartAtLogin: true, isSetUp: false, startsAtLogin: !asks, launch: .byHand)
    let decks = try fichaDecksInTheRepo(readBy: model.engine)
    if allAdded {
        for case .success(let file) in decks.values {
            try model.engine.addFichaDeck(file)
        }
    }
    var page = model.engine.openWelcomePage(opening, fichaDecks: decks, settings: model.settings)
    guard page.fichaDecks.count == (allAdded ? 0 : FichaDeck.allCases.count) else {
        throw RenderError(
            description: """
                The Welcome page offers \(page.fichaDecks.count) of Ficha's \(FichaDeck.allCases.count) decks to \
                a user who has \(allAdded ? "all" : "none") of them: fix offerFichaDecks(_:).
                """)
    }
    guard page.step == .intro else {
        throw RenderError(
            description: "The Welcome page opens on \(page.step), not on its animation: fix WelcomePageState's step.")
    }
    guard step != .openAtLogin || asks else {
        throw RenderError(
            description: """
                The render tool draws the Welcome page's question whether Ficha opens at login only when the page \
                asks it: pass asks: true, since How fast?'s Next does that step's work otherwise.
                """)
    }
    if step != .intro {
        page.goOn()
        guard page.step == .answers, page.answers?.hops.count == 4 else {
            throw RenderError(
                description: """
                    The Welcome page's Next didn't go on from its animation to what each answer does, with its four \
                    hops: fix goOn(), or WelcomeAnswers, whose spans the scheduler gives.
                    """)
        }
    }
    if step != .intro && step != .answers {
        page.goOn()
        guard page.step == .start else {
            throw RenderError(
                description: """
                    The Welcome page's Next didn't go on from what each answer does to Ficha's decks: fix goOn().
                    """)
        }
    }
    if let arriving {
        guard case .success(let file)? = decks[arriving] else {
            throw RenderError(description: "\(arriving.shownName)'s file couldn't be read: fix App/FichaDecks/.")
        }
        try model.engine.addFichaDeck(file)
        page.cardsChanged()
        guard page.alreadyYours == [arriving], !page.fichaDecks.contains(where: { $0.deck == arriving }) else {
            throw RenderError(
                description: """
                    The Welcome page still offers \(arriving.shownName), or doesn't name it alone as a deck the user \
                    already has, once its cards came in while the page was open: it names \
                    \(page.alreadyYours.map(\.shownName)). Fix cardsChanged() and offerAgain().
                    """)
        }
    }
    let picked = deck?.shownName ?? "the user's own deck"
    if [.howFast, .openAtLogin, .shallWeBegin].contains(step) {
        if let deck {
            try openFolder(of: deck, on: &page)
            page.pickFichaDeck(deck)
        } else {
            page.chooseOwnDeck(true)
            page.nameOwnDeck("Mis palabras")
        }
        page.goOn()
        guard page.step == .howFast else {
            throw RenderError(description: "The Welcome page didn't go on to How fast?: fix goOn().")
        }
        // Continue ends the page there for the user's own deck alone, when
        // the page doesn't ask; Next goes on otherwise.
        let endsThePage = !asks && deck == nil
        guard page.howFastEndsThePage == endsThePage else {
            let button = page.howFastEndsThePage ? "Continue" : "Next"
            let asking = asks ? "asks" : "doesn't ask"
            throw RenderError(
                description: """
                    How fast?'s button on the Welcome page says \(button) for \(picked) when the page \(asking) \
                    whether Ficha opens at login: fix howFastEndsThePage.
                    """)
        }
    }
    if step == .openAtLogin || step == .shallWeBegin {
        page.goOn()
        guard page.step == .openAtLogin, !page.isOver else {
            throw RenderError(
                description: """
                    The Welcome page's Next on How fast? didn't go on to whether Ficha opens at login, though the \
                    page asks it: it's on \(page.step). Fix goOn().
                    """)
        }
    }
    if step == .shallWeBegin {
        page.answer(.notNow)
        guard deck != nil, page.step == .shallWeBegin, page.addedFichaDeck == deck, page.firstCard != nil else {
            let why = page.failure.map { "since \($0.localizedDescription)" } ?? "with no failure"
            throw RenderError(
                description: """
                    The Welcome page didn't go on to Shall we begin? once Not Now added \(picked), \(why), on a new \
                    user's engine, where a review now brings the deck's first new card: fix goOn(), answer(_:) or \
                    firstNewCard(of:), or pick one of Ficha's decks, which alone Shall we begin? follows.
                    """)
        }
    }
    if makingOwnDeck {
        page.chooseOwnDeck(true)
        page.nameOwnDeck("Mis palabras")
        guard page.asksForOwnDeckName, page.canGoOn else {
            throw RenderError(
                description: """
                    The Welcome page's Make my own deck, named Mis palabras, didn't ask for its name or left Next \
                    off: fix chooseOwnDeck(_:), nameOwnDeck(_:) or canGoOn.
                    """)
        }
    }
    if let choosing {
        try openFolder(of: choosing, on: &page)
        page.pickFichaDeck(choosing)
        guard page.pick == .fichaDeck(choosing), page.canGoOn else {
            throw RenderError(
                description: """
                    The Welcome page's folder \(choosing.folder) didn't pick \(choosing.shownName), or Next stayed \
                    off: fix pickFichaDeck(_:) or canGoOn.
                    """)
        }
    }
    if let previewing {
        try openFolder(of: previewing, on: &page)
        page.previewFichaDeck(previewing)
        guard let opened = page.preview, opened.deck == previewing, opened.chosenIndex == 0 else {
            throw RenderError(
                description: """
                    The Welcome page's preview didn't open on \(previewing.shownName) with its first card chosen: fix \
                    previewFichaDeck(_:).
                    """)
        }
        if choosingTallestCard {
            let tallest = try tallestCard(in: page)
            page.choosePreviewCard(tallest)
            guard page.preview?.chosenIndex == tallest else {
                throw RenderError(
                    description: """
                        The Welcome page's preview of \(previewing.shownName) didn't choose its card \(tallest), which \
                        draws tallest at its trailing side: fix choosePreviewCard(_:).
                        """)
            }
        }
    }
    let window = WelcomeWindow(app: .real, model: model, page: page, animation: animation) {
        AsyncStream { $0.finish() }
    } readFichaDecks: {
        nil
    } answered: { opening in
        print(
            """
            The Welcome page answered whether Ficha opens at login, which the app keeps at once\
            \(opening.turnsOnStartAtLogin ? ", turning start at login on" : "").
            """)
    } ended: { page in
        if page.startsReviewNow {
            print(
                """
                The Welcome page ended with Show Me a Card, opening the review panel on a review now that starts \
                with \(page.firstCard.map { "card \($0.cardID), \($0.way)" } ?? "no card in particular").
                """)
        } else {
            print(
                "The Welcome page ended, opening the Cards window on \(page.deckToOpenOn ?? "the queue's first deck").")
        }
    }
    // The size the window took from the page as it made it, its fitting
    // size, which SwiftUI lays out the same below the desktop picture: the
    // page's at the app's size, or the largest below it that fits the screen
    // the window opens on, to the point, since a size such as 80% gives a
    // fraction of one.
    let fitted = SizedWindow.welcomePage.largestSize(upTo: model.size, on: NSScreen.main)
    let size = window.contentView?.frame.size ?? .zero
    let expected = SizedWindow.welcomePage.size(at: fitted, on: NSScreen.main)
    guard abs(size.width - expected.width) < 1, abs(size.height - expected.height) < 1 else {
        let shown = page.preview.map { "preview of \($0.deck.shownName)" } ?? "step \(page.step)"
        let points = { (area: CGSize) in String(format: "%g by %g", area.width, area.height) }
        throw RenderError(
            description: """
                The Welcome page's \(shown) is \(points(size)) points at \(fitted.percent)%, not \
                \(points(expected)), 732 by 590 grown with the size, up to the largest that fits the tool's \
                screen, as each of its steps is (#639, ADR 0056): shorten what the step shows, or its spacing, until it fits in stepSize, in \
                App/WelcomePage.swift; or, when the page's size changed on purpose, change SizedWindow.welcomePage \
                in FichaCore, which stepSize and this check both follow.
                """)
    }
    return window
}

/// Opens, on `page`'s decks step, the folder that holds `deck`, as its tile
/// does (#651), or stops and says why it didn't show the deck.
func openFolder(of deck: FichaDeck, on page: inout WelcomePageState) throws(RenderError) {
    page.chooseFolder(deck.folder)
    guard page.folder?.decks.contains(where: { $0.deck == deck }) == true else {
        throw RenderError(
            description: """
                The Welcome page's folder \(deck.folder) didn't open on its decks with \(deck.shownName) among them: \
                fix chooseFolder(_:) or folders.
                """)
    }
}

/// The place, in the deck `page`'s preview shows, of the card that draws
/// tallest at the preview's trailing side, as `FichaDeckCardView` stacks it
/// there at 100%, which the page grows as a whole with the app's size: the
/// first of the cards that draw as tall when several do. A card's height is
/// what it stacks and the spacing between them: each side's image, fitted to
/// the card's width, never wider than `NSImage` reads it nor taller than the
/// preview's tallest, keeping its proportions, as `SideImage` fits it; and
/// each side's text, as
/// `NSAttributedString` measures it wrapped at that width, as `SideText`
/// draws it at the size and weight of the side's style, the front's
/// `.title3` semibold and the back's the body's: with its formatting when it
/// has some, each run in its marks' font
/// (`Formatting.Marks.nsFont(bodySize:weight:)`), Title larger and Small
/// smaller, each block of it apart from the next by `FormattedSideText`'s
/// spacing, and a list's items by its own, each after its marker; else in
/// the system font (#644). Its lines may differ from SwiftUI's by a little,
/// alike on every card. So among the paintings, each on its 4:3 ground,
/// which all draw as tall, it's the one whose question and back take the
/// most height under it (#640). The card's padding and the line between its
/// sides are as tall on every card, so the sum leaves them out. The card's
/// width and its images' tallest are `App/WelcomePage.swift`'s
/// `previewCardWidth` and `previewImageHeight`, and its padding and spacing
/// `FichaDeckCardView`'s and `FormattedSideText`'s: change them here too
/// when they change.
func tallestCard(in page: WelcomePageState) throws(RenderError) -> Int {
    // The card's 250 points less its 16 of padding a side, where it wraps
    // its text and fits its images.
    let width: CGFloat = 250 - 2 * 16
    let imageHeight: CGFloat = 200
    let spacing: CGFloat = 8
    // `FormattedSideText`'s spacing between a side's blocks, and between a
    // list's items.
    let blockSpacing: CGFloat = 4
    let itemSpacing: CGFloat = 2
    let frontSize = CardTextStyle.title3.pointSize(at: .normal)
    let backSize = CardTextStyle.body.pointSize(at: .normal)
    guard let preview = page.preview else {
        throw RenderError(
            description: """
                The Welcome page has no preview open to choose its tallest card in: open one with \
                previewFichaDeck(_:) first.
                """)
    }
    // The height of the image `name` on `side` of the card at `place`, as
    // `SideImage` fits it.
    func heightOfImage(
        _ name: ImageName, on side: String, of place: Int, in shown: FichaDeckPreview
    ) throws(RenderError) -> CGFloat {
        guard case .success(let data)? = shown.image(name), let picture = NSImage(data: data),
            picture.size.width > 0, picture.size.height > 0
        else {
            throw RenderError(
                description: """
                    The picture on the \(side) of \(shown.deck.shownName)'s card \(place) can't be read as an image: \
                    fix App/FichaDecks/.
                    """)
        }
        let widthForHeight = picture.size.width / picture.size.height
        return min(width, picture.size.width, imageHeight * widthForHeight) / widthForHeight
    }
    // The height of `text` wrapped at the card's width.
    func heightOfText(_ text: NSAttributedString) -> CGFloat {
        let bounds = text.boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        return bounds.height.rounded(.up)
    }
    // `runs` in their marks' fonts at `bodySize` and `weight`, after
    // `marker` and a space when there's one, in the font of the first run.
    func attributed(
        _ runs: [Formatting.Run], after marker: String?, bodySize: CGFloat, weight: NSFont.Weight
    ) -> NSAttributedString {
        let text = NSMutableAttributedString()
        if let marker {
            let font = (runs.first?.marks ?? Formatting.Marks()).nsFont(bodySize: bodySize, weight: weight)
            text.append(NSAttributedString(string: marker + " ", attributes: [.font: font]))
        }
        for run in runs {
            let font = run.marks.nsFont(bodySize: bodySize, weight: weight)
            text.append(NSAttributedString(string: run.text, attributes: [.font: font]))
        }
        return text
    }
    // The height of a side's `text` wrapped at the card's width, as
    // `SideText` draws it at `bodySize` and `weight`: with `formatting` when
    // it has some, else in the system font. None when it's empty.
    func heightOfSide(
        _ text: String, formatting: Formatting?, bodySize: CGFloat, weight: NSFont.Weight
    ) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        guard let formatting else {
            let font = NSFont.systemFont(ofSize: bodySize, weight: weight)
            return heightOfText(NSAttributedString(string: text, attributes: [.font: font]))
        }
        let blocks = formatting.blocks.map { block -> CGFloat in
            switch block {
            case .paragraph(let runs):
                return heightOfText(attributed(runs, after: nil, bodySize: bodySize, weight: weight))
            case .list(let style, let items):
                let lines = items.indices.map { place in
                    let marker = style == .bulleted ? "•" : "\(place + 1)."
                    return heightOfText(attributed(items[place], after: marker, bodySize: bodySize, weight: weight))
                }
                return lines.reduce(0, +) + itemSpacing * CGFloat(max(lines.count - 1, 0))
            }
        }
        return blocks.reduce(0, +) + blockSpacing * CGFloat(max(blocks.count - 1, 0))
    }
    var tallest: (place: Int, height: CGFloat)?
    for tile in preview.tiles {
        var choosing = page
        choosing.choosePreviewCard(tile.id)
        guard let shown = choosing.preview, shown.chosenIndex == tile.id, let card = shown.chosenCard else {
            throw RenderError(
                description: """
                    The Welcome page's preview of \(preview.deck.shownName) didn't choose its card \(tile.id) to measure \
                    it: fix choosePreviewCard(_:).
                    """)
        }
        // What the card stacks, in its order: the front's image and its
        // text, when it has them; the line between the sides, for the
        // spacing around it, its own height left out; and the back's image,
        // when it has one, and its text, which the card stacks even when
        // it's empty.
        var heights: [CGFloat] = []
        if let name = card.frontImage {
            heights.append(try heightOfImage(name, on: "front", of: tile.id, in: shown))
        }
        if !card.front.isEmpty {
            heights.append(
                heightOfSide(
                    card.front, formatting: card.textFormatting(on: .front), bodySize: frontSize, weight: .semibold))
        }
        heights.append(0)
        if let name = card.backImage {
            heights.append(try heightOfImage(name, on: "back", of: tile.id, in: shown))
        }
        heights.append(
            heightOfSide(card.back, formatting: card.textFormatting(on: .back), bodySize: backSize, weight: .regular))
        let height = heights.reduce(0, +) + spacing * CGFloat(heights.count - 1)
        if let tallest, tallest.height >= height {
            continue
        }
        tallest = (place: tile.id, height: height)
    }
    guard let tallest else {
        throw RenderError(
            description: "\(preview.deck.shownName)'s file holds no cards to preview: fix App/FichaDecks/.")
    }
    return tallest.place
}

/// An engine at `location` with Ficha Dev's sample cards, as Lucas would have
/// them after twelve days of reviews, starting on 8 October 2026: twenty met
/// the first day, rated Good, Again or Hard, sixteen of them graduated since
/// at different paces, two rated Easy and two after a lapse, and four still in
/// their learning steps, one flagged with a note and one set aside on its
/// own, and the rest new; and then a new card with a flag on its front and
/// the Sun of May and a sound on its back, and two new cards made by hand,
/// with no type. The time it's on stays
/// where the twelve days left it. FSRS fuzzes each interval by the review
/// log's IDs, which count up from the same first on every run, so every
/// run's graduated intervals and due times are the same.
func sampleEngine(at location: DatabaseLocation) throws -> (engine: Engine, time: ManualTimeSource) {
    let (calendar, start) = try sampleStart()
    let time = ManualTimeSource(now: start)
    let engine = try Engine(location: location, time: time, ids: CountingIDSource(), calendar: calendar)
    let settings = ReviewSettings.defaults
    try SampleCards.load(into: engine)
    let cards = try engine.cards()

    /// Reviews the cards in `range` that are due with `rating`.
    func review(_ range: Range<Int>, _ rating: Rating) throws {
        for card in cards[range] where try engine.standing(of: card.id, with: settings.scheduler).isDue(at: time.now) {
            try engine.record(
                .review(rating), of: card.id, responseTime: .seconds(3), trigger: .reviewNow, settings: settings)
        }
    }

    /// Meets the cards in `range`, new, rating each first review `rating`.
    func meet(_ range: Range<Int>, _ rating: Rating) throws {
        for card in cards[range] {
            try engine.record(
                .review(rating), of: card.id, responseTime: .seconds(8), trigger: .reviewNow, settings: settings)
        }
    }

    try meet(0..<14, .good)
    try meet(14..<18, .again)
    try meet(18..<20, .hard)
    time.advance(by: hours(1))
    try review(0..<18, .good)
    time.advance(by: hours(4))
    try review(0..<16, .good)
    try review(16..<18, .hard)
    time.advance(by: hours(2 * 24))
    try review(0..<10, .good)
    try review(10..<12, .easy)
    try review(12..<14, .again)
    time.advance(by: hours(5 * 24))
    try review(0..<16, .good)
    time.advance(by: hours(4 * 24 + 3))
    guard let note = FlagNote("El ejemplo no se entiende: cambiarlo por uno más cotidiano.") else {
        throw RenderError(description: "The sample's flag note is blank.")
    }
    try engine.flag(cards[2].id, note: note)
    try engine.bury(cards[5].id)
    // A card made in the Cards window with an image on each side, and a
    // sound on its back, as the anthem would be.
    guard
        let withImages = CardContent(
            type: nil, front: "¿De qué país es esta bandera?", back: "De la Argentina. En el centro, el Sol de Mayo.",
            tags: ["geografía"], source: nil, frontImage: try engine.addImage(SamplePicture.flag.png()),
            backImage: try engine.addImage(SamplePicture.sun.png()),
            backSound: try waitFor { try await addSampleTone(seconds: 12, to: engine) })
    else {
        throw RenderError(description: "The sample's card with images has a blank side.")
    }
    try engine.create(withImages)
    // The sample cards all have a type: these two are as someone makes them
    // by hand.
    let madeByHand = [
        ("¿Cuál es la capital de Mongolia?", "Ulán Bator."),
        ("mitocondria", "La parte de la célula que produce su energía."),
    ]
    for (front, back) in madeByHand {
        guard let content = CardContent(type: nil, front: front, back: back, tags: [], source: nil) else {
            throw RenderError(description: "A card made by hand for the sample has a blank front or back.")
        }
        try engine.create(content)
    }
    return (engine, time)
}

/// The sample cards' engine, as `sampleEngine(at:)` leaves it, in memory,
/// once five of the cards its twelve days met were forgotten on their last
/// day, from one to four times each, ten minutes apart, reviewed ahead
/// where a way isn't due yet, so Statistics'
/// Hardest cards lists five, beside the two those days forgot once
/// (#683). Neither the flagged card nor the one set aside is among them.
func statisticsEngine() throws -> Engine {
    let (engine, time) = try sampleEngine(at: .inMemory)
    let cards = try engine.cards()
    for (index, times) in [(0, 4), (3, 3), (6, 2), (7, 2), (8, 1)] {
        for _ in 0..<times {
            try engine.record(
                .review(.again), of: cards[index].id, responseTime: .seconds(3), trigger: .reviewNow,
                settings: ReviewSettings.defaults, reviewingAhead: true)
            time.advance(by: hours(1) / 6)
        }
    }
    return engine
}

/// Ficha Dev's data folder in the tool's scratch home, which Settings' Backups
/// shows as `~/Library/Application Support/Ficha Dev/Backups`: where Ficha
/// Dev kept it before its sandbox, which the tool runs outside. On a Mac,
/// Ficha Dev's own is in its App Group's folder (ADR 0018).
let renderDataFolder = URL.applicationSupportDirectory.appending(path: "Ficha Dev", directoryHint: .isDirectory)

/// An engine with the sample cards in `renderDataFolder`, and copies of
/// every kind in its Backups folder: a backup each of the last 8 days, of
/// which Ficha kept 7, a copy before a restore of the last one, and a copy
/// before an update from before them.
func backupsEngine() throws -> Engine {
    try? FileManager.default.removeItem(at: renderDataFolder)
    let (engine, time) = try sampleEngine(at: .folder(renderDataFolder))
    let today = time.now
    time.advance(by: -hours(8 * 24))
    let firstBackup = try engine.backUpNow(.defaults)
    guard let backups = engine.backupsFolder else {
        throw RenderError(description: "The sample's engine has no Backups folder.")
    }
    try FileManager.default.copyItem(
        at: backups.appending(path: firstBackup.name),
        to: backups.appending(path: "Before update 2026-10-09T231512Z.sqlite"))
    for _ in 0..<7 {
        time.advance(by: hours(24))
        try engine.backUpIfDue(.defaults)
    }
    time.advance(by: today.timeIntervalSince(time.now))
    if let newest = try engine.copies().first {
        try engine.restore(newest.name)
    }
    return engine
}

/// The Cards window's state once Open Deck… read a deck's `.ficha` the tool
/// writes in its scratch home, Arte.ficha, with three cards of Arte, a deck
/// the sample cards don't have, which would come in last, behind the decks
/// they're meeting: How fast? asks about it, with Put it first. The file goes
/// once it's read.
func howFastState(of model: AppModel) throws -> CardsWindowState {
    let paintings = [
        ("La Gioconda", "De Leonardo da Vinci, en el Louvre."), ("Las Meninas", "De Diego Velázquez, en el Prado."),
        ("La noche estrellada", "De Vincent van Gogh, en el MoMA."),
    ]
    let other = try Engine(location: .inMemory, time: SystemTimeSource())
    for (painting, painter) in paintings {
        guard let content = CardContent(type: nil, front: painting, back: painter, tags: [], source: nil) else {
            throw RenderError(description: "A card of Arte.ficha has a blank side: fix howFastState(of:).")
        }
        try other.create(content, deck: "Arte")
    }
    let file = URL.documentsDirectory.appending(path: "Arte.ficha")
    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try other.export(.deck("Arte"), to: file)
    defer { try? FileManager.default.removeItem(at: file) }
    var state = model.openCardsWindow()
    if let work = state.openDeck(file) {
        state.finishOpenDeck(try waitFor { await work.run() })
    }
    guard state.howFast?.offersPutItFirst == true else {
        throw RenderError(
            description: """
                How fast? didn't offer to put Arte first: it says \(String(describing: state.howFast)). Fix \
                howFastState(of:), so that Arte comes in behind decks the sample cards are meeting.
                """)
    }
    return state
}

/// The Cards window's state once Open Deck… read a deck's `.ficha` the tool
/// writes in its scratch home, Capitales.ficha, as another Ficha shares one:
/// five capitals of South America in Capitales de Sudamérica, a deck the
/// sample cards don't have, with its emoji and description. How fast? asks
/// about it, as the app does once the user chose the file in the open panel,
/// which the tool can't drive. The file goes once it's read.
func deckFileState(of model: AppModel) throws -> CardsWindowState {
    let deck = "Capitales de Sudamérica"
    let capitals = [
        ("Argentina", "Buenos Aires"), ("Chile", "Santiago"), ("Perú", "Lima"), ("Uruguay", "Montevideo"),
        ("Paraguay", "Asunción"),
    ]
    let other = try Engine(location: .inMemory, time: SystemTimeSource())
    for (country, capital) in capitals {
        guard let content = CardContent(type: nil, front: country, back: capital, tags: [], source: nil) else {
            throw RenderError(description: "A card of Capitales.ficha has a blank side: fix deckFileState(of:).")
        }
        try other.create(content, deck: deck)
    }
    try other.setEmoji(try Emoji("🌎"), ofDeck: deck)
    try other.setDescription("Las capitales de los países de América del Sur.", ofDeck: deck)
    let file = URL.documentsDirectory.appending(path: "Capitales.ficha")
    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try other.export(.deck(deck), to: file)
    defer { try? FileManager.default.removeItem(at: file) }
    var state = model.openCardsWindow()
    if let work = state.openDeck(file) {
        state.finishOpenDeck(try waitFor { await work.run() })
    }
    guard case .deckFile? = state.howFast?.subject else {
        throw RenderError(
            description: """
                Open Deck… didn't ask How fast? for Capitales.ficha: it says \(String(describing: state.failure)). \
                Fix deckFileState(of:).
                """)
    }
    return state
}

/// The Cards window's state on Idiomas › Español with Import Cards…'s sheet
/// open on it (#674), and, when `reading`, once the sheet read palabras.csv,
/// a CSV file the tool writes in its scratch home, as Choose File… would
/// give it, with Swap ticked when `swapped`: a row of titles, the first card
/// of the deck the sample cards have, which comes in dimmed, four new ones,
/// and a line with no back, which is left out.
func importState(of model: AppModel, reading: Bool, swapped: Bool) throws -> CardsWindowState {
    let deck = "Idiomas::Español"
    var state = cardsWindow(on: .deck(deck), of: model)
    state.askToImportCards(intoDeck: deck)
    guard state.importSheet != nil else {
        throw RenderError(description: "Import Cards… opened no sheet on \(deck): fix CardsWindowImportCards.swift.")
    }
    guard reading else { return state }
    guard let yours = try model.engine.cards().first(where: { $0.deck == deck }) else {
        throw RenderError(description: "The sample cards have none in \(deck): fix SampleCards.swift.")
    }
    let lines = [
        "Palabra,Significado", "\"\(yours.front)\",\"\(yours.back)\"", "madrugada,Las primeras horas del día.",
        "atardecer,\"El final de la tarde, cuando se pone el sol.\"", "merienda,La comida de la tarde.",
        "\"tertulia\",\"Una charla de amigos que se repite.\"", "resolana",
    ]
    let file = URL.documentsDirectory.appending(path: "palabras.csv")
    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: file)
    defer { try? FileManager.default.removeItem(at: file) }
    if let work = state.readCardsFile(file) {
        state.finishCardsText(try waitFor { await work.run() })
    }
    guard let preview = state.importSheet?.preview, preview.yoursCount == 1, preview.newCount == 4 else {
        throw RenderError(
            description: """
                Import Cards… didn't read palabras.csv as four new cards and one of the sample's: it says \
                \(String(describing: state.importSheet)). Fix importState(of:reading:swapped:).
                """)
    }
    if swapped {
        state.setImportSwapped(true)
    }
    return state
}

/// The Cards window's state once Add Deck… on Flores de florería, one of
/// Ficha's decks, which the sidebar's Ficha's Decks section lists, read from
/// the repo's `App/FichaDecks/`, asked How fast? after the deck's cards came
/// into `model`'s engine, before the window read the cards again, as iCloud
/// brings them from another Mac where the user added it (#641): none of
/// them would come in, so How fast? says the user already has all of them,
/// with the count of its file's cards.
func alreadyYoursState(of model: AppModel) throws -> CardsWindowState {
    let deck = FichaDeck.floresDeFloreria
    let read = try fichaDecksInTheRepo(readBy: model.engine)
    guard case .success(let file)? = read[deck] else {
        throw RenderError(description: "\(deck.shownName)'s file couldn't be read: fix App/FichaDecks/.")
    }
    var state = model.openCardsWindow()
    state.offerFichaDecks(read)
    state.choose(.fichaDeck(deck))
    try model.engine.addFichaDeck(file)
    state.askToAddFichaDeck()
    guard state.howFast?.line == .allYours(cardCount: file.cardCount) else {
        let failure = state.failure.map { "says \($0.error.localizedDescription)" } ?? "says nothing went wrong"
        let asked = state.howFast.map { "How fast? says \(String(describing: $0.line))" } ?? "no How fast? opened"
        throw RenderError(
            description: """
                Add Deck… on \(deck.shownName), whose cards are all the user's, didn't say they already have all \
                \(file.cardCount): \(asked), and the window \(failure). Fix howFast(adding:amongDecks:activeHours:).
                """)
    }
    return state
}

/// The Cards window's state once Add Deck… on Pinturas, one of Ficha's
/// decks, read from the repo's `App/FichaDecks/`, asked How fast? for it,
/// before it comes in, behind the decks the sample cards are meeting, with
/// Put it first (#662).
func fichaDeckHowFastState(of model: AppModel) throws -> CardsWindowState {
    let deck = FichaDeck.pinturas
    var state = model.openCardsWindow()
    state.offerFichaDecks(try fichaDecksInTheRepo(readBy: model.engine))
    state.choose(.fichaDeck(deck))
    state.askToAddFichaDeck()
    guard case .fichaDeck(_)? = state.howFast?.line, state.howFast?.offersPutItFirst == true else {
        let failure = state.failure.map { "says \($0.error.localizedDescription)" } ?? "says nothing went wrong"
        throw RenderError(
            description: """
                Add Deck… on \(deck.shownName) didn't ask How fast? with its cards and Put it first: it says \
                \(String(describing: state.howFast)), and the window \(failure). Fix fichaDeckHowFastState(of:), so \
                that the deck comes in behind decks the sample cards are meeting.
                """)
    }
    return state
}

/// The Cards window's state on Arte argentino, one of Ficha's folders, which
/// the sidebar's Ficha's Decks section lists, read from the repo's
/// `App/FichaDecks/`, with its two decks, which the sample cards haven't
/// added, and Add All… (#645); and, when `askingHowFast`, once Add All…
/// asked How fast? for them, behind the decks the sample cards are meeting,
/// with Put it first.
func fichaFolderState(of model: AppModel, askingHowFast: Bool) throws -> CardsWindowState {
    let folder = FichaDeck.pinturas.folder
    let decks = FichaDeck.allCases.filter { $0.folder == folder }
    var state = model.openCardsWindow()
    state.offerFichaDecks(try fichaDecksInTheRepo(readBy: model.engine))
    state.choose(.fichaFolder(folder))
    guard let shown = state.shownFichaFolder, shown.decks.map(\.deck) == decks, shown.offersAddAll else {
        throw RenderError(
            description: """
                The Cards window doesn't show \(folder), one of Ficha's folders, with its \(decks.count) decks and \
                Add All…: it shows \(String(describing: state.shownFichaFolder?.decks.map(\.deck))). Fix fichaFolders \
                or shownFichaFolder, or sampleEngine(at:), so that the sample cards add none of its decks.
                """)
    }
    guard askingHowFast else { return state }
    state.askToAddFichaFolder()
    guard case .fichaFolder? = state.howFast?.line, state.howFast?.offersPutItFirst == true else {
        let failure = state.failure.map { "says \($0.error.localizedDescription)" } ?? "says nothing went wrong"
        throw RenderError(
            description: """
                Add All… on \(folder) didn't ask How fast? with its decks' cards and Put it first: it says \
                \(String(describing: state.howFast)), and the window \(failure). Fix askToAddFichaFolder(), or \
                fichaFolderState(of:askingHowFast:), so that the folder comes in behind decks the sample cards are \
                meeting.
                """)
    }
    return state
}

/// The menu of the sample's Idiomas › Español in the Cards window, its
/// content in a window, as SwiftUI lays it out there, as `menuWindow(model:)`
/// draws the menu under Ficha's icon: its items as buttons and checkboxes,
/// its Move to Folder ▸ and Color submenus as pop-up buttons and its
/// separators as lines. AppKit draws a context menu only while it's open,
/// and opening it takes the mouse: its content shows which lines the menu
/// has, and in what order, not how it looks.
func deckMenuWindow(model: AppModel) throws -> NSWindow {
    let state = cardsWindow(on: .deck("Idiomas::Español"), of: model)
    guard let menu = state.chosenDeckMenu else {
        throw RenderError(description: "The Cards window has no menu for Idiomas › Español: fix SampleCards.swift.")
    }
    return menuContentWindow(VStack(alignment: .leading) { DeckMenuItems(menu: menu, state: .constant(state)) })
}

/// The menu of the sample's folder Idiomas in the Cards window, its content
/// in a window, as `deckMenuWindow(model:)` draws a deck's: its items as
/// buttons.
func folderMenuWindow(model: AppModel) throws -> NSWindow {
    let state = cardsWindow(on: .folder("Idiomas"), of: model)
    guard let menu = state.chosenFolderMenu else {
        throw RenderError(description: "The Cards window has no menu for the folder Idiomas: fix SampleCards.swift.")
    }
    return menuContentWindow(VStack(alignment: .leading) { FolderMenuItems(menu: menu, state: .constant(state)) })
}

/// A window titled Menu holding `items`, a menu's content, padded and as
/// big as it needs.
func menuContentWindow(_ items: some View) -> NSWindow {
    let window = AppWindow(title: "Menu", content: items.padding().fixedSize())
    if let view = window.contentView {
        window.setContentSize(view.fittingSize)
    }
    return window
}

/// Ficha's decks as `engine` reads their files in the repo's
/// `App/FichaDecks/`, found from this file's path, as the app reads those it
/// bundles and gives its windows: the tool's own bundle has none
/// (`AppModel.readsFichaDecks`).
func fichaDecksInTheRepo(readBy engine: Engine) throws -> [FichaDeck: Result<FichaDeckFile, EngineError>] {
    let folder = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "App/FichaDecks", directoryHint: .isDirectory)
    var read: [FichaDeck: Result<FichaDeckFile, EngineError>] = [:]
    for deck in FichaDeck.allCases {
        let file = folder.appending(path: "\(deck.fileName).ficha")
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else {
            throw RenderError(
                description: """
                    App/FichaDecks/\(deck.fileName).ficha isn't in the repo: add the file of \(deck.shownName).
                    """)
        }
        read[deck] = .success(try waitFor { try await engine.readFichaDeck(deck, at: file) })
    }
    return read
}

/// The app's model on the sample cards, whose settings that decide progress,
/// in the database, aren't Ficha's, as another device may have left them:
/// learning steps of 10 minutes, 1 hour and 6 hours, a relearning step of 20
/// minutes, a desired retention of 87%, a longest interval of 3,650 days, 8
/// new cards a day, Ficha's day starting at 5:00, and the offer to flag a
/// card forgotten often after 6 lapses.
func progressSettingsModel() throws -> AppModel {
    let engine = try sampleEngine(at: .inMemory).engine
    guard
        let scheduler = Scheduler(
            learningSteps: [.minutes(10), .minutes(60), .minutes(6 * 60)], relearningSteps: [.minutes(20)],
            desiredRetention: 0.87, longestIntervalInDays: 3_650, parameters: [])
    else {
        throw RenderError(
            description: "The sample's scheduling settings break the scheduler's rules: fix progressSettingsModel().")
    }
    try engine.saveProgressSettings(
        ProgressSettings(scheduler: scheduler, newCardsPerDay: 8, dayStartsAtHour: 5, forgottenOftenAfter: 6),
        changedFrom: ReviewSettings.defaults.progress)
    return try AppModel(engine: engine)
}

/// The app's model on the sample cards, with active hours from `start` to
/// `end`, which cross midnight when `end` comes first, and Ficha's day
/// starting at 4:00.
func activeHoursModel(from start: Int, to end: Int) throws -> AppModel {
    let model = try AppModel(engine: try sampleEngine(at: .inMemory).engine)
    guard let hours = ActiveHours(from: start, to: end) else {
        throw RenderError(description: "\(start) to \(end) aren't active hours: fix the window's case in model(for:).")
    }
    model.settings.activeHours = hours
    return model
}

/// The app's model on the sample cards, an hour after their last review, once
/// a Focus held an appearance back, for Diagnostics' latest appearances.
func focusHeldBackModel() throws -> AppModel {
    let (engine, time) = try sampleEngine(at: .inMemory)
    time.advance(by: hours(1))
    let model = try AppModel(engine: engine)
    let decision = try model.checkAppearance(mac: MacInAFocus())
    guard decision == .notNow(.suppressed(.focus)) else {
        throw RenderError(
            description: "A Focus didn't hold the sample's appearance back: \(decision). Fix focusHeldBackModel().")
    }
    return model
}

/// A Mac that's awake and in use, in a Focus with Ficha's filter on.
struct MacInAFocus: DeviceSignals {
    var isAsleep: Bool { false }
    var lastWake: Date? { nil }
    var idleTime: Duration? { .zero }
    var suppressions: Set<Suppression> { [.focus] }
    var suppressionEnds: [Suppression: Date] { [:] }
}

/// iCloud's engine as the tool tells sync's events through it, for the Sync
/// tab's pictures: it takes what sync hands it, and does nothing with it,
/// since the tool never loads CloudKit (ADR 0017). This stand-in is our own.
nonisolated struct RenderICloud: ICloudSyncEngine {
    func add(pendingRecordZoneChanges: [ICloudPendingRecordZoneChange]) {}
    func remove(pendingRecordZoneChanges: [ICloudPendingRecordZoneChange]) {}
    func add(pendingDatabaseChanges: [ICloudPendingDatabaseChange]) {}
    func sendChanges() async throws {}
    func fetchChanges() async throws {}
    func fetchRecords(_ records: [(id: ICloudRecordID, type: String)]) {}
}

/// Tells `sync` of `event`, as an engine of iCloud's that started now does,
/// while sync is on.
func tell(_ event: ICloudEvent, to sync: Sync) throws {
    guard let stretch = try sync.stretchNow() else {
        throw RenderError(
            description: "Sync is off before the tool tells it of iCloud's event: fix syncModel(showing:).")
    }
    try sync.handle(event, from: RenderICloud(), startedIn: stretch)
}

/// The app's model on the sample cards in `renderDataFolder`, for Settings'
/// Sync tab and the menu's line while iCloud is full: on a Mac signed into
/// iCloud, which syncs its cards in "Cards", the zone it heard of as it first
/// fetched, once `change` did what the picture shows, through the engine and
/// its sync, which takes sync's events through `RenderICloud`, with the tab
/// open, as the app's delegate opens it once it starts syncing. It stops the
/// tool unless the tab then says what `isShown` looks for, `shown` in words,
/// as when sync's rules changed what an event does.
func syncModel(
    showing shown: String, _ change: (Engine, Sync) throws -> Void, isShown: (SyncTabState.Status) -> Bool
) throws -> AppModel {
    try? FileManager.default.removeItem(at: renderDataFolder)
    let engine = try sampleEngine(at: .folder(renderDataFolder)).engine
    let sync = Sync(engine: engine, zones: .ficha)
    try sync.noteAccount(signedIn: true)
    try tell(
        .fetchedDatabaseChanges(ICloudEvent.FetchedDatabaseChanges(modifications: [.cards, .files], deletions: [])),
        to: sync)
    try change(engine, sync)
    let model = try AppModel(engine: engine)
    model.sync = engine.openSyncTab()
    guard let status = model.sync?.status, isShown(status) else {
        throw RenderError(
            description: """
                The Sync tab doesn't show \(shown): it says \(String(describing: model.sync?.status)). Fix what \
                model(for:) does for its window.
                """)
    }
    return model
}

/// Sets Sociedad aside, as Set Aside in a deck's menu does (ADR 0024), so
/// that the sidebar grays it, and not the folder Sociedad's deck Economía
/// (ADR 0052).
func setSampleDeckAside(in engine: Engine) throws {
    try engine.setAside(deck: "Sociedad")
}

/// Gives Idiomas › Español the color purple and an emoji, and Ciencias ›
/// Naturales the color green and an emoji, as Color and Emoji… in a deck's
/// menu do, which no other deck shows (ADR 0052).
func giveSampleDecksLooks(in engine: Engine) throws {
    try engine.setColor(.purple, ofDeck: "Idiomas::Español")
    try engine.setEmoji(try Emoji("🗣️"), ofDeck: "Idiomas::Español")
    try engine.setColor(.green, ofDeck: "Ciencias::Naturales")
    try engine.setEmoji(try Emoji("🔬"), ofDeck: "Ciencias::Naturales")
}

/// The Cards window of `model` on the sample cards' deck or folder `group`,
/// its cards read, with the folders Ciencias and Humanidades closed in the
/// sidebar, as `cards-decks` and `cards-delete-deck` start, so that the
/// deck Sociedad and the folder Sociedad show below the decks' lines.
func cardsWindow(on group: CardGroup, of model: AppModel) -> CardsWindowState {
    var state = model.openCardsWindow()
    state.read(with: state.scheduler)
    state.setFolderOpen(false, "Ciencias")
    state.setFolderOpen(false, "Humanidades")
    state.choose(.cards(group))
    return state
}

/// How much wider than its first width the tool draws the Cards window in
/// `statistics-card-wide` and `statistics-list-card-wide`, at every size,
/// within its screen's visible width.
let widerBy = 480.0

/// The Cards window of `model` on Statistics, as ⌘2 shows it from the deck
/// it opens on, on All Decks, chosen in the sidebar, or on the deck or the
/// folder `group`, as its bar's Statistics shows it, then changed by
/// `change`, as a click on a card or Show All would, since the tool's clicks press no button
/// (ADR 0060). A `widened` one opens `widerBy` wider, as a user who widened
/// it would see it, as far as its screen lets it (#700): it's widened before
/// it gets its content, since resizing a window whose table shows stops the
/// tool with an exception about an observer, as `scrollSidebarToEnd(of:)`
/// says of a click.
func statisticsWindow(
    of model: AppModel, on group: CardGroup? = nil, widened: Bool = false,
    _ change: (inout CardsWindowState) -> Void = { _ in }
) -> NSWindow {
    var state = model.openCardsWindow()
    state.show(.statistics)
    state.choose(.allDecks)
    if let group {
        state.turnView(of: group)
    }
    change(&state)
    let window = CardsWindow(model: model)
    if widened {
        let content = window.contentRect(forFrameRect: window.frame).size
        let visible = (window.screen ?? NSScreen.main).map { window.contentRect(forFrameRect: $0.visibleFrame).width }
        let width = min(content.width + widerBy, visible ?? content.width + widerBy)
        window.setContentSize(NSSize(width: width, height: content.height))
    }
    window.makeContent(opening: state)
    return window
}

/// Scrolls the sidebar of the Cards window `window`, once it shows, to its
/// last row. A click in the sidebar would scroll it as Finder's
/// does, but in a window opened on a state of its own, as
/// `makeContent(opening:)` opens it, the tool's click stops it with an
/// exception about an observer of the window it can't remove.
func scrollSidebarToEnd(of window: NSWindow) throws {
    // The sidebar is the outline view at the leading side.
    let sidebar = outlineViews(in: window.contentView).min { isNearerLeadingSide($0, than: $1, in: window) }
    guard let sidebar, sidebar.numberOfRows > 0 else {
        throw RenderError(
            description: "The Cards window shows no sidebar with rows to scroll: fix scrollSidebarToEnd(of:).")
    }
    sidebar.scrollRowToVisible(sidebar.numberOfRows - 1)
}

/// Scrolls the sidebar of the Cards window `window`, once it shows, to its
/// selected row, for the same reason as `scrollSidebarToEnd(of:)`. While
/// that row is out of sight, below Your Decks, the outline view selects no
/// row, so it scrolls to the end first, which Ficha's Decks are near, and
/// then, once the outline view selects the row, to it.
func scrollSidebarToSelection(of window: NSWindow) throws {
    try scrollSidebarToEnd(of: window)
    try wait(0.5)
    let sidebar = outlineViews(in: window.contentView).min { isNearerLeadingSide($0, than: $1, in: window) }
    guard let sidebar, sidebar.selectedRow >= 0 else {
        throw RenderError(
            description: """
                The Cards window's sidebar selects none of Ficha's decks, even scrolled to its end: fix \
                scrollSidebarToSelection(of:), or the window's case in window(_:model:frame:panelTallest:), which \
                chooses it.
                """)
    }
    sidebar.scrollRowToVisible(sidebar.selectedRow)
}

/// Whether `view` starts nearer the leading side of `window` than `other`:
/// further left, or further right in a language read right to left, which
/// mirrors the window.
func isNearerLeadingSide(_ view: NSView, than other: NSView, in window: NSWindow) -> Bool {
    let frame = view.convert(view.bounds, to: nil)
    let otherFrame = other.convert(other.bounds, to: nil)
    return window.contentView?.userInterfaceLayoutDirection == .rightToLeft
        ? frame.maxX > otherFrame.maxX : frame.minX < otherFrame.minX
}

/// Scrolls the detail of the Cards window `window`, once it shows, to its
/// end, where a card's review log, its chart with its key and its entries,
/// shows below the rows of its ways, for the same reason as
/// `scrollSidebarToEnd(of:)`.
func scrollDetailToEnd(of window: NSWindow) throws {
    // The sidebar and the grid scroll too: the detail is the one at the
    // trailing side. In Statistics it sits inside the page's own scroll
    // view, which starts further to the leading side.
    let detail = scrollViews(in: window.contentView).max { isNearerLeadingSide($0, than: $1, in: window) }
    guard let detail, let document = detail.documentView else {
        throw RenderError(description: "The Cards window shows no detail to scroll: fix scrollDetailToEnd(of:).")
    }
    let clip = detail.contentView
    // Past the bar under the detail, which insets the scroll view's end, as
    // scrolling there does in the app.
    let end =
        document.isFlipped ? max(0, document.bounds.height - clip.bounds.height + detail.contentInsets.bottom) : 0
    clip.scroll(to: NSPoint(x: clip.bounds.minX, y: end))
    detail.reflectScrolledClipView(clip)
}

/// The scroll views in `view` and the views inside it, those inside
/// another scroll view too.
func scrollViews(in view: NSView?) -> [NSScrollView] {
    guard let view else { return [] }
    let inside = view.subviews.flatMap(scrollViews(in:))
    guard let scrollView = view as? NSScrollView else { return inside }
    return [scrollView] + inside
}

/// The outline views in `view` and the views inside it.
func outlineViews(in view: NSView?) -> [NSOutlineView] {
    guard let view else { return [] }
    if let outlineView = view as? NSOutlineView { return [outlineView] }
    return view.subviews.flatMap(outlineViews(in:))
}

/// The sample's card with images, whose front shows the flag.
func sampleFlagImage(of engine: Engine) throws -> ImageName {
    guard let flag = try engine.cards().first(where: { $0.front == "¿De qué país es esta bandera?" })?.frontImage
    else {
        throw RenderError(description: "The sample's card with the flag on its front is gone: fix sampleEngine(at:).")
    }
    return flag
}

/// Makes the images and sounds on the sample's cards in `renderDataFolder`
/// weigh `bytes` in all, as the Sync tab weighs them: the flag's image grows,
/// with zeros after its end, which on APFS take no room on the disk, since
/// nothing writes them.
func weighFilesOnCards(_ bytes: Int64, in engine: Engine) throws {
    let flag = try sampleFlagImage(of: engine)
    var others: Int64 = 0
    for folder in ["Images", "Sounds"] {
        let files = try FileManager.default.contentsOfDirectory(
            at: renderDataFolder.appending(path: folder, directoryHint: .isDirectory),
            includingPropertiesForKeys: [.fileSizeKey])
        for file in files where file.lastPathComponent != flag.rawValue {
            guard let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize else {
                throw RenderError(description: "Couldn't weigh the sample's file \(file.lastPathComponent).")
            }
            others += Int64(size)
        }
    }
    guard let flagSize = UInt64(exactly: bytes - others) else {
        throw RenderError(
            description: """
                The sample's files other than the flag weigh \(others) bytes, more than the \(bytes) the picture \
                says: weigh more in model(for:).
                """)
    }
    let handle = try FileHandle(forWritingTo: renderDataFolder.appending(path: "Images/\(flag.rawValue)"))
    defer { try? handle.close() }
    try handle.truncate(atOffset: flagSize)
}

/// Runs `sql` on the SQLite database at `file`, which it makes if it isn't
/// there, to write `what`, as its failure says.
func runSQLite(_ sql: String, in file: URL, writing what: String) throws {
    var database: OpaquePointer?
    defer { sqlite3_close(database) }
    guard sqlite3_open(file.path(percentEncoded: false), &database) == SQLITE_OK,
        sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK
    else {
        throw RenderError(
            description: """
                SQLite couldn't write \(what): \(String(cString: sqlite3_errmsg(database))). The tool's SQL for it \
                no longer fits that database: fix it as SQLite's error says.
                """)
    }
}

/// The deck with no card `cards-empty-deck` makes beside the sample's and
/// opens the Cards window on.
let emptyDeckName = "Recetas"

/// A span of whole hours, in seconds.
func hours(_ count: Int) -> TimeInterval {
    TimeInterval(count * 60 * 60)
}

/// The app's model for `name`'s window: on the sample cards in memory, or on
/// none for `cards-empty` and `panel-met-them-all-offer`, and for the Welcome
/// page's, at the sample's start (`newUsersEngine()`), and for Settings'
/// Backups and Sync, and the menu while iCloud is full, in
/// `renderDataFolder`, with copies to list, and files to weigh, and for
/// `panel-waiting` and `panel-review-now-waiting` on a Mac back from a break
/// (`backAfterABreakModel(reviewed:)`), and for the panel's plain ends and
/// the menu's line on the next card on a few cards made by hand, at a time
/// of the sample's first day (`oneCardModel(hoursLater:)`,
/// `lateInTheDayModel(meetingTwo:)`), and for `panel-met-them-all-offer`
/// and `menu-all-for-now` on a new user's (`newUsersEngine()`).
func model(for name: Window) throws -> AppModel {
    switch name {
    case .cards, .cardsCard, .cardsCardDetails, .cardsNewCard, .cardsNewDeck, .cardsHowFast, .cardsImport,
        .cardsImportPreview, .cardsImportSwapped,
        .cardsSidebarNewDeck, .cardsHowFastFichaDeck, .cardsHowFastDeckFile, .cardsHowFastAlreadyYours,
        .cardsDeckMenu, .cardsFichaDeckWords, .cardsFichaDeckPicture, .cardsFichaDeckFlower, .cardsFichaFolder,
        .cardsHowFastFichaFolder, .general, .photoCredits, .settingAnimation, .settingAnimationStill, .pace,
        .interruptions, .settingsPanel, .panelCard, .panelMetThemAll:
        return try AppModel(engine: try sampleEngine(at: .inMemory).engine)
    case .interruptionsNight: return try activeHoursModel(from: 20, to: 3)
    case .interruptionsPastTheDay: return try activeHoursModel(from: 22, to: 6)
    case .cardsEmpty: return try AppModel(engine: try Engine(location: .inMemory, time: SystemTimeSource()))
    // On the sample's start, so that the end says the same next card on
    // every run.
    case .panelMetThemAllOffer, .menuAllForNow: return try AppModel(engine: try newUsersEngine())
    case .panelDone, .panelDoneNotToday, .panelDoneAllForNow: return try oneCardModel(hoursLater: 1)
    case .menuNextCard: return try oneCardModel(hoursLater: 0)
    case .panelDoneTomorrow: return try lateInTheDayModel(meetingTwo: false)
    case .menuAllForToday: return try lateInTheDayModel(meetingTwo: true)
    case .welcome, .welcomeStill, .welcomeAnswers, .welcomeAnswersStill, .welcomeDecks, .welcomeDecksAlreadyYours,
        .welcomeDecksNone, .welcomeOwnDeck, .welcomeFolder, .welcomeOneButton, .welcomeHowFast, .welcomeLogin,
        .welcomePreview, .welcomePreviewTallest, .welcomeBegin:
        return try AppModel(engine: try newUsersEngine())
    case .cardsDecks, .cardsDeleteDeck, .cardsNewFolder, .cardsRenameFolder, .cardsDeleteFolder, .cardsFolderMenu,
        .cardsDeckInFolder:
        let engine = try sampleEngine(at: .inMemory).engine
        try setSampleDeckAside(in: engine)
        try giveSampleDecksLooks(in: engine)
        return try AppModel(engine: engine)
    case .panelReview:
        let (engine, time) = try sampleEngine(at: .inMemory)
        let due = try longestWaitingSampleCard(in: engine).due
        time.advance(by: due.timeIntervalSince(time.now))
        return try AppModel(engine: engine)
    case .panelWaiting: return try backAfterABreakModel(reviewed: 19)
    case .panelReviewNowWaiting: return try backAfterABreakModel(reviewed: 20)
    case .cardsDeckDescription, .cardsDescriptionField:
        let engine = try sampleEngine(at: .inMemory).engine
        guard case .success(let pinturas)? = try fichaDecksInTheRepo(readBy: engine)[.pinturas] else {
            throw RenderError(description: "Pinturas' file couldn't be read: fix App/FichaDecks/.")
        }
        try engine.addFichaDeck(pinturas)
        return try AppModel(engine: engine)
    case .cardsBothWays, .cardsBothWaysBackFirst: return try bothWaysModel()
    case .cardsEmptyDeck:
        let engine = try sampleEngine(at: .inMemory).engine
        try engine.makeDeck(named: emptyDeckName)
        return try AppModel(engine: engine)
    case .cardsSetAside, .cardsFlagged, .cardsAddToDeck, .cardsDeckSetAside:
        return try AppModel(engine: try sampleEngine(at: .inMemory).engine)
    case .cardsTwoDecks:
        let engine = try sampleEngine(at: .inMemory).engine
        try putSerendipiaInAnotherDeck(in: engine)
        return try AppModel(engine: engine)
    case .cardsDeleteDeckStaying:
        let engine = try sampleEngine(at: .inMemory).engine
        try setSampleDeckAside(in: engine)
        try giveSampleDecksLooks(in: engine)
        try putSerendipiaInAnotherDeck(in: engine)
        return try AppModel(engine: engine)
    case .panelArabic, .cardsArabic:
        let engine = try sampleEngine(at: .inMemory).engine
        try addSampleArabicCard(in: engine)
        return try AppModel(engine: engine)
    case .panelPicture, .panelPictureAlone, .cardsPicture:
        let engine = try sampleEngine(at: .inMemory).engine
        try addSamplePictureCards(in: engine)
        return try AppModel(engine: engine)
    case .panelFormatted, .cardsFormatted:
        let engine = try sampleEngine(at: .inMemory).engine
        try engine.create(try sampleFormattedCard())
        return try AppModel(engine: engine)
    case .panelFichaDeckFlower, .panelFichaDeckPainting, .panelFichaDeckSculpture, .panelFichaDeckLunfardo:
        let engine = try sampleEngine(at: .inMemory).engine
        let deck = try fichaDeck(shownBy: name)
        guard case .success(let file)? = try fichaDecksInTheRepo(readBy: engine)[deck] else {
            throw RenderError(description: "\(deck.shownName)'s file couldn't be read: fix App/FichaDecks/.")
        }
        try engine.addFichaDeck(file)
        return try AppModel(engine: engine)
    // Without the card whose text the form holds, which its front would
    // repeat.
    case .cardsNewCardFormatted: return try AppModel(engine: try sampleEngine(at: .inMemory).engine)
    case .sync:
        return try syncModel(showing: "when the Mac last synced") { _, sync in
            try sync.finishAFetchWithoutAnError(with: RenderICloud())
        } isShown: {
            if case .on(_?) = $0 { true } else { false }
        }
    case .syncNoAccount:
        return try syncModel(showing: "that the Mac has no iCloud account") { _, sync in
            try sync.noteAccount(signedIn: false)
        } isShown: {
            $0 == .noAccount
        }
    case .syncFull, .menuICloudFull:
        return try syncModel(showing: "that iCloud is full") { _, sync in
            let full = ICloudEvent.FailedZoneSave(zone: .cards, error: .quotaExceeded)
            try tell(.sentDatabaseChanges(ICloudEvent.SentDatabaseChanges(failedZoneSaves: [full])), to: sync)
        } isShown: {
            $0 == .iCloudFull
        }
    case .syncOff:
        return try syncModel(showing: "that turning sync on sends 800 MB") { engine, _ in
            try engine.turnSyncOff()
            try weighFilesOnCards(800_000_000, in: engine)
        } isShown: {
            $0 == .off(turningOn: nil, sending: 800_000_000)
        }
    case .syncPurged:
        return try syncModel(showing: "that a purge turned sync off") { _, sync in
            let purge = ICloudEvent.ZoneDeletion(zone: .cards, reason: .purged)
            try tell(
                .fetchedDatabaseChanges(ICloudEvent.FetchedDatabaseChanges(modifications: [], deletions: [purge])),
                to: sync)
        } isShown: {
            if case .off(turningOn: .sendsCardsAgain(onlyChosenDecks: false)?, _) = $0 { true } else { false }
        }
    case .syncRestored:
        return try syncModel(showing: "that a restore turned sync off") { engine, _ in
            try engine.restore(try engine.backUpNow(.defaults).name)
        } isShown: {
            if case .off(turningOn: .replacesICloudsCopy?, _) = $0 { true } else { false }
        }
    case .syncChosenDecks:
        return try syncModel(showing: "when the Mac last synced, syncing only the cards in chosen decks") {
            engine, sync in
            try engine.syncOnlyChosenDecks(true)
            try engine.setChosenToSync(true, ofDeck: "Ciencias::Naturales")
            try engine.setChosenToSync(true, ofDeck: "Idiomas::Español")
            try sync.finishAFetchWithoutAnError(with: RenderICloud())
        } isShown: {
            if case .on(_?) = $0 { true } else { false }
        }
    case .syncFirst:
        // As `Schema`'s "v26 selective sync" leaves a Mac that held cards and
        // never synced, which the sample's new database never is.
        return try syncModel(showing: "that the Mac held cards before it ever synced") { _, _ in
            try runSQLite(
                "UPDATE syncDevice SET isOn = 0, offBecause = 'firstSync', timesTurnedOff = timesTurnedOff + 1",
                in: renderDataFolder.appending(path: "Ficha.sqlite"), writing: "how sync stands on the sample's Mac")
        } isShown: {
            $0 == .off(turningOn: .sendsCardsForTheFirstTime(onlyChosenDecks: false), sending: nil)
        }
    case .advanced, .advancedFoot: return try progressSettingsModel()
    case .diagnostics: return try focusHeldBackModel()
    case .statistics, .statisticsDeck, .statisticsFolder, .statisticsSetAside, .statisticsCard, .statisticsCardWide,
        .statisticsList, .statisticsListDeck, .statisticsListCard, .statisticsListCardWide:
        return try AppModel(engine: try statisticsEngine())
    case .cardsLongLog, .cardsLongLogMore, .statisticsLongLog: return try AppModel(engine: try longLogEngine())
    case .statisticsEmpty:
        let engine = try newUsersEngine()
        try SampleCards.load(into: engine)
        return try AppModel(engine: engine)
    case .backups: return try AppModel(engine: try backupsEngine())
    case .backupsFailed:
        let model = try AppModel(engine: try backupsEngine())
        // A file where the Backups folder goes, so no backup can be saved.
        let backups = renderDataFolder.appending(path: "Backups")
        try FileManager.default.removeItem(at: backups)
        try Data().write(to: backups)
        model.backups.backUpNow(model.backupSettings)
        return model
    }
}

/// The app's window for `name`, closed, with its content, at the size it
/// opens at: for `welcome` and `welcome-answers`, with its animation `frame`
/// seconds in, or, when that's nil, at the first frame of `welcome`'s and
/// 4.5 seconds into `welcome-answers`'; for `setting-animation`, the popover
/// of `setting`'s ⓘ, its animation `frame` seconds in, or 1.5 when that's
/// nil, and for `setting-animation-still`, at its still frame.
func window(
    _ name: Window, model: AppModel, frame: Double?, panelTallest: Int?, setting: AnimatedSetting?
) throws -> NSWindow {
    let tallest = panelTallest.map { CGFloat($0) } ?? .infinity
    switch name {
    case .cards:
        let window = CardsWindow(model: model)
        window.makeContent()
        return window
    case .cardsCard, .cardsCardDetails:
        let longest = try longestWaitingSampleCard(in: model.engine).row
        return try cardsWindow(
            of: model, selectingFirst: { $0.id == longest.id }, openingDetails: name == .cardsCardDetails,
            orElse: """
                The Cards window doesn't list the sample's graduated card that waits longest: fix \
                sampleEngine(at:).
                """)
    case .cardsEmpty:
        var state = model.openCardsWindow()
        state.offerFichaDecks(try fichaDecksInTheRepo(readBy: model.engine))
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsEmptyDeck:
        let state = cardsWindow(on: .deck(emptyDeckName), of: model)
        guard state.offersNewCardInPlace else {
            throw RenderError(
                description: """
                    The Cards window on \(emptyDeckName), a deck with no card, doesn't offer New Card in the grid's \
                    place: fix offersNewCardInPlace or model(for:).
                    """)
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsHowFast:
        let window = CardsWindow(model: model)
        window.makeContent(opening: try howFastState(of: model))
        return window
    case .cardsImport, .cardsImportPreview, .cardsImportSwapped:
        let window = CardsWindow(model: model)
        let state = try importState(of: model, reading: name != .cardsImport, swapped: name == .cardsImportSwapped)
        window.makeContent(opening: state)
        return window
    case .cardsSidebarNewDeck:
        var state = model.openCardsWindow()
        state.askToMakeDeck()
        guard state.newDeckSheet?.offersPutItFirst == true else {
            throw RenderError(
                description: """
                    The New Deck sheet didn't say where the new deck goes, with Put it first: it says \
                    \(String(describing: state.newDeckSheet)). Fix sampleEngine(at:), so that the sample cards have \
                    decks with new cards.
                    """)
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsHowFastFichaDeck:
        let window = CardsWindow(model: model)
        window.makeContent(opening: try fichaDeckHowFastState(of: model))
        return window
    case .cardsHowFastDeckFile:
        let window = CardsWindow(model: model)
        window.makeContent(opening: try deckFileState(of: model))
        return window
    case .cardsHowFastAlreadyYours:
        let window = CardsWindow(model: model)
        window.makeContent(opening: try alreadyYoursState(of: model))
        return window
    case .cardsDeckMenu:
        return try deckMenuWindow(model: model)
    case .cardsDeckInFolder:
        let window = CardsWindow(model: model)
        window.makeContent(opening: cardsWindow(on: .deck("Idiomas::Español"), of: model))
        return window
    case .cardsDeckDescription, .cardsDescriptionField:
        let deck = FichaDeck.pinturas.name
        var state = model.openCardsWindow()
        state.read(with: state.scheduler)
        state.choose(.cards(.deck(deck)))
        if name == .cardsDescriptionField {
            state.askForDescription(onDeck: deck)
        }
        guard state.chosenDeckDescription != nil || state.describedDeck?.description != nil else {
            throw RenderError(
                description: "The Cards window shows no description for \(deck): fix CardsWindowDeckDescription.swift.")
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsDeckSetAside:
        var state = cardsWindow(on: .deck(Deck.defaultName), of: model)
        // As the bar's Set Aside button does.
        state.chooseSetAside(onDeck: Deck.defaultName)
        guard state.chosenDeckMenu?.standing == .setAside else {
            throw RenderError(
                description: """
                    The Cards window doesn't say Default is set aside once its Set Aside button set it aside: fix \
                    chooseSetAside(onDeck:) or DeckMenu.standing.
                    """)
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsFichaDeckWords, .cardsFichaDeckPicture, .cardsFichaDeckFlower:
        let deck: FichaDeck =
            switch name {
            case .cardsFichaDeckWords: .palabrasLindas
            case .cardsFichaDeckPicture: .pinturas
            default: .floresDeArgentina
            }
        var state = model.openCardsWindow()
        state.offerFichaDecks(try fichaDecksInTheRepo(readBy: model.engine))
        state.choose(.fichaDeck(deck))
        state.chooseFichaDeckCard(0)
        guard state.fichaDeckPreview?.chosenCard != nil else {
            throw RenderError(
                description: """
                    The Cards window shows none of Ficha's decks, or no card of it chosen: fix offerFichaDecks(_:) \
                    or chooseFichaDeckCard(_:).
                    """)
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsFichaFolder, .cardsHowFastFichaFolder:
        let window = CardsWindow(model: model)
        window.makeContent(opening: try fichaFolderState(of: model, askingHowFast: name == .cardsHowFastFichaFolder))
        return window
    case .cardsDecks:
        var state = cardsWindow(on: .folder("Idiomas"), of: model)
        guard case .success(.cards(let rows)) = state.listing else {
            throw RenderError(
                description: "The Cards window lists no cards in the folder Idiomas: fix SampleCards.swift.")
        }
        state.select(Set(rows.filter { ["serendipia", "hygge"].contains($0.card.front) }.map(\.id)))
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsDeleteDeck:
        var state = cardsWindow(on: .deck("Idiomas::Español"), of: model)
        state.askToDeleteDeck("Idiomas::Español")
        guard case .deleteDeck? = state.question else {
            throw RenderError(description: "Delete… on Idiomas › Español asked nothing: fix SampleCards.swift.")
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsNewFolder, .cardsRenameFolder, .cardsDeleteFolder:
        var state = cardsWindow(on: .folder("Idiomas"), of: model)
        switch name {
        case .cardsNewFolder: state.askToMakeFolder()
        case .cardsRenameFolder: state.askToRenameFolder("Idiomas")
        default: state.askToDeleteFolder("Idiomas")
        }
        guard state.question != nil else {
            throw RenderError(description: "The folder Idiomas's sheet asked nothing: fix SampleCards.swift.")
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsFolderMenu:
        return try folderMenuWindow(model: model)
    case .cardsNewCard, .cardsNewDeck:
        var state = model.openCardsWindow()
        state.read(with: state.scheduler)
        state.choose(.cards(.deck("Idiomas::Español")))
        state.openNewCardForm()
        if name == .cardsNewDeck {
            state.askForNewDeck(in: .form)
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .backups, .backupsFailed: return settingsTabWindow(model: model, openingOn: .advanced, at: .backups)
    case .sync, .syncNoAccount, .syncFull, .syncOff, .syncPurged, .syncRestored, .syncChosenDecks, .syncFirst:
        return settingsTabWindow(model: model, openingOn: .sync)
    case .menuICloudFull: return menuWindow(model: model)
    case .menuNextCard:
        return try nextCardMenuWindow(model: model, saying: "Next card around 10:00") {
            if case .around = $0 { true } else { false }
        }
    case .menuAllForToday:
        return try nextCardMenuWindow(model: model, saying: "That's all for today") {
            if case .tomorrow = $0 { true } else { false }
        }
    case .menuAllForNow:
        return try nextCardMenuWindow(model: model, saying: "That's all for now") { $0 == .allForNow }
    case .general: return settingsTabWindow(model: model, openingOn: .general)
    case .photoCredits:
        let credits = PhotoCredits(try fichaDecksInTheRepo(readBy: model.engine))
        let window = AppWindow(
            title: "Photo credits", content: PhotoCreditsView(credits: credits).sizedAsTheApp(model.size))
        if let content = window.contentView {
            window.setContentSize(content.fittingSize)
        }
        return window
    case .settingAnimation, .settingAnimationStill:
        guard let setting else {
            throw RenderError(description: "\(name.rawValue) needs --setting.\n\(usage)")
        }
        let motion: WelcomeAnimation.Motion = name == .settingAnimation ? .frozen(at: frame ?? 1.5) : .still
        // A new install's values, with the sample's review settings and the
        // size `--size` asks for, so a picture doesn't hang on this Mac's
        // login items or iCloud; and the count beside the icon on for the
        // setting that shows it.
        var values = SettingValues.defaults
        values.review = model.settings
        values.size = model.size
        values.showsDueCount = setting == .dueCount
        let window = AppWindow(
            title: "Setting's animation",
            content: SettingPopover(row: setting.row, values: values, motion: motion)
                .sizedAsTheApp(model.size))
        if let content = window.contentView {
            window.setContentSize(content.fittingSize)
        }
        return window
    case .pace: return settingsTabWindow(model: model, openingOn: .pace)
    case .interruptions, .interruptionsNight, .interruptionsPastTheDay:
        return settingsTabWindow(model: model, openingOn: .interruptions)
    case .settingsPanel: return settingsTabWindow(model: model, openingOn: .panel)
    case .advanced: return settingsTabWindow(model: model, openingOn: .advanced)
    case .advancedFoot: return settingsTabWindow(model: model, openingOn: .advanced, at: .diagnostics)
    // For the real Ficha, the only one that shows it on its own.
    case .welcome: return try welcomeWindow(model: model, asks: true, animation: .frozen(at: frame ?? 0))
    case .welcomeStill: return try welcomeWindow(model: model, asks: true, animation: .still)
    case .welcomeAnswers:
        return try welcomeWindow(model: model, asks: true, on: .answers, animation: .frozen(at: frame ?? 4.5))
    case .welcomeAnswersStill: return try welcomeWindow(model: model, asks: true, on: .answers, animation: .still)
    case .welcomeDecks: return try welcomeWindow(model: model, asks: true, on: .start)
    case .welcomeDecksAlreadyYours:
        return try welcomeWindow(model: model, asks: true, on: .start, arriving: .floresDeFloreria)
    case .welcomeDecksNone: return try welcomeWindow(model: model, asks: true, on: .start, allAdded: true)
    case .welcomeOwnDeck: return try welcomeWindow(model: model, asks: true, on: .start, makingOwnDeck: true)
    case .welcomeFolder:
        return try welcomeWindow(model: model, asks: true, on: .start, choosing: .floresDeArgentina)
    case .welcomeOneButton: return try welcomeWindow(model: model, asks: false, on: .howFast, picking: nil)
    case .welcomeHowFast: return try welcomeWindow(model: model, asks: true, on: .howFast)
    case .welcomeLogin:
        return try welcomeWindow(model: model, asks: true, on: .openAtLogin, picking: .floresDeFloreria)
    case .welcomePreview:
        return try welcomeWindow(model: model, asks: true, on: .start, previewing: .floresDeFloreria)
    case .welcomePreviewTallest:
        return try welcomeWindow(
            model: model, asks: true, on: .start, previewing: .pinturas, choosingTallestCard: true)
    case .welcomeBegin:
        return try welcomeWindow(model: model, asks: true, on: .shallWeBegin, picking: .floresDeFloreria)
    case .diagnostics:
        let mac = SystemMacSignals { model.now }
        mac.focusChanged(holdsBack: true)
        return AppWindow(title: DiagnosticsView.windowTitle, content: DiagnosticsView(model: model, mac: mac))
    case .statistics, .statisticsEmpty: return statisticsWindow(of: model)
    case .statisticsDeck: return statisticsWindow(of: model, on: .deck("Idiomas::Español"))
    case .statisticsFolder: return statisticsWindow(of: model, on: .folder("Idiomas"))
    case .statisticsSetAside:
        var isSetAside = false
        let window = statisticsWindow(of: model, on: .deck("Idiomas::Español")) { state in
            // As the bar's Set Aside button does.
            state.chooseSetAside(onDeck: "Idiomas::Español")
            isSetAside = state.chosenDeckMenu?.standing == .setAside
        }
        guard isSetAside else {
            throw RenderError(
                description: """
                    Statistics doesn't say Idiomas › Español is set aside once its Set Aside button set it aside: \
                    fix chooseSetAside(onDeck:) or DeckMenu.standing.
                    """)
        }
        return window
    case .statisticsCard:
        return statisticsWindow(of: model) { state in
            state.chooseInStatistics(state.statistics.hardest.first?.id)
        }
    case .statisticsCardWide:
        return statisticsWindow(of: model, widened: true) { state in
            state.chooseInStatistics(state.statistics.hardest.first?.id)
        }
    case .statisticsList:
        return statisticsWindow(of: model) { state in
            state.showAllInStatistics(true)
        }
    case .statisticsListDeck:
        return statisticsWindow(of: model, on: .deck("Idiomas::Español")) { state in
            state.showAllInStatistics(true)
        }
    case .statisticsListCard:
        return statisticsWindow(of: model) { state in
            state.showAllInStatistics(true)
            state.chooseInStatistics(
                state.statistics.lines.first { $0.card.frontImage != nil && $0.card.backImage != nil }?.id)
        }
    case .statisticsListCardWide:
        return statisticsWindow(of: model, widened: true) { state in
            state.showAllInStatistics(true)
            state.chooseInStatistics(
                state.statistics.lines.first { $0.card.frontImage != nil && $0.card.backImage != nil }?.id)
        }
    case .statisticsLongLog:
        let card = try longLogCard(in: model.engine)
        return statisticsWindow(of: model) { state in
            state.chooseInStatistics(card.id)
            state.setDetailsOpen(true)
        }
    case .cardsLongLog, .cardsLongLogMore:
        let card = try longLogCard(in: model.engine)
        var state = try cardsState(
            of: model, selectingFirst: { $0.id == card.id },
            orElse: "The Cards window doesn't list the card with a long log: fix longLogEngine().")
        state.setDetailsOpen(true)
        if name == .cardsLongLogMore {
            state.showMoreOfReviewLog()
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .panelCard: return try panelWindow(model: model, on: "El sesgo de supervivencia")
    case .panelReview:
        return try panelWindow(model: model, on: try longestWaitingSampleCard(in: model.engine).row.card.front) {
            .review($0)
        }
    case .panelMetThemAll: return try metThemAllPanelWindow(model: model)
    case .panelMetThemAllOffer: return try metThemAllPanelWindow(model: model, offersFichaDeck: true)
    case .panelDone: return try donePanelWindow(model: model, answering: .good)
    case .panelDoneTomorrow: return try doneForTodayPanelWindow(model: model)
    case .panelDoneNotToday: return try donePanelWindow(model: model, answering: .easy)
    case .panelDoneAllForNow: return try allForNowPanelWindow(model: model)
    case .panelWaiting: return try waitingPanelWindow(model: model)
    case .panelReviewNowWaiting:
        let panel = model.startReviewNow()
        guard case .success(let opened) = panel, opened.state.waitingForAnotherDay != nil else {
            throw RenderError(
                description: """
                    Review now with the day's 20 reviewed doesn't say how many wait: \(panel). Fix \
                    backAfterABreakModel(reviewed:).
                    """)
        }
        return panelWindow(showing: panel, at: model.size)
    case .cardsBothWays:
        return try cardsWindow(
            of: model, selectingFirst: { $0.backFirst != nil }, openingDetails: true,
            orElse: "No sample card goes both ways: fix bothWaysModel().")
    case .cardsBothWaysBackFirst:
        var state = try cardsState(
            of: model, selectingFirst: { $0.backFirst != nil },
            orElse: "No sample card goes both ways: fix bothWaysModel().")
        state.setDetailsOpen(true)
        state.showReviewLog(of: .backFirst)
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .panelArabic: return try panelWindow(model: model, on: sampleArabicFront)
    case .cardsArabic:
        return try cardsWindow(
            of: model, selectingFirst: { $0.card.front == sampleArabicFront },
            orElse: "The Cards window doesn't list the card in Arabic: fix addSampleArabicCard(in:).")
    case .panelFormatted: return try panelWindow(model: model, on: try sampleFormattedCard().front)
    case .panelFichaDeckFlower, .panelFichaDeckPainting, .panelFichaDeckSculpture, .panelFichaDeckLunfardo:
        let deck = try fichaDeck(shownBy: name)
        guard let card = try model.engine.cards().first(where: { $0.deck == deck.name }) else {
            throw RenderError(description: "No card of \(deck.shownName) came in: fix Engine.addFichaDeck(_:).")
        }
        return panelWindow(showing: model.startAppearance(with: [.new(card)]), at: model.size, tallest: tallest)
    case .cardsFormatted:
        let front = try sampleFormattedCard().front
        return try cardsWindow(
            of: model, selectingFirst: { $0.card.front == front },
            orElse: "The Cards window doesn't list the card with formatting: fix sampleFormattedCard().")
    case .cardsNewCardFormatted: return try formattedCardFormWindow(model: model)
    case .panelPicture: return try panelWindow(model: model, on: samplePictureFront, tallest: tallest)
    case .panelPictureAlone:
        let alone = try model.engine.cards().first { $0.front.isEmpty && $0.image(on: .front) != nil }
        guard let alone else {
            throw RenderError(description: "No card's front is a picture alone: fix addSamplePictureCards(in:).")
        }
        return panelWindow(showing: model.startAppearance(with: [.new(alone)]), at: model.size, tallest: tallest)
    case .cardsPicture:
        return try cardsWindow(
            of: model, selectingFirst: { $0.card.front == samplePictureFront },
            orElse: "The Cards window lists no card with a picture on each side: fix addSamplePictureCards(in:).")
    case .cardsSetAside:
        return try markedCardWindow(
            of: model, .setAside, choosing: { $0.buriedAt != nil }, named: "card set aside on its own")
    case .cardsFlagged:
        return try markedCardWindow(
            of: model, .flagged, choosing: { $0.flag != nil && $0.buriedAt == nil }, named: "flagged card")
    case .cardsTwoDecks:
        return try cardsWindow(
            of: model, selectingFirst: { $0.card.decks.count > 1 },
            orElse: "No sample card is in two decks: fix model(for:)'s cards-two-decks.")
    case .cardsAddToDeck:
        var state = try cardsState(
            of: model, selectingFirst: { $0.card.front == "serendipia" },
            orElse: "The Cards window doesn't list the sample's card of serendipia: fix SampleCards.swift.")
        state.askToAddToDeck()
        guard state.deckChange?.mode == .add else {
            throw RenderError(
                description: "Add to Deck… on serendipia asked nothing: fix askToAddToDeck() or its actions.")
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    case .cardsDeleteDeckStaying:
        var state = cardsWindow(on: .deck("Idiomas::Español"), of: model)
        state.askToDeleteDeck("Idiomas::Español")
        guard case .deleteDeck(let deletion)? = state.question, deletion.saysWhatStays else {
            throw RenderError(
                description: """
                    Delete… on Idiomas › Español said no card stays: fix putSerendipiaInAnotherDeck(in:) or \
                    SampleCards.swift.
                    """)
        }
        let window = CardsWindow(model: model)
        window.makeContent(opening: state)
        return window
    }
}

/// Puts the sample's card of serendipia, in Idiomas › Español, in Idiomas ›
/// Palabras prestadas too, which the samples have, as Add to Deck… does, so
/// that it's in two decks, as `cards-two-decks` and
/// `cards-delete-deck-staying` show it (#622).
func putSerendipiaInAnotherDeck(in engine: Engine) throws {
    guard let card = try engine.cards().first(where: { $0.front == "serendipia" }) else {
        throw RenderError(description: "No sample card's front is “serendipia”: fix SampleCards.swift.")
    }
    try engine.addToDeck([card.id], deck: "Idiomas::Palabras prestadas")
}

/// The Cards window of `model`, its cards read, on the deck of its first
/// card `isWanted` picks, set aside on its own or flagged, with the first
/// tile marked `mark` selected, as `cards-set-aside` and `cards-flagged` open
/// it; `name` names the card in the failure that says what to fix. All Cards
/// leaves such a card out, so it finds it among the cards, and its tile in
/// its deck's grid.
func markedCardWindow(
    of model: AppModel, _ mark: CardsWindowState.Tile.Mark, choosing isWanted: (Card) -> Bool, named name: String
) throws -> NSWindow {
    var state = model.openCardsWindow()
    state.read(with: state.scheduler)
    guard let deck = try model.engine.cards().first(where: isWanted)?.deck else {
        throw RenderError(description: "No sample card is a \(name): fix sampleEngine(at:).")
    }
    state.choose(.cards(.deck(deck)))
    guard let tile = state.tiles.first(where: { $0.mark == mark }) else {
        throw RenderError(
            description: "The Cards window's grid doesn't mark the sample's \(name): fix CardsWindowState.Tile.")
    }
    state.select([tile.id])
    let window = CardsWindow(model: model)
    window.makeContent(opening: state)
    return window
}

/// The Cards window of `model`, its cards read, on the deck of the first
/// card `isWanted` picks among all of them, with that card selected, its
/// detail showing it, with Details open when `openingDetails` says so, as
/// `cards-card`, `cards-card-details`, `cards-both-ways`, `cards-arabic` and
/// `cards-formatted` open; `missing`, a failure that says what to fix, when no
/// card is.
func cardsWindow(
    of model: AppModel, selectingFirst isWanted: (CardRow) -> Bool, openingDetails: Bool = false,
    orElse missing: String
) throws -> NSWindow {
    var state = try cardsState(of: model, selectingFirst: isWanted, orElse: missing)
    state.setDetailsOpen(openingDetails)
    let window = CardsWindow(model: model)
    window.makeContent(opening: state)
    return window
}

/// The Cards window's state on the deck of the first card of `model`
/// `isWanted` picks, with that card selected, as
/// `cardsWindow(of:selectingFirst:orElse:)` opens it; `missing`, a failure that says what to fix, when no card is, or
/// its deck's grid doesn't list it.
func cardsState(
    of model: AppModel, selectingFirst isWanted: (CardRow) -> Bool, orElse missing: String
) throws -> CardsWindowState {
    var state = model.openCardsWindow()
    state.read(with: state.scheduler)
    guard let wanted = try model.engine.cardRows(in: .all, with: state.scheduler).first(where: isWanted) else {
        throw RenderError(description: missing)
    }
    state.choose(.cards(.deck(wanted.card.deck)))
    guard case .success(.cards(let rows)) = state.listing, rows.contains(where: { $0.id == wanted.id }) else {
        throw RenderError(description: missing)
    }
    state.select([wanted.id])
    return state
}

/// The front of the card with a picture on each side that
/// `addSamplePictureCards(in:)` adds.
let samplePictureFront = "¿Qué bandera es?"

/// Adds two cards to the sample cards, made by hand, so that they live in
/// Default with them, the last to come in, each with Argentina's flag hung
/// upright on its front, a narrow picture, so that where it sits in the
/// width shows (#642): one whose front is the picture alone, and then one
/// whose front has a question under it, as Ficha's decks' cards have (#644),
/// and whose back has the Sun of May above its answer.
func addSamplePictureCards(in engine: Engine) throws {
    let upright = try engine.addImage(SamplePicture.upright.png())
    guard
        let alone = CardContent(
            type: nil, front: "", back: "La bandera de la Argentina.", tags: [], source: nil, frontImage: upright),
        let withText = CardContent(
            type: nil, front: samplePictureFront, back: "La de la Argentina, con el Sol de Mayo en el centro.",
            tags: [], source: nil, frontImage: upright, backImage: try engine.addImage(SamplePicture.sun.png()))
    else {
        throw RenderError(description: "A card with the upright flag has a blank side: fix addSamplePictureCards(in:).")
    }
    try engine.create(alone)
    try engine.create(withText)
}

/// The front of the card in Arabic `addSampleArabicCard(in:)` adds: the
/// butterfly effect, as a sample card in Spanish has it.
let sampleArabicFront = "أثر الفراشة"

/// Adds a card in Arabic to the sample cards, made by hand, as two in
/// Spanish are, so that it lives in Default with them, the last to come in.
/// Its back holds a name in Latin letters and a year, which read left to
/// right inside its Arabic.
func addSampleArabicCard(in engine: Engine) throws {
    guard
        let content = CardContent(
            type: nil, front: sampleArabicFront,
            back: """
                تغييرٌ صغير، مثل رفرفة جناحي فراشة، قد يؤدي إلى نتائج كبيرة لا يمكن توقعها. سمّاه بذلك عالم \
                الأرصاد الجوية Edward Lorenz عام 1972.
                """,
            tags: ["ciencia"], source: "نظرية الفوضى")
    else {
        throw RenderError(
            description:
                "The sample's card in Arabic has a blank front or back: give it both in addSampleArabicCard(in:).")
    }
    try engine.create(content)
}

/// The card with formatting the tool adds to the sample cards (#621), made
/// by hand, so that it lives in Default with them, the last to come in: its
/// front in Serif at Title and bold, then in italics; its back a numbered
/// list, each item in a color of its own, two of them dark enough that dark
/// mode lightens them, then a line in Mono and in Small.
func sampleFormattedCard() throws -> CardContent {
    let frontHTML = """
        <span style="font-family: serif; font-size: large"><b>Vivaldi</b></span>, <i>Las cuatro estaciones</i>
        """
    let backHTML = """
        <ol><li><span style="color: #2e7d32">La primavera</span></li><li><span style="color: #c62828">El verano\
        </span></li><li><span style="color: #ef6c00">El otoño</span></li><li><span style="color: #1565c0">El \
        invierno</span></li></ol><span style="font-family: monospace; font-size: small">RV 269, 315, 293 y 297 · \
        Venecia, 1725</span>
        """
    guard
        let content = CardContent(
            type: nil, front: "", back: "", tags: [], source: nil, frontHTML: frontHTML, backHTML: backHTML),
        content.frontHTML != nil, content.backHTML != nil
    else {
        throw RenderError(
            description: "The sample's card with formatting has no formatting or no text: fix sampleFormattedCard().")
    }
    return content
}

/// The Cards window on Default with the card form on a new card whose front
/// and back hold `sampleFormattedCard()`'s text and formatting, as the form's
/// bar makes them, as `cards-new-card-formatted` opens it.
func formattedCardFormWindow(model: AppModel) throws -> NSWindow {
    let card = try sampleFormattedCard()
    var state = model.openCardsWindow()
    state.read(with: state.scheduler)
    state.choose(.cards(.deck(Deck.defaultName)))
    state.openNewCardForm()
    guard var draft = state.cardForm?.draft else {
        throw RenderError(description: "The card form didn't open: fix CardsWindowState.openNewCardForm().")
    }
    draft.front.text = card.front
    draft.front.formatting = card.frontHTML.map { Formatting(html: $0) }
    draft.back.text = card.back
    draft.back.formatting = card.backHTML.map { Formatting(html: $0) }
    state.changeDraft(draft)
    let window = CardsWindow(model: model)
    window.makeContent(opening: state)
    return window
}

/// The row of the sample's graduated card in the reviews that waits longest,
/// front first, as the Cards window lists it, and when it's due.
func longestWaitingSampleCard(in engine: Engine) throws -> (row: CardRow, due: Date) {
    let rows = try engine.cardRows(in: .all, with: ReviewSettings.defaults.scheduler)
    let graduated = rows.filter { $0.frontFirst.standing.stage == .graduated }.compactMap { row in
        row.frontFirst.due.map { (row: row, due: $0) }
    }
    let interval = { (way: WayProgress) in way.standing.interval ?? .zero }
    guard let longest = graduated.max(by: { interval($0.row.frontFirst) < interval($1.row.frontFirst) }) else {
        throw RenderError(description: "No sample card graduated: fix sampleEngine(at:).")
    }
    return longest
}

/// How many times `longLogEngine()` forgets its card, past the entries the
/// sample's twelve days gave it, for a log of 350 entries.
let longLogForgets = 347

/// The sample cards' engine, as `sampleEngine(at:)` leaves it, in memory,
/// once the sample's first card was forgotten `longLogForgets` times more,
/// each time it was due, an hour apart once it lapsed, moving the time
/// forward to each, as Lucas's simulated reviews forgot one 342 times
/// (#696).
func longLogEngine() throws -> Engine {
    let (engine, time) = try sampleEngine(at: .inMemory)
    let card = try longLogCard(in: engine)
    let settings = ReviewSettings.defaults
    for _ in 0..<longLogForgets {
        if let due = try engine.standing(of: card.id, with: settings.scheduler).due, due > time.now {
            time.advance(by: due.timeIntervalSince(time.now))
        }
        try engine.record(
            .review(.again), of: card.id, responseTime: .seconds(3), trigger: .reviewNow, settings: settings)
    }
    return engine
}

/// The card `longLogEngine()` forgets: the sample's first.
func longLogCard(in engine: Engine) throws -> Card {
    guard let card = try engine.cards().first else {
        throw RenderError(description: "The sample has no cards: fix SampleCards.swift.")
    }
    return card
}

/// The app's model on the sample cards, once the card of serendipia, which
/// graduated front first, goes both ways, and its back-first way was met,
/// rated Again, and then Good when due, which puts it on the second learning
/// step.
func bothWaysModel() throws -> AppModel {
    let (engine, time) = try sampleEngine(at: .inMemory)
    let settings = ReviewSettings.defaults
    guard let card = try engine.cards().first(where: { $0.front == "serendipia" }) else {
        throw RenderError(description: "No sample card's front is “serendipia”: fix SampleCards.swift.")
    }
    try engine.setBothWays(true, of: [card.id])
    try engine.record(
        .review(.again), of: card.id, way: .backFirst, responseTime: .seconds(9), trigger: .reviewNow,
        settings: settings)
    time.advance(by: hours(1))
    try engine.record(
        .review(.good), of: card.id, way: .backFirst, responseTime: .seconds(5), trigger: .reviewNow,
        settings: settings)
    return try AppModel(engine: engine)
}

/// The one of Ficha's decks whose first card the review panel's window
/// `name` shows (#644), or an error for a window that shows none.
func fichaDeck(shownBy name: Window) throws -> FichaDeck {
    switch name {
    case .panelFichaDeckFlower: return .floresDeArgentina
    case .panelFichaDeckPainting: return .pinturas
    case .panelFichaDeckSculpture: return .esculturas
    case .panelFichaDeckLunfardo: return .lunfardo
    default:
        throw RenderError(description: "\(name.rawValue) shows none of Ficha's decks: fix fichaDeck(shownBy:).")
    }
}

/// The review panel on the sample's card whose front is `front`, as an
/// appearance brings it, new unless `panelCard` says otherwise, on a gradient
/// in a window, so that its Liquid Glass has something to show through, as
/// the README's pictures draw it, growing up to `tallest`.
func panelWindow(
    model: AppModel, on front: String, as panelCard: (Card) -> PanelCard = { .new($0) },
    tallest: CGFloat = .infinity
) throws -> NSWindow {
    guard let card = try model.engine.cards().first(where: { $0.front == front }) else {
        throw RenderError(
            description: "No card's front is “\(front)”: fix SampleCards.swift, or the tool's function that adds it.")
    }
    return panelWindow(showing: model.startAppearance(with: [panelCard(card)]), at: model.size, tallest: tallest)
}

/// The review panel as `panel` shows it, on a gradient in a window, as
/// `panelWindow(model:on:as:tallest:)` draws it. When it asks for Ficha's decks, it
/// reads them as `fichaDecks` holds them, as the app gives it those of its
/// bundle; none while that's nil, since the tool's own bundle has none. Its
/// controls draw as in the key window (`appearsActive`), which `actAsKey`
/// doesn't reach: Flip, Got it and the done panel's See more or Done in the
/// accent color and Kind of in yellow, as with the keyboard. It grows up to
/// `tallest`, as the app's window sets it by its screen, and past it a card
/// scrolls; with none, as the tool's other windows draw it, a card never does,
/// and its picture is what the size asks (ADR 0057).
func panelWindow(
    showing panel: Result<ReviewPanelModel, EngineError>, at size: CardSize, tallest: CGFloat = .infinity,
    readingFichaDecks fichaDecks: [FichaDeck: Result<FichaDeckFile, EngineError>]? = nil
) -> NSWindow {
    var view = ReviewPanelView(model: panel, player: SoundPlayer(), closeWindow: {}, readFichaDecks: { fichaDecks })
    view.maximumHeight = tallest
    let content =
        view
        .sizedAsTheApp(size)
        .environment(\.appearsActive, true)
        .padding(32)
        .background(LinearGradient(colors: [.teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
    let window = AppWindow(title: "Review", content: content)
    if let view = window.contentView {
        window.setContentSize(view.fittingSize)
    }
    return window
}

/// The review panel done, as `panelWindow(model:on:as:tallest:)` draws it, once its
/// one card, the only one of Arte, a deck the tool adds to `model`'s cards,
/// with an emoji, and puts first in the queue new cards come from, was met:
/// "You've met them all", with the sample's deck next in the queue; or, when
/// `offersFichaDeck`, on a Mac with no other cards, with nothing waiting in
/// the queue and one of Ficha's decks to add, which the panel reads from the
/// repo (`fichaDecksInTheRepo(readBy:)`) as the app reads them from its
/// bundle.
func metThemAllPanelWindow(model: AppModel, offersFichaDeck: Bool = false) throws -> NSWindow {
    guard
        let content = CardContent(
            type: nil, front: "La Gioconda", back: "De Leonardo da Vinci, en el Louvre.", tags: [], source: nil)
    else {
        throw RenderError(
            description: """
                The card the tool adds to Arte has a blank front or back: fix \
                metThemAllPanelWindow(model:offersFichaDeck:).
                """)
    }
    let card = try model.engine.create(content, deck: "Arte")
    try model.engine.setEmoji(try Emoji("🎨"), ofDeck: "Arte")
    try model.engine.moveInQueue(deck: "Arte", to: .first)
    let panel = model.startAppearance(with: [.new(card)])
    guard case .success(let opened) = panel else {
        throw RenderError(
            description: """
                The review panel didn't open on Arte's card: \(panel). Fix \
                metThemAllPanelWindow(model:offersFichaDeck:).
                """)
    }
    let metAt = model.now
    try opened.state.answer(.review(.good), responseTime: .seconds(4))
    // Got it puts Arte's new card on its second learning step, 4 hours
    // later; on the sample's, the day's second new card may come once the
    // separation passed.
    let nextCard = NextCard.around(metAt.adding(offersFichaDeck ? .seconds(4 * 60 * 60) : model.settings.separation))
    guard opened.state.nextCard == nextCard else {
        throw RenderError(
            description: """
                Meeting Arte's card didn't say the next card comes \(nextCard): it says \
                \(String(describing: opened.state.nextCard)). Fix model(for:), or the window's description and its \
                line in docs/development.md.
                """)
    }
    guard offersFichaDeck else {
        guard opened.state.metThemAll?.nextInQueue != nil, opened.state.canSeeMore else {
            throw RenderError(
                description: """
                    Meeting Arte's card didn't say it met Arte, with the next deck, under See more? with more of \
                    the sample's cards to bring: fix sampleEngine(at:).
                    """)
        }
        return panelWindow(showing: panel, at: model.size)
    }
    guard opened.state.asksForFichaDecks else {
        throw RenderError(
            description: """
                Meeting Arte's card didn't ask for Ficha's decks, with nothing waiting in the queue: it says \
                \(String(describing: opened.state.metThemAll)). Fix model(for:), so that Arte holds the only cards.
                """)
    }
    return panelWindow(showing: panel, at: model.size, readingFichaDecks: try fichaDecksInTheRepo(readBy: model.engine))
}

/// Makes a card in Default with `front` and `back`, as the Cards window's
/// form makes one by hand, for the panel's plain ends and the menu's line on
/// the next card.
func makeCardByHand(_ front: String, _ back: String, in engine: Engine) throws -> Card {
    guard let content = CardContent(type: nil, front: front, back: back, tags: [], source: nil) else {
        throw RenderError(description: "The card “\(front)” the tool makes has a blank front or back: fix its words.")
    }
    return try engine.create(content)
}

/// The app's model on a Mac whose only card, ubuntu, made by hand, was met
/// at the sample's start, at 9:00 on the 8th, as review now meets it, so
/// it's due at 10:00, `hoursLater` hours after then: at 9:00 no card waits,
/// and at 10:00 ubuntu does.
func oneCardModel(hoursLater: Int) throws -> AppModel {
    let (calendar, start) = try sampleStart()
    let time = ManualTimeSource(now: start)
    let engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    let ubuntu = try makeCardByHand("ubuntu", "Soy porque somos.", in: engine)
    try engine.record(
        .review(.again), of: ubuntu.id, responseTime: .seconds(8), trigger: .reviewNow, settings: .defaults)
    time.advance(by: hours(hoursLater))
    return try AppModel(engine: engine)
}

/// The app's model at 21:00 on the sample's first day, the 8th, an hour
/// before active hours end, on a Mac with three new cards made by hand,
/// ubuntu, petricor and serendipia, with the first two met then, Easy, as
/// review now meets them, when `meetingTwo`: the day's two new cards at
/// Steady, so serendipia waits for Ficha's next day, from 9:00.
func lateInTheDayModel(meetingTwo: Bool) throws -> AppModel {
    let (calendar, start) = try sampleStart()
    let time = ManualTimeSource(now: start)
    let engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    let words = [
        (front: "ubuntu", back: "Soy porque somos."), (front: "petricor", back: "El olor de la tierra mojada."),
        (front: "serendipia", back: "Un hallazgo feliz, por casualidad."),
    ]
    let cards = try words.map { try makeCardByHand($0.front, $0.back, in: engine) }
    time.advance(by: hours(12))
    if meetingTwo {
        for card in cards.prefix(2) {
            try engine.record(
                .review(.easy), of: card.id, responseTime: .seconds(8), trigger: .reviewNow, settings: .defaults)
        }
    }
    return try AppModel(engine: engine)
}

/// What the review panel's end in `state` says, in the parts the plain
/// ends' windows check, for the message of a window that finds it isn't the
/// end it draws.
func plainEndReading(of state: ReviewPanelState) -> String {
    """
    it shows \(String(describing: state.content)), says the next card is \(String(describing: state.nextCard)), \
    \(state.canSeeMore ? "offers" : "doesn't offer") See more, and says it met \
    \(state.metThemAll == nil ? "no deck" : "a deck") in full
    """
}

/// The review panel at its plain end, on `model`, a Mac whose only card,
/// ubuntu, met at 9:00, is due at 10:00 (`oneCardModel(hoursLater:)`): an
/// appearance brings it, answered `rating`. Easy takes it out of its
/// learning steps, due two days later at least, past Ficha's next day, and
/// no new card is left, so the end says "That's all for today." alone
/// (#601); every other rating leaves it on a step, due again today, Got it
/// at 14:00, so the end says "Next card around 14:00." (#602, #601). Either
/// way with Done alone, and no "You've met them all", since a review meets
/// no deck in full.
func donePanelWindow(model: AppModel, answering rating: Rating) throws -> NSWindow {
    guard let card = try model.engine.cards().first else {
        throw RenderError(description: "The tool's Mac has no card: fix oneCardModel(hoursLater:).")
    }
    let panel = model.startAppearance(with: [.review(card)])
    guard case .success(let opened) = panel else {
        throw RenderError(
            description: """
                The review panel didn't open on the tool's card: \(panel). Fix donePanelWindow(model:answering:).
                """)
    }
    try opened.state.answer(.review(rating), responseTime: .seconds(4))
    let saysIt =
        switch opened.state.nextCard {
        case .around?: rating != .easy
        case .notToday?: rating == .easy
        case .tomorrow?, .allForNow?, nil: false
        }
    guard opened.state.content == .done, !opened.state.canSeeMore, opened.state.metThemAll == nil, saysIt else {
        let end = rating == .easy ? "says that's all for today alone" : "says when the next card comes"
        throw RenderError(
            description: """
                Rating the tool's one card \(rating.rawValue) didn't reach the plain end that \(end): \
                \(plainEndReading(of: opened.state)). Fix oneCardModel(hoursLater:) or \
                donePanelWindow(model:answering:).
                """)
    }
    return panelWindow(showing: panel, at: model.size)
}

/// The review panel at its plain end, on `model`, at 21:00 with three new
/// cards (`lateInTheDayModel(meetingTwo:)`, none met): an appearance brings
/// ubuntu and petricor, answered Easy, the day's two new cards, so
/// serendipia waits for Ficha's next day, and the end says "That's all for
/// today." with "More tomorrow, from 9:00." (#601).
func doneForTodayPanelWindow(model: AppModel) throws -> NSWindow {
    let cards = try model.engine.cards().prefix(2)
    let panel = model.startAppearance(with: cards.map { PanelCard.new($0) })
    guard case .success(let opened) = panel, opened.state.cards.count == 2 else {
        throw RenderError(
            description: """
                The review panel didn't open on the tool's first two cards: \(panel). Fix \
                lateInTheDayModel(meetingTwo:).
                """)
    }
    for _ in cards {
        try opened.state.answer(.review(.easy), responseTime: .seconds(4))
    }
    guard opened.state.content == .done, !opened.state.canSeeMore, opened.state.metThemAll == nil,
        case .tomorrow? = opened.state.nextCard
    else {
        throw RenderError(
            description: """
                Answering the day's two new cards didn't reach the plain end that says more come tomorrow: \
                \(plainEndReading(of: opened.state)). Fix lateInTheDayModel(meetingTwo:) or \
                doneForTodayPanelWindow(model:).
                """)
    }
    return panelWindow(showing: panel, at: model.size)
}

/// The review panel at its plain end, on `model`, a Mac whose only card,
/// ubuntu, met at 9:00, is due at 10:00 (`oneCardModel(hoursLater:)`): an
/// appearance brings it, and it's set aside from the panel's ⋯ menu, so no
/// card is left in the reviews, and the end says "That's all for now."
/// (#601).
func allForNowPanelWindow(model: AppModel) throws -> NSWindow {
    guard let card = try model.engine.cards().first else {
        throw RenderError(description: "The tool's Mac has no card: fix oneCardModel(hoursLater:).")
    }
    let panel = model.startAppearance(with: [.review(card)])
    guard case .success(let opened) = panel else {
        throw RenderError(
            description: "The review panel didn't open on the tool's card: \(panel). Fix allForNowPanelWindow(model:).")
    }
    try opened.state.setAside()
    guard opened.state.content == .done, !opened.state.canSeeMore, opened.state.nextCard == .allForNow else {
        throw RenderError(
            description: """
                Setting the tool's one card aside didn't reach the plain end that says that's all for now: it says \
                \(String(describing: opened.state.nextCard)). Fix allForNowPanelWindow(model:).
                """)
    }
    return panelWindow(showing: panel, at: model.size)
}

/// The app's model on a Mac back from thirteen weeks away, as FichaKit's
/// `ReviewsADayTests` has it (ADR 0046): 78 cards of Palabras, a deck the
/// tool makes, met at the sample's start, each rated Easy, so it graduated,
/// and Ficha's day thirteen weeks later, at 9, with every one due, once
/// `reviewed` of them were reviewed by review now, in the order it brings
/// them, each rated Good.
func backAfterABreakModel(reviewed: Int) throws -> AppModel {
    let (calendar, start) = try sampleStart()
    let time = ManualTimeSource(now: start)
    let engine = try Engine(location: .inMemory, time: time, ids: CountingIDSource(), calendar: calendar)
    let settings = ReviewSettings.defaults
    for number in 1...78 {
        guard
            let content = CardContent(
                type: nil, front: "palabra \(number)", back: "La palabra número \(number).", tags: [], source: nil)
        else {
            throw RenderError(
                description: "A card the tool makes has a blank front or back: fix backAfterABreakModel(reviewed:).")
        }
        let card = try engine.create(content, deck: "Palabras")
        try engine.record(
            .review(.easy), of: card.id, responseTime: .seconds(8), trigger: .reviewNow, settings: settings)
    }
    time.advance(by: hours(13 * 7 * 24))
    var left = reviewed
    while left > 0 {
        let cards = try engine.reviewNow(settings).prefix(left)
        guard !cards.isEmpty else {
            throw RenderError(
                description: """
                    Review now brought no card with \(left) of the \(reviewed) reviews to go: fix \
                    backAfterABreakModel(reviewed:).
                    """)
        }
        for card in cards {
            try engine.record(
                .review(.good), of: card.card.id, way: card.way, responseTime: .seconds(4), trigger: .reviewNow,
                settings: settings)
        }
        left -= cards.count
    }
    return try AppModel(engine: engine)
}

/// The review panel done, as `panelWindow(model:on:as:tallest:)` draws it, once an
/// appearance brought the last review the day's reviews a day leave on
/// `model`'s cards, as `backAfterABreakModel(reviewed:)` makes them, and
/// Lucas rated it Good: "See more?", with how many wait for another day.
func waitingPanelWindow(model: AppModel) throws -> NSWindow {
    let panel = model.startAppearance(with: try model.engine.reviewNow(model.settings))
    guard case .success(let opened) = panel, opened.state.cards.count == 1 else {
        throw RenderError(
            description: """
                The appearance didn't open on the day's last review: \(panel). Fix \
                backAfterABreakModel(reviewed:).
                """)
    }
    try opened.state.answer(.review(.good), responseTime: .seconds(4))
    guard opened.state.waitingForAnotherDay != nil else {
        throw RenderError(
            description: """
                The panel's end doesn't say how many wait once the day's 20 were reviewed: it says \
                \(String(describing: opened.state.content)). Fix backAfterABreakModel(reviewed:).
                """)
    }
    // The 58 past the day's 20 wait for Ficha's next day, whose active hours
    // start at 9:00.
    guard case .tomorrow? = opened.state.nextCard else {
        throw RenderError(
            description: """
                The panel's end doesn't say, under See more?, that more come tomorrow once the day's 20 were \
                reviewed: it says \(String(describing: opened.state.nextCard)). Fix backAfterABreakModel(reviewed:).
                """)
    }
    return panelWindow(showing: panel, at: model.size)
}

/// The menu under Ficha's icon, its content in a window, as SwiftUI lays it
/// out there: its items as buttons, its lines as text and its separators as
/// lines. The menu itself is a `MenuBarExtra`'s, which AppKit
/// draws only while the menu is open, and opening it takes the mouse: its
/// content shows which lines the menu has, and in what order, not how it
/// looks.
func menuWindow(model: AppModel) -> NSWindow {
    let content = VStack(alignment: .leading) {
        MenuContent(
            model: model, openReviewPanel: {}, openCards: {}, openSettings: {},
            openBackupSettings: {}, openSyncSettings: {},
            checkAppearance: { nil }, timeMoved: {},
            secondDevice: SecondDeviceActions(openCards: {}, reviewNow: {}, syncNow: {}), showWelcomePage: {})
    }
    .padding()
    .fixedSize()
    let window = AppWindow(title: "Menu", content: content)
    if let view = window.contentView {
        window.setContentSize(view.fittingSize)
    }
    return window
}

/// The menu's content, as `menuWindow(model:)` draws it, once `model` says
/// when the next card comes while no card waits, as `isWanted` takes it,
/// so the menu has its line on the next card at its top, which `line` gives
/// as the window's description says it (#601).
func nextCardMenuWindow(model: AppModel, saying line: String, as isWanted: (NextCard) -> Bool) throws -> NSWindow {
    guard let due = model.progress?.due, let shown = model.nextCard?.menuLine(due: due), isWanted(shown) else {
        throw RenderError(
            description: """
                The menu doesn't say “\(line)” at its top: \(String(describing: model.progress?.due)) due, and \
                the next card \(String(describing: model.nextCard)). Fix the window's case in model(for:).
                """)
    }
    return menuWindow(model: model)
}

/// Settings, at the size it opens at, on `tab`, scrolled to its foot when
/// `section` is one of the tab's (`SettingsScroll`), with its six tabs, as
/// in a build signed for iCloud, such as Lucas's: a model with no Sync tab
/// gets one, on sync as the sample's engine has it, off.
func settingsTabWindow(model: AppModel, openingOn tab: SettingsTab, at section: SettingsSection? = nil) -> NSWindow {
    if model.sync == nil {
        model.sync = model.engine.openSyncTab()
    }
    let window = AppWindow(
        tabs: SettingsTabViewController(
            model: model, closeReviewPanel: {}, openDiagnostics: {}, openingOn: tab, at: section))
    if let content = window.contentView {
        window.setContentSize(content.fittingSize)
    }
    return window
}

/// The window the keyboard goes to while `window` is open, as AppKit makes it
/// the key window: the sheet `window` has open, or `window` itself.
func keyWindow(of window: NSWindow) -> NSWindow {
    var key = window
    while let sheet = key.attachedSheet {
        key = sheet
    }
    return key
}

/// Clicks `mouseClick`'s point, in points from the window's top-left corner,
/// with its modifier keys held down, as the mouse would. The click goes to the
/// sheet the window has open, which takes the clicks until it closes, or else
/// to the window, and straight to the view under it, which a window does only
/// in the active app.
func click(_ mouseClick: MouseClick, in window: NSWindow) throws {
    // On the screen, from its bottom-left corner, as windows' frames are.
    let point = CGPoint(x: window.frame.minX + mouseClick.point.x, y: window.frame.maxY - mouseClick.point.y)
    let target = keyWindow(of: window)
    guard target === window || target.frame.contains(point) else {
        let left = target.frame.minX - window.frame.minX
        let top = window.frame.maxY - target.frame.maxY
        throw RenderError(
            description: """
                --click \(mouseClick.name) misses the sheet the window has open, which takes the clicks until it \
                closes: click inside it, at x \(String(format: "%g–%g", left, left + target.frame.width)) and y \
                \(String(format: "%g–%g", top, top + target.frame.height)).
                """)
    }
    let location = CGPoint(x: point.x - target.frame.minX, y: point.y - target.frame.minY)
    guard let frameView = target.contentView?.superview, let view = frameView.hitTest(location) else {
        throw RenderError(
            description: """
                --click \(mouseClick.name) lands outside the window, which is \
                \(String(format: "%g × %g", window.frame.width, window.frame.height)) pt: click inside it.
                """)
    }
    let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].map { type in
        guard
            let event = NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: mouseClick.modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1)
        else {
            throw RenderError(description: "Couldn't make the click --click \(mouseClick.name). \(whenMacOSRefuses)")
        }
        return event
    }
    // As the window does with a click: the nearest view that takes the keyboard
    // gets it.
    var responder: NSView? = view
    while let candidate = responder, !candidate.acceptsFirstResponder {
        responder = candidate.superview
    }
    if let responder {
        target.makeFirstResponder(responder)
    }
    // AppKit's views, like the table's rows and headers, follow the mouse until
    // it's released, reading the release from the app's queue; macOS 26's
    // buttons, SwiftUI's and an alert's, don't react to a click sent this way.
    NSApplication.shared.postEvent(events[1], atStart: false)
    view.mouseDown(with: events[0])
    if let up = NSApplication.shared.nextEvent(
        matching: .leftMouseUp, until: .distantPast, inMode: .default, dequeue: true)
    {
        view.mouseUp(with: up)
    }
}

/// Makes `press` as AppKit sends it to the key window, the window or the sheet
/// it has open: first to the app's monitor of the keys that change its size,
/// `model`'s (`SizeKeys`), as the app's `sendEvent` does before any window
/// sees a press; then as a key equivalent, which a SwiftUI button's keyboard
/// shortcut takes; then to the main menu, whose Edit menu takes ⌘A, ⌘C or ⌘Z;
/// and then, when nothing took it, to what holds the focus. The press is made
/// as the keyboard makes it, from its key's code, and never posted: the Mac's
/// keyboard layout says what it types, and AppKit matches it to the shortcuts
/// as it does the keyboard's, which ⇧⌘Z needs to reach Redo.
func press(_ press: KeyPress, in window: NSWindow, model: AppModel) throws(RenderError) {
    let target = keyWindow(of: window)
    guard let code = CGKeyCode(exactly: press.code),
        let keyboardEvent = CGEvent(
            keyboardEventSource: CGEventSource(stateID: .privateState), virtualKey: code, keyDown: true)
    else {
        throw RenderError(description: "Couldn't make a keyboard event for --key \(press.name). \(whenMacOSRefuses)")
    }
    // AppKit's modifier flags and Quartz's share their bits, IOKit's `NX_` masks.
    keyboardEvent.flags = CGEventFlags(rawValue: UInt64(press.modifiers.rawValue))
    guard let shortcut = NSEvent(cgEvent: keyboardEvent), let characters = shortcut.characters,
        let unmodified = shortcut.charactersIgnoringModifiers
    else {
        throw RenderError(
            description: "AppKit couldn't read the keyboard event for --key \(press.name). \(whenMacOSRefuses)")
    }
    if let character = press.character, unmodified.lowercased() != character {
        throw RenderError(
            description: """
                This Mac's keyboard layout types "\(unmodified)" with the key that types "\(character)" on a US \
                keyboard, and --key presses keys by their place on one: switch to a layout with its letters and \
                digits, like ABC, Spanish or Latin American, in System Settings › Keyboard › Text Input.
                """)
    }
    // The press as an event of the key window's, which the size keys need to
    // find the window they're pressed in, and a text field to move the focus
    // with Tab.
    guard
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: press.modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber, context: nil,
            characters: characters, charactersIgnoringModifiers: unmodified, isARepeat: false, keyCode: code)
    else {
        throw RenderError(description: "Couldn't make the key event for --key \(press.name). \(whenMacOSRefuses)")
    }
    if SizeKeys.handle(event, model: model) || target.performKeyEquivalent(with: shortcut)
        || NSApplication.shared.mainMenu?.performKeyEquivalent(with: shortcut) == true
    {
        return
    }
    // What holds the focus gets the press.
    (target.firstResponder ?? target).keyDown(with: event)
}

/// Types `text` into what holds the focus in the key window, the window or the
/// sheet it has open, as the keyboard's input does: in a text field, into its
/// field editor.
func typeText(_ text: String, in window: NSWindow) throws(RenderError) {
    guard let input = keyWindow(of: window).firstResponder as? NSTextInputClient else {
        throw RenderError(
            description: """
                Nothing to type "\(text)" into: the focus is on \(focus(in: window)). Click a text field, or press \
                its shortcut, before --type.
                """)
    }
    input.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
}

/// What holds the focus in the key window, the window or the sheet it has
/// open: its first responder, by class. For a field editor, which types into
/// a text field, also the field and its placeholder, which tell the fields
/// apart; for another text view, such as a side's text in the card form, the
/// accessibility label of the first view from it up its superviews that has
/// one, which VoiceOver reads and tells them apart: SwiftUI may give the
/// label to a view that holds the text view rather than to it.
func focus(in window: NSWindow) -> String {
    let target = keyWindow(of: window)
    let place = target === window ? "" : ", in the sheet"
    guard let responder = target.firstResponder, responder !== target else {
        return target === window ? "the window itself" : "the sheet itself"
    }
    let name = String(describing: type(of: responder))
    guard let editor = responder as? NSTextView else {
        return name + place
    }
    guard editor.isFieldEditor, let field = editor.delegate as? NSTextField else {
        var label: String?
        var view: NSView? = editor
        while let current = view, label == nil {
            label = current.accessibilityLabel().flatMap { $0.isEmpty ? nil : $0 }
            view = current.superview
        }
        return name + (label.map { " \"\($0)\"" } ?? "") + place
    }
    let placeholder = field.placeholderString.map { " \"\($0)\"" } ?? ""
    return "\(name), the field editor of \(type(of: field))\(placeholder)\(place)"
}

/// AppKit's `beginSheet(_:completionHandler:)` and
/// `beginCriticalSheet(_:completionHandler:)`, called by their address.
typealias SheetOpening = @convention(c) (NSWindow, Selector, NSWindow, AnyObject?) -> Void

/// The subclasses the tool made as it ran, by the window class each one
/// subclasses.
var keyWindowClasses: [ObjectIdentifier: AnyClass] = [:]

/// Why a sheet the window opened couldn't act as the key window, if one
/// couldn't: the action that opened it fails with it.
var sheetError: RenderError?

/// Makes `window` act and look as the key window, the one the keyboard and
/// clicks go to: views check it before they react to a click, and macOS draws
/// its title bar's buttons in color, though not its selections. This tool's app
/// never becomes active, so it doesn't take Lucas's keyboard, and none of its
/// windows can become key. The window becomes an instance of a subclass, made
/// as the tool runs, that says it's the key window, and the main one when
/// `isMain`, and overrides AppKit's private `_hasActiveAppearance`: fine for a
/// tool that draws pictures, never for the app. A sheet the window opens, as
/// SwiftUI's sheets, alerts and confirmations are, goes below the desktop
/// picture with it before macOS shows it, and acts as the key window the same
/// way, as AppKit makes it while it's open.
func actAsKey(_ window: NSWindow, isMain: Bool) throws(RenderError) {
    let base: AnyClass = type(of: window)
    if let subclass = keyWindowClasses[ObjectIdentifier(base)] {
        object_setClass(window, subclass)
        return
    }
    guard let subclass: AnyClass = objc_allocateClassPair(base, "RenderKeyWindow\(keyWindowClasses.count + 1)", 0)
    else {
        throw RenderError(description: "Couldn't make the window act as the key window. \(whenMacOSRefuses)")
    }
    let yes: @convention(block) (NSWindow) -> Bool = { _ in true }
    var getters = [#selector(getter: NSWindow.isKeyWindow), NSSelectorFromString("_hasActiveAppearance")]
    if isMain {
        getters.append(#selector(getter: NSWindow.isMainWindow))
    }
    for getter in getters {
        class_addMethod(subclass, getter, imp_implementationWithBlock(yes), "B@:")
    }
    let openings = [
        #selector(NSWindow.beginSheet(_:completionHandler:)),
        #selector(NSWindow.beginCriticalSheet(_:completionHandler:)),
    ]
    for opening in openings {
        guard let inherited = class_getMethodImplementation(base, opening) else {
            throw RenderError(description: "Couldn't keep the window's sheets offscreen. \(whenMacOSRefuses)")
        }
        let open = unsafeBitCast(inherited, to: SheetOpening.self)
        let keepingOffscreen: @convention(block) (NSWindow, NSWindow, AnyObject?) -> Void = { parent, sheet, handler in
            sheet.level = belowDesktop
            sheet.ignoresMouseEvents = true
            do throws(RenderError) {
                try actAsKey(sheet, isMain: false)
            } catch {
                sheetError = error
            }
            open(parent, opening, sheet, handler)
        }
        class_addMethod(subclass, opening, imp_implementationWithBlock(keepingOffscreen), "v@:@@?")
    }
    objc_registerClassPair(subclass)
    keyWindowClasses[ObjectIdentifier(base)] = subclass
    object_setClass(window, subclass)
}

/// Makes the app say `window` is its main window, and that its key window is
/// the sheet `window` has open, or `window` itself, though the app never
/// becomes active: the Edit menu's actions, which go to what holds the focus
/// in the key window, reach it as in the app. The app becomes an instance of a
/// subclass made as the tool runs, as the window does.
func makeKeyWindowOfApp(_ window: NSWindow) throws(RenderError) {
    let app = NSApplication.shared
    guard let subclass: AnyClass = objc_allocateClassPair(type(of: app), "RenderApplication", 0) else {
        throw RenderError(description: "Couldn't make the window the app's key window. \(whenMacOSRefuses)")
    }
    let key: @convention(block) (NSApplication) -> NSWindow = { _ in keyWindow(of: window) }
    let main: @convention(block) (NSApplication) -> NSWindow = { _ in window }
    class_addMethod(subclass, #selector(getter: NSApplication.keyWindow), imp_implementationWithBlock(key), "@@:")
    class_addMethod(subclass, #selector(getter: NSApplication.mainWindow), imp_implementationWithBlock(main), "@@:")
    objc_registerClassPair(subclass)
    object_setClass(app, subclass)
}

/// Gives the app the Edit menu's shortcuts SwiftUI gives it, in the main
/// menu's only menu: the app's others hold shortcuts that quit it or hide or
/// minimize its windows.
func installEditMenu() {
    let edit = NSMenu(title: "Edit")
    for item in editMenuItems {
        let menuItem = NSMenuItem(title: item.title, action: NSSelectorFromString(item.action), keyEquivalent: item.key)
        menuItem.keyEquivalentModifierMask = item.modifiers
        edit.addItem(menuItem)
    }
    let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
    editItem.submenu = edit
    let menuBar = NSMenu(title: "Main")
    menuBar.addItem(editItem)
    NSApplication.shared.mainMenu = menuBar
}

/// Gives the app a pasteboard of its own in place of the general one, which
/// the Edit menu's Cut, Copy and Paste use, so the tool never pastes Lucas's
/// clipboard into a picture, nor changes it while he works. The tool releases
/// it when it's done.
func usePasteboardOfItsOwn() throws(RenderError) -> NSPasteboard {
    let pasteboard = NSPasteboard.withUniqueName()
    guard let general = class_getClassMethod(NSPasteboard.self, #selector(getter: NSPasteboard.general)) else {
        throw RenderError(
            description: """
                Couldn't give the tool a pasteboard of its own, so it stopped before Cut, Copy or Paste could reach \
                yours. \(whenMacOSRefuses)
                """)
    }
    let own: @convention(block) (AnyObject) -> NSPasteboard = { _ in pasteboard }
    method_setImplementation(general, imp_implementationWithBlock(own))
    return pasteboard
}

/// Lets the window draw and react for `seconds`. A sheet it opens meanwhile
/// that couldn't act as the key window fails the tool.
func wait(_ seconds: TimeInterval) throws(RenderError) {
    RunLoop.main.run(until: Date.now.addingTimeInterval(seconds))
    if let sheetError {
        throw sheetError
    }
}

/// Saves the window as a PNG at `output`, as the screen draws it, without
/// its shadow. On macOS 26, `screencapture -l` takes a window with the
/// sheet it has open, over it where macOS puts it.
func savePicture(of window: NSWindow, to output: URL) throws {
    try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
    let screencapture = Process()
    screencapture.executableURL = URL(filePath: "/usr/sbin/screencapture")
    screencapture.arguments = ["-x", "-o", "-l", "\(window.windowNumber)", output.path(percentEncoded: false)]
    try screencapture.run()
    screencapture.waitUntilExit()
    guard screencapture.terminationStatus == 0 else {
        throw RenderError(
            description: """
                screencapture couldn't take the window's picture (exit \(screencapture.terminationStatus)). Check \
                that the terminal running the tool has Screen & System Audio Recording in System Settings › Privacy \
                & Security.
                """)
    }
}

/// The app's String Catalog, through the tool's link to `App/`.
let renderCatalog = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "App/Localizable.xcstrings")

/// Gives the tool the app's texts, in English, as the app has them, with the
/// Mac's own formats. Run it before anything reads a text or a format:
/// Foundation and AppKit read the language once.
///
/// The texts go where SwiftUI and `String(localized:)` look for them, the
/// tool's main bundle, the folder its executable is in: the tool compiles the
/// app's String Catalog there, as Xcode compiles it into the app, with
/// `xcstringstool`, Xcode's own tool, into an `.lproj` folder, which holds the
/// texts that differ from their key, such as those with plural variations.
/// The language is the user default macOS keeps it in, `AppleLanguages`, set
/// as a launch argument would set it, as Xcode's scheme options do, so that
/// the tool draws in English on a Mac in any language, as Ficha shows itself
/// there. Our own: the compiled catalog beside the executable, and the default
/// set by the tool itself.
func useTheAppsTexts() throws(RenderError) {
    // SwiftPM's `.build/debug` is a link to the folder.
    let bundle = Bundle.main.bundleURL.resolvingSymlinksInPath()
    // The folders an earlier run compiled go first, since the catalog may no
    // longer have their texts, or their languages. SwiftPM puts nothing of its
    // own in `.lproj` folders there: it keeps resources in bundles.
    do {
        for folder in try FileManager.default.contentsOfDirectory(at: bundle, includingPropertiesForKeys: nil)
        where folder.pathExtension == "lproj" {
            try FileManager.default.removeItem(at: folder)
        }
    } catch {
        throw RenderError(
            description: """
                Couldn't remove the texts an earlier run compiled, the .lproj folders in \
                \(bundle.path(percentEncoded: false)): \(error.localizedDescription) Remove them yourself, and \
                render again.
                """)
    }
    let xcstringstool = Process()
    xcstringstool.executableURL = URL(filePath: "/usr/bin/xcrun")
    xcstringstool.arguments = [
        "xcstringstool", "compile", renderCatalog.path(percentEncoded: false),
        "--output-directory", bundle.path(percentEncoded: false),
    ]
    do {
        try xcstringstool.run()
    } catch {
        throw RenderError(
            description: """
                Couldn't run xcrun, which runs xcstringstool to compile App/Localizable.xcstrings: \
                \(error.localizedDescription) Check that Xcode's command line tools are installed, with \
                xcode-select -p, and render again.
                """)
    }
    xcstringstool.waitUntilExit()
    guard xcstringstool.terminationStatus == 0 else {
        throw RenderError(
            description: """
                xcstringstool couldn't compile App/Localizable.xcstrings (exit \(xcstringstool.terminationStatus)), \
                as it says above: fix the catalog, which make strings writes, and render again.
                """)
    }
    var defaults = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
    defaults["AppleLanguages"] = ["en"]
    UserDefaults.standard.setVolatileDomain(defaults, forName: UserDefaults.argumentDomain)
}

/// The app's asset catalog, with the real Ficha's menu-bar icon, through the
/// tool's link to `App/`.
let renderSymbols = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "App/Symbols.xcassets")

/// Gives the tool the app's images, such as the real Ficha's menu-bar icon,
/// which the Welcome page draws in its animation and its sentence. Run it
/// before any window draws.
///
/// SwiftUI's `Image(_:bundle:)` looks for them in the tool's main bundle, the
/// folder its executable is in, as in the app's: the tool compiles the app's
/// asset catalog there, as Xcode compiles it into the app, with `actool`,
/// Xcode's own tool, into an `Assets.car`. SwiftPM's command-line build
/// compiles no asset catalog, so `Package.swift` leaves it out. Then it draws
/// the real Ficha's symbol from there, as the views do, and stops when it
/// draws nothing. Our own: the compiled catalog beside the executable, as
/// `useTheAppsTexts()` does with the texts.
func useTheAppsSymbols() throws(RenderError) {
    // SwiftPM's `.build/debug` is a link to the folder.
    let bundle = Bundle.main.bundleURL.resolvingSymlinksInPath()
    let compiled = bundle.appending(path: "Assets.car")
    // The one an earlier run compiled goes first, so a catalog that doesn't
    // compile now never leaves the tool drawing the last one.
    do {
        if FileManager.default.fileExists(atPath: compiled.path(percentEncoded: false)) {
            try FileManager.default.removeItem(at: compiled)
        }
    } catch {
        throw RenderError(
            description: """
                Couldn't remove the images an earlier run compiled, \(compiled.path(percentEncoded: false)): \
                \(error.localizedDescription) Remove it yourself, and render again.
                """)
    }
    // actool writes what the catalog adds to the app's Info.plist, which the
    // tool has none of, so it goes to a scratch file, which goes as it ends.
    let partialInfoPlist = URL.temporaryDirectory.appending(path: "RenderSymbols-\(UUID().uuidString).plist")
    defer { try? FileManager.default.removeItem(at: partialInfoPlist) }
    let actool = Process()
    actool.executableURL = URL(filePath: "/usr/bin/xcrun")
    actool.arguments = [
        "actool", renderSymbols.path(percentEncoded: false),
        "--compile", bundle.path(percentEncoded: false),
        "--platform", "macosx", "--target-device", "mac", "--minimum-deployment-target", "26.0",
        "--output-partial-info-plist", partialInfoPlist.path(percentEncoded: false),
        "--output-format", "human-readable-text", "--warnings",
    ]
    do {
        try actool.run()
    } catch {
        throw RenderError(
            description: """
                Couldn't run xcrun, which runs actool to compile App/Symbols.xcassets: \
                \(error.localizedDescription) Check that Xcode's command line tools are installed, with \
                xcode-select -p, and render again.
                """)
    }
    actool.waitUntilExit()
    guard actool.terminationStatus == 0 else {
        throw RenderError(
            description: """
                actool couldn't compile App/Symbols.xcassets (exit \(actool.terminationStatus)), as it says above: \
                fix the catalog, such as a symbol's SVG, which Xcode's asset catalog editor and the SF Symbols \
                app's File › Validate Templates check, and render again.
                """)
    }
    // actool may say what's wrong with a catalog and still exit with 0.
    guard FileManager.default.fileExists(atPath: compiled.path(percentEncoded: false)) else {
        throw RenderError(
            description: """
                actool left no Assets.car in \(bundle.path(percentEncoded: false)) from App/Symbols.xcassets, \
                for what it says above: fix the catalog, such as a symbol's SVG, which Xcode's asset catalog editor \
                and the SF Symbols app's File › Validate Templates check, and render again.
                """)
    }
    // `Image(menuBarSymbol:)` draws the real Ficha's symbol from the main
    // bundle, so the tool draws it there too, the same way, with SwiftUI's
    // `Image(_:bundle:)`: an Assets.car the main bundle doesn't read would
    // leave the Welcome page's animation and sentence with no icon, and no
    // error. AppKit's `NSImage(symbolName:bundle:variableValue:)` finds
    // nothing in a bundle with no identifier, as the tool's executable has
    // no Info.plist, though SwiftUI draws it, as a run on a Mac showed.
    if case .ownSymbol(let name) = AppVariant.real.menuBarSymbol,
        (ImageRenderer(content: Image(name, bundle: .main)).cgImage?.width ?? 0) == 0
    {
        throw RenderError(
            description: """
                App/Symbols.xcassets compiled into \(compiled.path(percentEncoded: false)), but the symbol \(name) \
                drew nothing from the tool's main bundle, \(bundle.path(percentEncoded: false)), where the views look \
                for it: check that the catalog has a symbol set named \(name), as AppVariant.menuBarSymbol names it. \
                If it has, actool likely skipped the set because it rejected its SVG with only a warning: look above \
                for what actool said about \(name)'s SVG, which the SF Symbols app's File › Validate Templates also \
                checks, fix it, and render again.
                """)
    }
}

do {
    // The app's files go to a scratch home, never to Lucas's.
    guard ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"] != nil else {
        throw RenderError(description: "Run the tool through make render, which gives it a scratch home.\n\(usage)")
    }
    // Its preferences don't: macOS keeps the tool's, such as the window's
    // frame and the deck the last card was added to, in your home's
    // Library/Preferences/Render.plist, whatever CFFIXED_USER_HOME says. The
    // tool empties them as it starts, so the window opens as it does the first
    // time, and as it ends, so none is left there.
    let preferencesDomain = ProcessInfo.processInfo.processName
    UserDefaults.standard.removePersistentDomain(forName: preferencesDomain)
    defer { UserDefaults.standard.removePersistentDomain(forName: preferencesDomain) }
    let request = try request(from: Array(CommandLine.arguments.dropFirst()))
    guard let name = request.window else {
        throw RenderError(description: "Which window? Name one.\n\(usage)")
    }
    guard request.panelTallest == nil || Window.panelsWithATallest.contains(name) else {
        throw RenderError(
            description: """
                --panel-tallest goes with \(Window.panelsWithATallest.map(\.rawValue).joined(separator: ", ")), \
                not \(name.rawValue).
                \(usage)
                """)
    }
    guard request.frame == nil || [.welcome, .welcomeAnswers, .settingAnimation].contains(name) else {
        throw RenderError(
            description: """
                --frame goes with welcome, welcome-answers or setting-animation, whose animation it stills, not \
                \(name.rawValue).
                \(usage)
                """)
    }
    let animatesASetting = [.settingAnimation, .settingAnimationStill].contains(name)
    guard animatesASetting == (request.setting != nil) else {
        throw RenderError(
            description: animatesASetting
                ? "\(name.rawValue) needs --setting, the setting whose animation it draws.\n\(usage)"
                : "--setting goes with setting-animation and setting-animation-still, not \(name.rawValue).\n\(usage)")
    }
    // The times the windows show, such as "Next card around 14:00.", by the
    // sample's calendar's time zone, Buenos Aires's, which the engines decide
    // with, so a picture says what its description says on a Mac in any time
    // zone, in the Mac's time format.
    NSTimeZone.default = try sampleStart().calendar.timeZone
    try useTheAppsTexts()
    try useTheAppsSymbols()
    let pasteboard = try usePasteboardOfItsOwn()
    defer { pasteboard.releaseGlobally() }
    NSApplication.shared.setActivationPolicy(.accessory)
    // The app's appearance, which its sheets take too.
    NSApplication.shared.appearance = NSAppearance(named: request.isDark ? .darkAqua : .aqua)
    installEditMenu()
    // The data folder a window may leave in the scratch home goes as the
    // tool ends.
    defer { try? FileManager.default.removeItem(at: renderDataFolder) }
    // The sound file `--copy-sound` copies, which goes too.
    let copiedSound = URL.temporaryDirectory.appending(path: "RenderSound-\(UUID().uuidString).wav")
    defer { try? FileManager.default.removeItem(at: copiedSound) }
    let model = try model(for: name)
    // The tool has no bundle with Ficha's decks: a window that shows them
    // reads them from the repo itself, so every other picture shows none.
    model.readsFichaDecks = false
    // The app's size, which every window draws at, as Settings' Size row
    // and ⌘+ and ⌘− set it, and the review panel, drawn alone, takes from
    // the model too (`panelWindow(showing:at:tallest:readingFichaDecks:)`).
    model.appSize.choose(request.size)
    let window = try window(
        name, model: model, frame: request.frame, panelTallest: request.panelTallest, setting: request.setting)
    window.level = belowDesktop
    window.ignoresMouseEvents = true
    try actAsKey(window, isMain: true)
    try makeKeyWindowOfApp(window)
    window.orderFrontRegardless()
    try wait(1.5)
    // The chosen one of Ficha's decks or folders, in its sidebar's Ficha's
    // Decks section, below Your Decks.
    if [.cardsFichaDeckWords, .cardsFichaDeckPicture, .cardsFichaDeckFlower, .cardsFichaFolder].contains(name) {
        try scrollSidebarToSelection(of: window)
        try wait(0.5)
    }
    // The card's review log, which Details puts below its numbers, past
    // what the window shows at its first size once the card has a few
    // reviews.
    let showsReviewLog: [Window] = [
        .cardsCardDetails, .cardsBothWays, .cardsBothWaysBackFirst, .cardsLongLog, .cardsLongLogMore,
        .statisticsLongLog,
    ]
    if showsReviewLog.contains(name) {
        try scrollDetailToEnd(of: window)
        try wait(0.5)
    }
    for action in request.actions {
        switch action {
        case .click(let mouseClick): try click(mouseClick, in: window)
        case .key(let keyPress): try press(keyPress, in: window, model: model)
        case .type(let text): try typeText(text, in: window)
        case .copyImage(let picture):
            pasteboard.clearContents()
            pasteboard.setData(try picture.png(), forType: .png)
        case .copySound:
            try writeSampleTone(seconds: 12, to: copiedSound)
            pasteboard.clearContents()
            pasteboard.writeObjects([copiedSound as NSURL])
        }
        try wait(0.5)
        print("\(action): the focus is on \(focus(in: window))")
    }
    // The setting whose animation it draws, a frame of the animation, a
    // size other than 100% and a panel's tallest name the PNG, so that each
    // keeps its own picture.
    let frameName = request.frame.map { "-\($0)" } ?? ""
    let settingName = request.setting.map { "-\($0.rawValue)" } ?? ""
    let sizeName = request.size == .normal ? "" : "-size-\(request.size.percent)"
    let tallestName = request.panelTallest.map { "-tallest-\($0)" } ?? ""
    let modeName = request.isDark ? "dark" : "light"
    let fileName = "\(name.rawValue)\(settingName)\(frameName)\(sizeName)\(tallestName)-\(modeName).png"
    let output = request.output ?? URL(filePath: ".build/render/\(fileName)")
    try savePicture(of: window, to: output)
    print(
        "\(output.path(percentEncoded: false)): a \(Int(window.frame.width)) × \(Int(window.frame.height)) pt window"
    )
} catch {
    FileHandle.standardError.write(Data("render: \(error)\n".utf8))
    exit(1)
}
