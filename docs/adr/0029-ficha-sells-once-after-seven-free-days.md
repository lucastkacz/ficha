# Ficha sells once, after seven free days counted from the first card

> Changed in part by [ADR 0035](0035-ficha-comes-with-a-few-small-decks-picked-at-welcome.md), which brings a few decks of Ficha's own with the app; the price and the trial stay (2026-11-24).

> Changed in part by [ADR 0041](0041-ficha-is-small-decks-shown-as-cards-without-ankis-packages-tags-or-capture.md), whose cards neither come in nor go out, so the paywall leaves no Export; what it leaves in its place is open, for #459 (2026-11-26).

> Changed in part by [ADR 0048](0048-the-friends-beta-has-no-paywall-which-comes-after-it-and-switches-off-for-her.md), whose friend's beta has no paywall, and whose paywall comes after it and switches off for her builds; the price and the trial stay (2026-11-30).

Ficha sells on the App Store for the Mac and the iPhone together (#160). Lucas wants to recover the Apple membership and, if possible, one month of Claude, about $300, not to live on it, and the market research (#452) found it worth that as a small bet and no more. On 2026-11-06, grilling #252, #459 and #458, he chose one payment of $4.99, which covers both apps and takes about 71 sales at Apple's 15% cut. It comes after seven days with all of Ficha for free, counted from the user's first card and not from the download, since someone who downloads it and waits five days shouldn't lose them. Once they're over, a hard paywall leaves only Buy, Restore Purchases and Export until the user pays. He first called a two-week trial the most profitable and gave no source, and the research doesn't show that of any trial, since its only trial figures are for subscriptions. So the trial's shape and length are his call, not evidence.

## Considered options

Report numbers are the files in `docs/research/market/`.

- A subscription of about $0.99 a month that unlocks an AI agent making cards (#252): it needs a server of Ficha's own, an identity per user and a cost per generation, and it reverses ADR 0001, ADR 0012 and ADR 0017's rule. Billing is the top or tied complaint in 5 of 6 AI card apps with Trustpilot reviews, a site that draws the angry (report 17). `.out-of-scope/ai-agent-that-makes-cards.md` says when Lucas would think about it again.
- $9.99, as the research proposed: it had no evidence for the exact number. Under $10 drew no complaints in 3 of 3 r/macapps threads, few threads, and no complaint isn't praise. Wunderbar and Flashcards Deluxe charge $4.99, and the Mac apps that show cards charge $9.99 and $19.99. AnkiMobile's FAQ says lower prices once reduced its total income (report 23), an old source at $25. Lucas chose the lower price; our reasoning, not a finding, is that a price is easier to raise than to lower.
- Free with a limit on cards, as NotchWise does with 1 deck and 50 cards: someone who wants to remember a few things might never reach it, and one Anki deck passes it on the first day. That part is inference.
- Paying up front, with no trial: no purchase code in the app, but people ask to try first (reports 16, 22, 24, 27). What they need to try here is whether cards showing up on their own bother them, which is inference too.
- Five days or two weeks: Lucas reads interest as peaking early, which answers falling about 14% per day in one study loosely supports (Schneegass, report 25), without measuring sales. Our reasoning: seven days hold a whole working week wherever they start, and let the first days' cards come back after several days. It's one number, which can change before launch if the beta says otherwise.
- A softer paywall, with the Cards window open to read: Lucas finds it too lenient, and Export already hands over the cards.

## Consequences

- The paywall deletes nothing. Cards and progress stay as they were, sync keeps running unseen, and paying brings everything back.
- Export there has to carry the progress, which today's text file doesn't, and Lucas doesn't want to leave anyone without it. That's #457's `.apkg`, so #457 comes before #459, and once it lands it changes what ADR 0012 says of an export, "never the user's progress".
- The friends' beta (#359) has the paywall, as in production, since Lucas wants to learn whether they reach the seventh day. So #459 comes before it. TestFlight charges nothing, so pressing Buy only shows that they got there, and from memory those purchases don't carry to the App Store.
- "The first card" is the first review, as the review log has it: a snoozed appearance and Anki's imported reviews don't count, and the iPhone can't know that a notification arrived.
- From a summarizing read of guideline 3.1.1, which the spec checks against its text: a non-subscription app's free trial is a non-consumable in-app purchase at $0 named "XX-day Trial", and before it starts the app says how long it lasts, what stops at its end and what full use costs. If that's required, the clock starts with the tap on that item, just before the first card. The spec also settles where the notice shows, since the iPhone has no Welcome page.
- One purchase covers both apps through Apple's universal purchase: one App Store Connect record and one bundle ID, the one `project.yml` already gives the Mac's Release. Apple's page describes adding the Mac to an iPhone app's record, and Ficha's starts from the Mac, so the spec checks that direction.
- StoreKit talks to Apple, as iCloud does, so ADR 0017's rule stands: no connections of Ficha's own, no accounts of its own, no analytics. The apps hold no network entitlement, so the spec checks that StoreKit needs none in the sandbox. The privacy policy adds the purchase.
- Family Sharing stays off at launch: Apple lets it be turned on later, and never off.
- Ficha comes with no decks, not even for the beta: a newcomer who doesn't come from Anki opens it empty. Lucas sends each friend a deck to their taste as a file, and their import is part of the test, so the beta won't show how a stranger does with an empty app. #458 stays open and blocks nothing, and what strangers get is decided later.
- Standard practice: Apple's in-app purchase, its restore and its universal purchase. Our own: counting the trial from the first card, the paywall's three buttons with sync running behind them, and the paywall in the beta.
