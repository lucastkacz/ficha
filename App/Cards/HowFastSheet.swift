import FichaCore
import FichaData
import SwiftUI

extension View {
    /// How fast? over the view while the window `state` runs asks it, as a
    /// deck comes in, with `failure` as the alert over it.
    func howFastSheet(_ state: Binding<CardsWindowState>, failure: Binding<Failure?>) -> some View {
        sheet(
            isPresented: Binding(
                get: { state.wrappedValue.howFast != nil },
                set: { if !$0 { state.wrappedValue.cancelQuestion() } })
        ) {
            if let howFast = state.wrappedValue.howFast {
                HowFastSheet(howFast: howFast) { pace in
                    state.wrappedValue.chooseHowFastPace(pace)
                } putFirst: { isFirst in
                    state.wrappedValue.putHowFastFirst(isFirst)
                } start: {
                    state.wrappedValue.startHowFast()
                } cancel: {
                    state.wrappedValue.cancelQuestion()
                }
                .failureAlert(failure)
            }
        }
    }
}

/// How fast? (ADR 0034, #491), the sheet over the Cards window as a deck
/// with cards comes in, as the mock draws it: the question
/// (`HowFastQuestion`), and Cancel, with esc, and Start, with ↩. It's never
/// narrower than the mock's, and widens so that a label fits whole.
/// `CardsWindowState` decides all of it (`HowFast.swift`).
struct HowFastSheet: View {
    let howFast: CardsWindowState.HowFast
    /// Chooses a pace among the tiles.
    let choosePace: (Pace) -> Void
    /// Ticks Put it first, or unticks it.
    let putFirst: (Bool) -> Void
    /// Start.
    let start: () -> Void
    /// Cancel.
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HowFastQuestion(howFast: howFast, choosePace: choosePace, putFirst: putFirst)
            HStack {
                Spacer()
                Button(action: cancel) {
                    KeyLabel(
                        title: Text("Cancel"),
                        key: String(localized: "esc", comment: "The Esc key's name, next to the button it presses."))
                }
                .keyboardShortcut(.cancelAction)
                Button(action: start) {
                    KeyLabel(
                        title: Text(
                            "Start",
                            comment: "The button of How fast? that sets the pace, and puts the deck first when ticked."
                        ),
                        key: "↩")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .scaledFrame(minWidth: 440, idealWidth: 440, alignment: .leading)
    }
}

/// How fast?'s question, as the mock draws it, in the Cards window's sheet
/// and on the Welcome page's step after the deck is picked, its text a step
/// larger there (#639): the deck's emoji and name, and a line under them,
/// "40 cards · one of Ficha's decks", "12 cards · from Capitales.ficha",
/// "You already have all 30 cards" or "No cards yet"; under "How fast?",
/// that one pace is for all the user's decks, and that changing it here
/// changes it for all of them, always (#662); the three paces, Chill, Steady
/// and Faster, each a tile with its radio, its new cards a day and, when the
/// deck has new cards, when they're all met at it, the chosen one in the
/// accent; and where the deck goes in the queue new cards come from, while a
/// deck with new cards is ahead of it, with Put it first (`WhereItGoes`).
/// The state that holds `howFast` decides all of it (`HowFast.swift`).
struct HowFastQuestion: View {
    let howFast: CardsWindowState.HowFast
    /// Whether its text is a step larger than in the Cards window's sheet,
    /// as all the Welcome page's is (#639): "How fast?" a title there, as
    /// the page's other steps' titles, and the rest one size up.
    var isLarge = false
    /// Chooses a pace among the tiles.
    let choosePace: (Pace) -> Void
    /// Ticks Put it first, or unticks it.
    let putFirst: (Bool) -> Void
    @Environment(\.colorScheme) private var colorScheme

    /// The text style of the deck's name, drawn semibold.
    private var nameStyle: Font.TextStyle {
        isLarge ? .title2 : .title3
    }

    /// The text style of "How fast?", semibold where it's a title.
    private var titleStyle: Font.TextStyle {
        isLarge ? .title2 : .headline
    }

    /// The text style of the line under the deck's name and of the paces'
    /// tiles.
    private var textStyle: Font.TextStyle {
        isLarge ? .title3 : .body
    }

