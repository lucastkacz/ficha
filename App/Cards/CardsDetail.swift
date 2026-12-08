import FichaCore
import FichaData
import SwiftUI

/// The flag beside a flagged card, in the detail.
private struct FlagIcon: View {
    var body: some View {
        Image(systemName: "flag.fill")
            .foregroundStyle(.orange)
            .accessibilityLabel(Text("Flagged", comment: "The flag icon beside a flagged card, in the Cards window."))
            .help(Text("Flagged", comment: "The flag icon beside a flagged card, in the Cards window."))
    }
}

/// The mark beside a card set aside on its own in the detail: an eye crossed
/// out, since the card stays out of the reviews until it's put back (#539).
private struct SetAsideCardIcon: View {
    var body: some View {
        Image(systemName: "eye.slash")
            .foregroundStyle(.secondary)
            .accessibilityLabel(
                Text("Set aside", comment: "The icon beside a card set aside on its own, in the Cards window.")
            )
            .help(Text("Set aside", comment: "The icon beside a card set aside on its own, in the Cards window."))
    }
}

/// The decks a card in more than one is in, in the detail, each by its whole
/// name, its home first, like “In Arte and Historia › Roma” (#622).
private struct DecksLine: View {
    let decks: [String]

    var body: some View {
        Label {
            Text(
                "In \(decks.map(Deck.shownName).formatted(.list(type: .and)))",
                comment: """
                    In the Cards window's detail, under a card in several decks: the decks it's in, each by its \
                    whole name, its home first, like “In Arte and Historia › Roma”.
                    """
            )
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "rectangle.stack")
        }
        .foregroundStyle(.secondary)
    }
}

/// The mark beside a card set aside with its decks in the detail.
private struct SetAsideIcon: View {
    var body: some View {
        Image(systemName: "rectangle.portrait.on.rectangle.portrait.slash")
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}

/// The selected card, whole: Lucas's note on top when it's flagged, when he
/// set it aside when it's set aside on its own, and its set-aside decks when
/// it's set aside with its decks, whether it goes both ways, its front and
/// back, each side's image above its text, with its formatting (`SideText`),
/// and its sound below it, but not
/// its source, which shows nowhere (#607); then, in words, that it's new, or
/// when it's back and how many times he saw it (`CardWords`), and the decks
/// it's in, its home first, when it's in more than one (#622); and under
/// Details, closed until he opens it, where it stands as Anki's Card Info
/// says it, and its review log, in a chart and a list of its latest entries,
/// in parts (#537, #696). Details is a
/// disclosure triangle, which Tab reaches while macOS's Keyboard navigation
/// is on and Space opens, and VoiceOver reads and opens as one. It shows at
/// the app's size, its front, back and images too (ADR 0056).
struct CardDetail: View {
    let row: CardRow
    /// Where the card is, in words, as the window says it.
    let wording: CardRow.Wording
    /// The images the window shows, the card's among them.
    let images: ShownImages
    /// The engine's time, which the due time counts from.
    let now: Date
    /// The entries of the card's review log that show, oldest first, or why
    /// it couldn't be read, or nil until it's read.
    let reviewLog: Result<[ReviewLogRow], EngineError>?
    /// The key under the review log's chart, as the window's state says it.
    let reviewLogKey: [ReviewLogKeyItem]
    /// How the review log shows, in parts, as the window's state says it.
    let reviewLogPart: ReviewLogPart?
    /// Shows the 20 entries before those the review log shows.
    let showMoreOfReviewLog: () -> Void
    /// Shows a way's entries in the review log, as its control does.
    let showReviewLogOf: (Way) -> Void
    /// Whether Details is open, as the window keeps it from card to card.
    @Binding var isDetailsOpen: Bool
    /// The ▶ and the length of a side's sound, which the window fills.
    let soundControls: (CardSide) -> SoundControls
    @Environment(\.appSize) private var appSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FlagAndSetAside(standing: row.cardStanding)
                BothWaysMark(card: row.card)
                if let image = row.card.frontImage {
                    SideImage(image: images[image], maximumHeight: appSize.scaled(320))
                }
                if !row.card.front.isEmpty {
                    SideText(text: row.card.front, formatting: row.card.textFormatting(on: .front), style: .title)
                }
                if row.card.frontSound != nil {
                    soundControls(.front)
                }
                if [row.card.frontImage, row.card.backImage].contains(where: { $0 != nil })
                    || [row.card.frontSound, row.card.backSound].contains(where: { $0 != nil })
                {
                    // Which side is which, once an image or a sound makes
                    // them more than two lines of text.
                    Divider()
                }
                if let image = row.card.backImage {
                    SideImage(image: images[image], maximumHeight: appSize.scaled(320))
                }
                if !row.card.back.isEmpty {
                    SideText(text: row.card.back, formatting: row.card.textFormatting(on: .back), style: .body)
                }
                if row.card.backSound != nil {
                    soundControls(.back)
                }
                Divider()
                CardWords(wording: wording)
                if let decks = row.decksShown {
                    DecksLine(decks: decks)
                }
                DisclosureGroup(isExpanded: $isDetailsOpen) {
                    details
                        .padding(.top, 8)
                } label: {
                    Text(
                        "Details",
                        comment: """
                            In the Cards window's detail, the disclosure under a card's words that holds its numbers, \
                            as Anki's Card Info shows them, and its review log, closed until the user opens it.
                            """)
                }
            }
            .textSelection(.enabled)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// What Details holds: where the card stands, and its review log, or why
    /// it couldn't be read.
    private var details: some View {
        VStack(alignment: .leading, spacing: 16) {
            standing
            switch reviewLog {
            case .success(let rows):
                Divider()
                ReviewLogView(
                    rows: rows, key: reviewLogKey, part: reviewLogPart, showMore: showMoreOfReviewLog,
                    showWay: showReviewLogOf)
            case .failure(let error):
                Divider()
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            case nil:
                EmptyView()
            }
        }
    }

    /// Where the card stands, and why it shows up when it does, as Anki's
    /// Card Info says: its interval, when it's due, and its stability,
    /// difficulty and retrievability once it has them, front first, and
    /// back first too when it goes both ways; when Lucas last saw it, how
    /// many times he reviewed it, when it was made, and, once its front
    /// or back changed since, when they last did.
    private var standing: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
            wayRows(
                row.frontFirst,
                labels: WayLabels(
                    interval: Text(
                        "Interval",
                        comment: "In the Cards window's detail: how long the card waits after its last review."),
                    due: Text("Due", comment: "In the Cards window's detail: when the card is due."),
                    stability: Text(
                        "Stability",
                        comment: """
                            In the Cards window's detail, as Anki's Card Info says it: FSRS's stability, how many days \
                            it takes the chance of remembering the card to fall to 90%.
                            """),
                    difficulty: Text(
                        "Difficulty",
                        comment: """
                            In the Cards window's detail, as Anki's Card Info says it: FSRS's difficulty, how hard the \
                            card is to remember, as a percentage.
                            """),
                    retrievability: Text(
                        "Retrievability",
                        comment: """
                            In the Cards window's detail, as Anki's Card Info says it: FSRS's retrievability, the \
                            chance of remembering the card now.
                            """)))
            if let backFirst = row.backFirst {
                wayRows(
                    backFirst,
                    labels: WayLabels(
                        interval: Text(
                            "Back-first interval",
                            comment:
                                "In the Cards window's detail: how long a card that goes both ways waits after its last review back first."
                        ),
                        due: Text(
                            "Back-first due",
                            comment: "In the Cards window's detail: when a card that goes both ways is due back first."
                        ),
                        stability: Text(
                            "Back-first stability",
                            comment: """
                                In the Cards window's detail, for a card that goes both ways: FSRS's stability back \
                                first, as Anki's Card Info says it, how many days it takes the chance of remembering \
                                the card back first to fall to 90%.
                                """),
                        difficulty: Text(
                            "Back-first difficulty",
                            comment: """
                                In the Cards window's detail, for a card that goes both ways: FSRS's difficulty back \
                                first, as Anki's Card Info says it, how hard the card is to remember back first, as a \
                                percentage.
                                """),
                        retrievability: Text(
                            "Back-first retrievability",
                            comment: """
                                In the Cards window's detail, for a card that goes both ways: FSRS's retrievability \
                                back first, as Anki's Card Info says it, the chance of remembering the card back \
                                first now.
                                """)))
            }
            if let lastSeen = row.lastSeen {
                GridRow {
                    gridLabel(
                        Text(
                            "Last seen",
                            comment:
                                "In the Cards window's detail: when Lucas last reviewed the card."
                        ))
                    Text(lastSeen.formatted(date: .abbreviated, time: .shortened))
                }
            }
            GridRow {
                gridLabel(
                    Text(
                        "Reviews",
                        comment: "In the Cards window's detail: how many times Lucas reviewed the card, either way."))
                reviews
            }
            GridRow {
                gridLabel(Text("Created", comment: "In the Cards window's detail: when the card was made."))
                Text(row.card.createdAt.formatted(date: .abbreviated, time: .shortened))
            }
            if let editedAt = row.card.editedAt {
                GridRow {
                    gridLabel(
                        Text(
                            "Edited",
                            comment: """
                                In the Cards window's detail: when the card's front or back last changed, a side's \
                                image or sound included.
                                """))
                    Text(editedAt.formatted(date: .abbreviated, time: .shortened))
                }
            }
        }
    }

    /// How many times Lucas reviewed the card, as `ReviewsText` says it, and,
    /// while it goes both ways, how many of those went each way in
    /// secondary text, which VoiceOver reads after the count with its noun.
    @ViewBuilder
    private var reviews: some View {
        if let backFirst = row.backFirst {
            reviewsByWay(Text(row.reviews, format: .number).foregroundStyle(.primary), backFirst: backFirst)
                .foregroundStyle(.secondary)
                .accessibilityLabel(reviewsByWay(Text(ReviewsText.spoken(row.reviews)), backFirst: backFirst))
        } else {
            ReviewsText(count: row.reviews)
        }
    }

    /// `total`, the card's reviews either way, then how many of them went
    /// each way, whose back-first way is `backFirst`.
    private func reviewsByWay(_ total: Text, backFirst: WayProgress) -> Text {
        Text(
            "\(total) · \(row.frontFirst.reviews) front first, \(backFirst.reviews) back first",
            comment: """
                In the Cards window's detail, for a card that goes both ways: how many times Lucas reviewed it, either \
                way, then how many of those went front first and back first, like “14 · 9 front first, 5 back first”. \
                The first value is the number, and for VoiceOver the number with its noun, like “14 reviews”.
                """)
    }

    /// What the rows of one of the card's ways are labeled.
    private struct WayLabels {
        let interval: Text
        let due: Text
        let stability: Text
        let difficulty: Text
        let retrievability: Text
    }

    /// Where one of the card's ways stands, in rows of the grid labeled as
    /// `labels` say: its interval, as `WayIntervalText` says it, when it's
    /// due, while it has a due time, and, once FSRS has a memory of it, its
    /// stability, in days, its difficulty, as a percentage, and its
    /// retrievability, the chance of remembering it now, as a percentage
    /// too, as Anki's Card Info shows them, and as VoiceOver reads them,
    /// with their units.
    @ViewBuilder
    private func wayRows(_ way: WayProgress, labels: WayLabels) -> some View {
        GridRow {
            gridLabel(labels.interval)
            WayIntervalText(way: way)
        }
        if let due = way.due {
            GridRow {
                gridLabel(labels.due)
                HStack(spacing: 6) {
                    Text(DueText.of(way, at: now))
                    Text(due.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(.secondary)
                }
            }
        }
        if let memory = way.memory {
            GridRow {
                gridLabel(labels.stability)
                Text(
                    Duration(days: memory.stabilityInDays).formatted(
                        .units(allowed: [.days], width: .wide, fractionalPart: .show(length: 1))))
            }
            GridRow {
                gridLabel(labels.difficulty)
                Text(memory.difficulty.formatted(.percent.precision(.fractionLength(0))))
            }
            GridRow {
                gridLabel(labels.retrievability)
                Text(memory.retrievability.formatted(.percent.precision(.fractionLength(0))))
            }
        }
    }
}