    /// The text style of what it says under its title, that one pace is for
    /// all the user's decks, and under the paces: where the deck goes in the
    /// queue, and Put it first.
    private var hintStyle: Font.TextStyle {
        isLarge ? .body : .callout
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            head
            VStack(alignment: .leading, spacing: 8) {
                Text(
                    "How fast?",
                    comment: """
                        The title of How fast?, the Cards window's sheet as a deck comes in, and of the Welcome page's \
                        step after the deck is picked.
                        """
                )
                .scaledFont(titleStyle, weight: isLarge ? .semibold : nil)
                if howFast.saysOnePaceForAllDecks {
                    Text(
                        "One pace for all your decks. Changing it here changes it for all of them.",
                        comment: """
                            Under the title of How fast?, the Cards window's sheet as a deck comes in, and of the \
                            Welcome page's step after the deck is picked: the pace is the same for every deck.
                            """
                    )
                    .scaledFont(hintStyle)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                VStack(spacing: 6) {
                    ForEach(howFast.paces, id: \.pace) { option in
                        paceTile(option)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(
                    Text("Pace", comment: "The name of How fast?'s group of paces, which VoiceOver reads."))
                if howFast.offersPutItFirst {
                    WhereItGoes(
                        decksAhead: howFast.decksAhead, putsFirst: howFast.putsFirst, putFirst: putFirst,
                        style: hintStyle)
                }
            }
        }
    }

    /// The deck's emoji, or its symbol while it has none, and its name, with
    /// the line under it.
    private var head: some View {
        HStack(spacing: 12) {
            if let emoji {
                Text(verbatim: emoji)
                    .scaledFont(size: 32)
            } else {
                Image(systemName: CardGroup.deck(Deck.defaultName).symbol)
                    .scaledFont(size: 28)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name)
                    .scaledFont(nameStyle, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: howFast.line.text)
                    .scaledFont(textStyle)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The emoji of the deck it asks about, or of a folder's first deck, or nil
    /// while it shows none.
    private var emoji: String? {
        switch howFast.subject {
        case .deck: howFast.decks.first?.shownEmoji
        case .fichaDeck, .deckFile, .fichaFolder: howFast.emoji
        }
    }

    /// The name of the deck it asks about, or of the folder.
    private var name: String {
        switch howFast.subject {
        case .deck(let deck): Deck.shownName(deck)
        case .fichaDeck(let deck): deck.shownName
        case .deckFile(let file): Deck.shownName(file.deck)
        case .fichaFolder(let name, _): name
        }
    }

    /// A pace as a tile, which a click chooses: its radio, its name, its new
    /// cards a day, and, at the trailing side, when the deck's new cards are
    /// all met at it, when they are, which wraps; the chosen one filled with
    /// the mock's `--selection`, the accent at 16% in light mode and 30% in
    /// dark, and outlined in the accent, as the mock's `.pace-row` is.
    private func paceTile(_ option: CardsWindowState.HowFast.PaceOption) -> some View {
        let isChosen = option.pace == howFast.pace
        return Button {
            choosePace(option.pace)
        } label: {
            HStack(spacing: 8) {
                PaceRadio(isChosen: isChosen)
                    .scaledFrame(width: 18)
                Text(verbatim: option.pace.name)
                    .bold()
                    .scaledFrame(minWidth: 58, alignment: .leading)
                Text(verbatim: option.pace.newCardsADay)
                    .foregroundStyle(.secondary)
                    .fixedSize()
                Spacer(minLength: 8)
                if let wording = option.wording {
                    Text(verbatim: wording.metByText)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 6)
                }
            }
            .scaledFont(textStyle)
            .padding(.horizontal, 12)
            .scaledFrame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            .background {
                if isChosen {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.tint.opacity(colorScheme == .dark ? 0.3 : 0.16))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(.tint, lineWidth: 1)
                        }
                } else {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.fill.quaternary)
                }
            }
            .contentShape(.rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? [.isSelected] : [])
    }
}

/// Where a deck coming in goes in the queue new cards come from, while a
/// deck with new cards is ahead of it, with Put it first beside it, or under
/// it when the two don't fit in a line: in How fast? and in the New Deck
/// sheet after New Deck… in the sidebar, as the mock draws them (#662). The
/// state decides whether it shows, and what it says (`HowFast.swift`,
/// `CardsWindowDecks.swift`).
struct WhereItGoes: View {
    /// The decks with new cards ahead of the deck in the queue, in its
    /// order, by their whole names.
    let decksAhead: [String]
    /// Whether Put it first is ticked.
    let putsFirst: Bool
    /// Ticks Put it first, or unticks it.
    let putFirst: (Bool) -> Void
    /// The text style of what it says, and of Put it first, at the app's
    /// size.
    var style: Font.TextStyle = .callout

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                whereItGoesText
                putItFirst
            }
            VStack(alignment: .leading, spacing: 6) {
                whereItGoesText
                putItFirst
            }
        }
    }

    /// Where the deck goes in the queue, as `whereItGoes` says it.
    private var whereItGoesText: some View {
        Text(verbatim: whereItGoes)
            .scaledFont(style)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Put it first, after where the deck goes, as the mock's checkbox is.
    private var putItFirst: some View {
        Toggle(isOn: Binding(get: { putsFirst }, set: { putFirst($0) })) {
            Text(
                "Put it first",
                comment: """
                    A checkbox of How fast? and of the New Deck sheet: the deck coming in, or the one the sheet \
                    makes, goes first in the queue.
                    """)
        }
        .scaledFont(style)
        .fixedSize()
    }

    /// Where the deck goes in the queue, as Put it first says: after the
    /// decks ahead of it, "Arte, Historia and Lenguaje"; or first, with the
    /// decks it passes waiting. How many decks wait, or are ahead, picks the
    /// words, "waits" or "wait", "now" or "first", as the String Catalog's
    /// plural variations say, and doesn't show.
    private var whereItGoes: String {
        let names = decksAhead.map(Deck.shownName).formatted(.list(type: .and))
        let count = decksAhead.count
        guard putsFirst else {
            return String(
                localized: "Goes after \(names), which you're meeting \(count).",
                comment: """
                    In How fast? and the New Deck sheet, with the names of the decks ahead of the one coming in, in \
                    the queue, and how many they are, which says “now” for one and “first” for several, and \
                    doesn't show.
                    """)
        }
        return String(
            localized: "Goes first: \(names) \(count) until you've met it all.",
            comment: """
                In How fast? and the New Deck sheet, with Put it first ticked, with the names of the decks it goes \
                ahead of, and how many they are, which says “waits” or “wait” and doesn't show.
                """)
    }
}