/// Where a card is, in words, as FichaData says it (`CardRow.Wording`), as
/// the desktop mock's card pane says it: that a new card waits its turn in
/// the queue, as the grid's legend says "New: waits its turn"; and of any
/// other card, when it's back, "Due now", as the grid's dot says, "Back today
/// at" a time, "Back on" a day, by its weekday, month and day, and its year
/// when it isn't this year's, as the Mac's locale writes them, or that it's
/// out of Lucas's reviews; and under it, how many times he saw it, "Seen 3
/// times".
private struct CardWords: View {
    let wording: CardRow.Wording

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch wording {
            case .new:
                Text(
                    "New: it waits its turn in the queue.",
                    comment: """
                        In the Cards window's detail, of a card the user hasn't met yet, which waits its turn in the \
                        queue of new cards, as the grid's “New: waits its turn” says.
                        """)
            case .seen(let times, let back):
                back.text
                Text(
                    "Seen \(times) times",
                    comment: """
                        In the Cards window's detail, under when the card is back: how many times the user reviewed \
                        it, either way, like “Seen 3 times”. None for a new card out of the user's reviews, \
                        and for a card an import from Anki brought in with its progress, which the user hasn't \
                        reviewed in Ficha since.
                        """
                )
                .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension CardRow.Wording.Back {
    /// When a card is back, in words, as the Cards window's detail says
    /// it. Statistics' list says it shorter under Back (`listWords`, #705),
    /// but for Due now.
    var text: Text {
        Text(words)
    }

    /// The same words, as `text` shows them, which Statistics' list also
    /// says and measures its Back column by for Due now (`listWords`).
    var words: LocalizedStringResource {
        switch self {
        case .now:
            LocalizedStringResource(
                "Due now",
                comment: """
                    In the Cards window's detail, and in Statistics' list under Back: the card is due, \
                    front first or back first, as the orange dot on its tile in the Cards window says.
                    """)
        case .today(let time):
            LocalizedStringResource(
                "Back today at \(time.formatted(date: .omitted, time: .shortened))",
                comment: """
                    In the Cards window's detail: the card is due \
                    again later today, at this time, like “Back today at 3:00 PM”. Today is Ficha's day, which runs \
                    until 4:00 the next morning, or the hour the user set, so at 11:00 PM a card due at 2:00 AM is \
                    back today.
                    """)
        case .on(let day, let inThisYear):
            LocalizedStringResource(
                "Back on \(day.formatted(Self.dayFormat(inThisYear: inThisYear)))",
                comment: """
                    In the Cards window's detail: the card is due \
                    again on a later day, by its weekday, month and day, and its year when it isn't this year, like \
                    “Back on Tue, Dec 15” or “Back on Fri, Jan 21, 2028”. The day is Ficha's, which starts at 4:00, \
                    or the hour the user set, so a card due at 2:00 AM on a Friday is back on Thursday.
                    """)
        case .outOfReviews:
            LocalizedStringResource(
                "Out of your reviews",
                comment: """
                    In the Cards window's detail, in place of when the card is back: it's out of the user's \
                    reviews, and the box above the card says why, so it isn't due until it's back in them.
                    """)
        }
    }

    /// How "Back on" writes a later day: by its weekday, month and day, and
    /// its year too when it isn't this year's, as a deck's bar writes its
    /// next card's (`DeckBar`).
    static func dayFormat(inThisYear: Bool) -> Date.FormatStyle {
        let format: Date.FormatStyle = .dateTime.weekday(.abbreviated).month(.abbreviated).day()
        return inThisYear ? format : format.year()
    }
}

/// Both ways, above a card's front while it goes both ways. A card shows
/// neither its type nor its tags, which the database keeps (#538).
private struct BothWaysMark: View {
    let card: Card

    var body: some View {
        if card.bothWays {
            Label {
                Text(
                    "Both ways",
                    comment: """
                        In the Cards window's detail, above a card's front: it's also reviewed back first, its back, \
                        then its front.
                        """)
            } icon: {
                // Arrows both ways, the same mirrored, so no backward and
                // forward.
                Image(systemName: "arrow.left.arrow.right")
            }
            .scaledFont(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

/// What the detail says on top of a card that's out of Lucas's reviews, as
/// where it stands says: his note when it's flagged, and when he set it
/// aside when it's set aside on its own, which the engine keeps as its
/// burial, after the note it keeps, or its decks, when it's set aside with
/// them, every deck it's in (#622), which no other deck does (ADR 0052).
/// While he edits a
/// flagged card, the note also says that saving fixes it.
struct FlagAndSetAside: View {
    let standing: CardStanding
    /// Whether Lucas is editing the card.
    var isEditing = false

    var body: some View {
        switch standing {
        case .inReviews:
            EmptyView()
        case .flagged(let flag):
            note(flag)
        case .buried(let setAsideAt, let flag):
            if let flag {
                note(flag)
            }
            setAside(at: setAsideAt)
        case .setAside(let decks):
            setAside(by: decks)
        }
    }

    /// The set-aside decks that keep it out of Lucas's reviews, its own,
    /// each by its whole name: the list `CardStanding.setAside` holds.
    private func setAside(by decks: [String]) -> some View {
        Label {
            Text(
                "Set aside with \(decks.map(Deck.shownName).formatted(.list(type: .and)))",
                comment: """
                    In the Cards window's detail: the card is out of Lucas's reviews for now, since its decks, every \
                    one it's in, are set aside, by their whole names, like “Set aside with Historia › Roma”.
                    """
            )
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            SetAsideIcon()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: 8))
    }

    /// Lucas's note on the flagged card.
    private func note(_ flag: Flag) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(flag.note)
                if isEditing {
                    // The same whether the card is set aside or not: whether
                    // it goes back to Lucas's reviews is FichaData's to say,
                    // and when he set it aside shows below.
                    Text(
                        "Saving fixes it, and it keeps its progress.",
                        comment: "In the Cards window, under Lucas's note on a flagged card, while he edits it."
                    )
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            FlagIcon()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: 8))
    }

    /// When Lucas set the card aside on its own, which he puts back with Put
    /// Back, below.
    private func setAside(at setAsideAt: Date) -> some View {
        Label {
            Text(
                "Set aside on \(setAsideAt.formatted(date: .abbreviated, time: .shortened))",
                comment: """
                    In the Cards window's detail: when Lucas set the card aside on its own, like Oct 14, 2026 at \
                    9:00 AM.
                    """
            )
        } icon: {
            SetAsideCardIcon()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: 8))
    }
}

/// A label in one of the detail's grids, before what it names: secondary, and
/// aligned to the trailing edge of its column.
func gridLabel(_ text: Text) -> some View {
    text
        .foregroundStyle(.secondary)
        .gridColumnAlignment(.trailing)
}

/// What one of a card's ways says in the Cards window's detail's Interval
/// rows, as Anki's Browse says it: how long it waits after its last
/// review, like "5d", "2h 30m" or "1.5mo", which VoiceOver reads in words;
/// "New" before its first review; or "Learning" while it's in its learning
/// steps, whatever the step's interval, as Anki's Browse says "(learning)".
struct WayIntervalText: View {
    let way: WayProgress

    var body: some View {
        switch way.intervalWording {
        case .new:
            Text(Self.new)
        case .learning:
            Text(Self.learning)
        case .interval(let interval):
            Text(intervalText(interval))
                .accessibilityLabel(spokenIntervalText(interval))
        }
    }

    /// A way before its first review.
    static var new: String {
        String(
            localized: "New",
            comment:
                "In the Cards window: a card that hasn't had its first review yet, or its back-first way, when it goes both ways."
        )
    }

    /// A way in its learning steps.
    static var learning: String {
        String(
            localized: "Learning",
            comment: """
                In the Cards window's detail's Interval rows: a card in its learning steps, the short intervals \
                before it graduates, whatever the step's interval, as Anki's Browse says “(learning)”; or a card \
                an import from Anki brought in while Anki was still learning it.
                """)
    }
}

/// How many times a card was reviewed, either way, as the Cards window's
/// detail's Reviews row says it: a number, which VoiceOver reads with its
/// noun, like "14 reviews".
struct ReviewsText: View {
    let count: Int

    var body: some View {
        Text(count, format: .number)
            .accessibilityLabel(Self.spoken(count))
    }

    /// `count` as VoiceOver reads it.
    static func spoken(_ count: Int) -> String {
        String(
            localized: "\(count) reviews",
            comment: """
                For VoiceOver, in the Cards window's detail's Reviews row: how many times Lucas reviewed the card, \
                either way.
                """)
    }
}

/// The texts of the Cards window's detail's Due and Back-first due rows,
/// which `of(_:at:)` picks from.
enum DueText {
    /// When one of a card's ways is due, counted from `now`: "now" once it's
    /// due, however long ago, and before, as the app's locale words it, like
    /// "in 2h", "tomorrow" or "in 5d" in US English. "set aside" while the
    /// card is set aside, on its own or by its deck, and nothing while the
    /// way is new, or the card flagged, since it won't show up then.
    static func of(_ way: WayProgress, at now: Date) -> String {
        switch way.dueWording {
        case .due(let date): way.isDue(at: now) ? Self.now : until(date, from: now)
        case .setAside: setAside
        case .nothing: ""
        }
    }

    /// A way that's due, however long ago.
    static var now: String {
        String(
            localized: "now",
            comment: """
                In the Cards window's detail's Due and Back-first due rows: the card is due, front first or back \
                first.
                """)
    }

    /// A way that won't show up, since its card is set aside, on its own or
    /// by its deck.
    static var setAside: String {
        String(
            localized: "set aside",
            comment: """
                In the Cards window's detail's Due and Back-first due rows: the card won't show up, since it's set \
                aside, on its own or with its decks. Lowercase, like “now”.
                """)
    }

    /// How long from `now` until `due`, as the app's locale words it.
    static func until(_ due: Date, from now: Date) -> String {
        // In days, hours and minutes, the units of a step's interval and of a
        // graduated one under a month: "in 8d", never "next week", and "in
        // 45d" where the Interval row says "1.5mo".
        var style = Date.AnchoredRelativeFormatStyle(anchor: due, presentation: .named, unitsStyle: .narrow)
        style.allowedFields = [.day, .hour, .minute]
        return style.format(now)
    }
}