/// A pace's radio, in How fast?'s tiles and in Settings' Pace tab, as the
/// mock draws it: a ring, thick in the accent when the pace is chosen.
struct PaceRadio: View {
    let isChosen: Bool

    var body: some View {
        if isChosen {
            Circle()
                .strokeBorder(.tint, lineWidth: 4.5)
                .scaledFrame(width: 14, height: 14)
        } else {
            Circle()
                .strokeBorder(.tertiary, lineWidth: 1.5)
                .scaledFrame(width: 14, height: 14)
        }
    }
}

extension Pace {
    /// The pace's name, as How fast? and Settings' Pace tab say it.
    var name: String {
        switch self {
        case .chill:
            String(
                localized: "Chill",
                comment: "A pace in How fast? and in Settings' Pace tab, the slowest: 1 new card a day.")
        case .steady:
            String(
                localized: "Steady",
                comment: "A pace in How fast? and in Settings' Pace tab, the one Ficha starts at: 2 new cards a day.")
        case .faster:
            String(
                localized: "Faster",
                comment: "A pace in How fast? and in Settings' Pace tab, the fastest: 4 new cards a day.")
        }
    }

    /// How many new cards a day it brings, as How fast? and Settings' Pace
    /// tab say it: "2 new a day".
    var newCardsADay: String {
        String(
            localized: "\(newCardsPerDay) new a day",
            comment: """
                In How fast?, beside a pace's name, and in Settings' Pace tab, below it: how many new cards a day \
                it brings.
                """)
    }
}

extension CardsWindowState.HowFast.Line {
    /// What How fast? says under the deck's name, and the Cards window under
    /// the name of one of Ficha's decks.
    var text: String {
        switch self {
        case .noCards:
            Deck.noCardsYet
        case .fichaDeck(let cardCount):
            String(
                localized: "\(cardCount) cards · one of Ficha's decks",
                comment: """
                    In How fast?, and in the Cards window while its sidebar chose one of Ficha's decks, under the \
                    deck's name: how many cards it brings.
                    """)
        case .deckFile(let cardCount, let fileName):
            String(
                localized: "\(cardCount) cards · from \(fileName)",
                comment: """
                    In How fast?, under the name of the deck of a deck's .ficha file, which Open Deck… or Finder \
                    opened: how many cards it brings, and the file's name.
                    """)
        case .allYours(let cardCount):
            String(
                localized: "You already have all \(cardCount) cards",
                comment: """
                    In How fast?, under the name of one of Ficha's decks or folders, or of a deck's .ficha file, \
                    when all their cards repeat the user's, so none would come in: how many cards the files hold.
                    """)
        case .fichaFolder(let name, let deckCount, let cardCount):
            String(
                localized: "\(name) · \(deckCount) decks · \(cardCount) cards",
                comment: """
                    In How fast?, under the name of one of Ficha's folders, after its Add All…: the folder's name, how \
                    many of its decks the user hasn't added, and how many cards would come in from them.
                    """)
        }
    }
}

extension Deck {
    /// "No cards yet": what a deck with no card says under its name, in its
    /// row in the Cards window's sidebar and in How fast?.
    static var noCardsYet: String {
        String(
            localized: "No cards yet",
            comment: "Under a deck's name in the Cards window's sidebar, or in How fast?: the deck has no card.")
    }
}

extension FinishDate.Wording {
    /// How a finish date reads, as the mock's `formatFinish` writes it:
    /// "today", "Wednesday or Thursday", "Wednesday to Saturday",
    /// "mid-December", "early to mid-December", "late November to early
    /// December".
    var text: String {
        switch self {
        case .day(let day): day.text
        case .dayOrNext(let day, let next): Self.either(day.text, next.text)
        case .days(let first, let last): Self.range(first.text, last.text)
        case .third(let third): third.text
        case .thirds(let first, let last): Self.range(first.text, last.text)
        case .months(let first, let last): Self.range(first.text, last.text)
        }
    }

    /// How How fast? says it, as the mock's `metBy` does: "all met today",
    /// or "all met today or tomorrow", when it starts with today, and else
    /// "all met by mid-December".
    var metByText: String {
        startsToday
            ? String(
                localized: "all met \(text)",
                comment: "In How fast?, beside a pace: when the deck's new cards are all met, starting with today.")
            : String(
                localized: "all met by \(text)",
                comment: "In How fast?, beside a pace: when the deck's new cards are all met, as a day or a month.")
    }

    /// Two days in a row, joined by "or": "Wednesday or Thursday".
    private static func either(_ day: String, _ next: String) -> String {
        String(
            localized: "\(day) or \(next)",
            comment:
                "A finish date of two days in a row, in the Cards window and Settings' Pace tab: “today or tomorrow”.")
    }

    /// Two ends of a finish date, joined by "to": "Wednesday to Saturday",
    /// "early to mid-December", "late November to early December".
    private static func range(_ first: String, _ last: String) -> String {
        String(
            localized: "\(first) to \(last)",
            comment:
                "A finish date from one day or third of a month to another, in the Cards window and Settings' Pace tab."
        )
    }
}

extension FinishDate.Wording.Day {
    /// The day as a finish date says it: "today", "tomorrow", or its
    /// weekday's name, as the system's date format writes it.
    var text: String {
        switch self {
        case .today:
            String(
                localized: "today",
                comment: "A finish date's day, in the Cards window and Settings' Pace tab: “on track for today”.")
        case .tomorrow:
            String(
                localized: "tomorrow",
                comment: "A finish date's day, in the Cards window and Settings' Pace tab: “all met by tomorrow”.")
        case .weekday(let day):
            day.formatted(.dateTime.weekday(.wide))
        }
    }
}

extension FinishDate.Wording.Third {
    /// The third alone, as a finish date's start says it before "to", in
    /// "early to mid-December".
    var text: String {
        switch self {
        case .early:
            String(localized: "early", comment: "A finish date's start, as in “early to mid-December”.")
        case .mid:
            String(localized: "mid", comment: "A finish date's start, as in “mid to late December”.")
        case .late:
            String(localized: "late", comment: "A finish date's start, a month's last third, before “to”.")
        }
    }
}

extension FinishDate.Wording.MonthThird {
    /// The third of its month as a finish date says it, with the month's
    /// name, as the system's date format writes it: "early December",
    /// "mid-December", "late December".
    var text: String {
        let monthName = day.formatted(.dateTime.month(.wide))
        return switch third {
        case .early:
            String(localized: "early \(monthName)", comment: "A finish date in the first ten days of a month.")
        case .mid:
            String(localized: "mid-\(monthName)", comment: "A finish date in the days 11 to 20 of a month.")
        case .late:
            String(localized: "late \(monthName)", comment: "A finish date from the day 21 of a month on.")
        }
    }
}
