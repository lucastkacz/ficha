import FichaCore
import FichaData
import SwiftUI

// The scenes of General's, Pace's, Panel's, Advanced's and Sync's settings'
// animations (ADR 0062, #709, #710, #711), as `SettingAnimationView` draws
// them at a frame FichaData works out: each on the app icon's bordeaux
// storm, in white, with what the script points at in yellow, each length
// written as a drawing of 280 by 180 points has it, at the app's size, as
// the panel's and the day's scenes are (`App/SettingAnimationView.swift`).

/// The yellow of what a script points at, as the desktop mock's.
let settingSceneYellow = Color(red: 1, green: 214 / 255, blue: 10 / 255)

/// A short text at a scene's top, which says what its script shows.
private struct SceneCallout: View {
    let text: Text

    var body: some View {
        text
            .scaledFont(size: 13, weight: .semibold)
            .foregroundStyle(Color.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// A chip at a scene's foot, white while what it says is on, faint once
/// it's over, as the panel's scene's chip is.
private struct SceneChip: View {
    let symbol: String
    var isOn = true
    let text: Text
    @Environment(\.appSize) private var appSize

    var body: some View {
        HStack(spacing: CGFloat(appSize.scaled(5))) {
            Image(systemName: symbol)
            text
        }
        .scaledFont(size: 11, weight: .medium)
        .foregroundStyle(isOn ? WelcomeAnimationView.ink : Color.white.opacity(0.6))
        .lineLimit(1)
        .padding(.horizontal, CGFloat(appSize.scaled(8)))
        .padding(.vertical, CGFloat(appSize.scaled(3)))
        .background(Color.white.opacity(isOn ? 0.9 : 0.15), in: .capsule)
    }
}

/// A length as the scenes say it, short, like "2 min" or "1 hr, 30 min".
private func sceneLength(_ length: Duration) -> String {
    length.formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2))
}

/// The panel's scene as General's and Panel's scripts move it, at `frame`:
/// the strip like the menu bar, which logs in, with Ficha's icon and the
/// count beside it, the small review panel under it, at the size the frame
/// says, and, at its foot, a chip with what the script shows: the login,
/// the key pressed, the keyboard, or the time left untouched.
struct PanelBehaviorSceneView: View {
    let scene: SettingsPanelBehavior
    let frame: SettingsPanelBehavior.Frame
    @Environment(\.appSize) private var appSize
    /// How much larger than the Welcome page's drawing writes them the strip
    /// and the panel are, and how far the panel goes up from where it rests:
    /// the panel's scene's.
    private static let scale: CGFloat = 0.8
    private static let travel: CGFloat = 110

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            VStack(spacing: 0) {
                if frame.loggedIn {
                    MenuBarStrip(
                        app: .current, scale: Self.scale, showsIcon: frame.iconShows, count: frame.dueCount)
                } else {
                    Color.clear.frame(height: length(MenuBarStrip.height * Self.scale))
                }
                SmallReviewPanel(
                    pressesGotIt: false, scale: Self.scale * CGFloat(frame.size.percent) / 100
                )
                .overlay(alignment: .bottom) {
                    if frame.hasKeyboard {
                        Image(systemName: "keyboard")
                            .scaledFont(size: 11)
                            .foregroundStyle(Color.accentColor)
                            // Under the panel, clear of its buttons.
                            .offset(y: length(14))
                    }
                }
                .padding(.top, length(8))
                .padding(.trailing, length(8))
                .offset(y: CGFloat(frame.lowered - 1) * length(Self.travel))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .clipped()
            }
            chip
                .padding(length(10))
        }
    }

    /// What the script shows, at the scene's foot.
    @ViewBuilder private var chip: some View {
        switch scene.script {
        case .startAtLogin:
            if !frame.loggedIn {
                SceneChip(
                    symbol: "person.crop.circle",
                    text: Text(
                        "Logging in",
                        comment: "A setting's animation, in Settings' ⓘ of Start at login: the Mac is logging in."))
            } else if frame.iconShows {
                SceneChip(
                    symbol: "checkmark",
                    text: Text(
                        "Opened at login",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Start at login: the app opened on its own as \
                            the Mac logged in.
                            """))
            } else {
                SceneChip(
                    symbol: "xmark", isOn: false,
                    text: Text(
                        "Not opened at login",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Start at login, while it's off: the Mac logged \
                            in, and the app didn't open.
                            """))
            }
        case .dueCount:
            if let count = frame.dueCount {
                SceneChip(
                    symbol: "number",
                    text: Text(
                        "Due: \(count)",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Show how many cards are due in the menu bar: \
                            how many cards are due, as the menu bar shows them beside the icon, like “Due: 3”.
                            """))
            } else {
                SceneChip(
                    symbol: "menubar.rectangle", isOn: false,
                    text: Text(
                        "The icon alone",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Show how many cards are due in the menu bar, \
                            while it's off: the menu bar shows the app's icon with no number.
                            """))
            }
        case .size:
            HStack(spacing: length(6)) {
                if let pressed = frame.pressed {
                    Text(verbatim: pressed == .larger ? "⌘+" : "⌘−")
                        .scaledFont(size: 12, weight: .semibold)
                        .foregroundStyle(WelcomeAnimationView.ink)
                        .padding(.horizontal, length(6))
                        .padding(.vertical, length(2))
                        .background(Color.white, in: .rect(cornerRadius: length(4)))
                }
                Text(verbatim: (Double(frame.size.percent) / 100).formatted(.percent))
                    .scaledFont(size: 12, weight: .medium)
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
            }
        case .takeTheKeyboard, .idleFor:
            keyboardChip
        case .closeWhenUntouched:
            if let left = frame.untouchedLeft {
                SceneChip(
                    symbol: "hand.raised.slash",
                    text: Text(
                        "Closes in \(sceneLength(left))",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Close it when untouched for: nobody touches \
                            the review panel, and it closes in this long, as the setting says, like “Closes in 5 \
                            min”.
                            """))
            } else if frame.comesBackLater {
                SceneChip(
                    symbol: "arrow.uturn.backward", isOn: false,
                    text: Text(
                        "Its card comes back later",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Close it when untouched for: the review panel \
                            closed untouched, and its card comes back in a later appearance.
                            """))
            }
        }
    }

    /// Where the keys go, as Take the keyboard's and Idle for's scripts say.
    @ViewBuilder private var keyboardChip: some View {
        if frame.hasKeyboard {
            SceneChip(
                symbol: "keyboard",
                text: frame.clicked
                    ? Text(
                        "Clicked: the keys go to the panel",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Take the keyboard, set to after a click: the \
                            user clicked the review panel, and what they type goes to it.
                            """)
                    : Text(
                        "The keys go to the panel",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Take the keyboard and of Idle for: the review \
                            panel took the keyboard, and what the user types goes to it.
                            """))
        } else if frame.typing {
            SceneChip(
                symbol: "character.cursor.ibeam",
                text: Text(
                    "Typing in another app",
                    comment: """
                        A setting's animation, in Settings' ⓘ of Take the keyboard and of Idle for: the user is \
                        typing in another app while the review panel shows up.
                        """))
        } else if let idle = frame.idle {
            SceneChip(
                symbol: "pause",
                text: Text(
                    "Idle \(sceneLength(idle)) of \(sceneLength(scene.idleBeforeTakingKeyboard))",
                    comment: """
                        A setting's animation, in Settings' ⓘ of Take the keyboard and of Idle for: how long the \
                        user has been idle since they stopped typing, and how long the panel waits for, as Idle for \
                        says, like “Idle 3 sec of 5 sec”.
                        """))
        }
    }
}

/// How fast?'s and Up next's scene at `frame`: the day's scene's line laid
/// over days, today first, each day's new cards a mark with their count,
/// the first deck's in the accent and the next's in white, which show as
/// the line sweeping the days passes them, and a yellow pin at the day
/// each deck is met.
struct NewCardsSceneView: View {
    let scene: SettingsNewCardsScene
    let frame: SettingsNewCardsScene.Frame
    @Environment(\.appSize) private var appSize
    /// The track's width, and where its top is, as written: the day's
    /// scene's.
    private static let width: CGFloat = SettingAnimationView.size.width - 28
    private static let top: CGFloat = 96

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    /// Where `day`, in days from today's start, falls on the track, as
    /// written.
    private func x(_ day: Double) -> CGFloat {
        CGFloat(day / Double(max(1, scene.shows))) * Self.width
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            SceneCallout(text: callout)
                .padding(.top, length(14))
                .padding(.horizontal, length(12))
            track
                .frame(width: length(Self.width), height: length(10))
                .offset(x: length(14), y: length(Self.top))
            HStack {
                Text(
                    "Today",
                    comment: """
                        A setting's animation, in Settings' ⓘ of How fast? and Up next, under today on a line of days; \
                        and of Next day starts at, over a review answered after the app's day turned, which counts for \
                        the new day.
                        """)
                Spacer()
                Text(
                    "In \(scene.shows) days",
                    comment: """
                        A setting's animation, in Settings' ⓘ of How fast? and Up next: under the end of a line of \
                        days, how many days it shows, like “In 5 days”.
                        """)
            }
            .scaledFont(size: 10)
            .foregroundStyle(Color.white.opacity(0.6))
            .frame(width: length(Self.width))
            .offset(x: length(14), y: length(SettingAnimationView.size.height - 26))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The days' line, each day a stretch, with the marks over it.
    private var track: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(scene.decks.enumerated()), id: \.offset) { place, deck in
                if let day = deck.metOnDay {
                    Rectangle()
                        .fill(settingSceneYellow.opacity(place < frame.met ? 1 : 0.35))
                        .frame(width: length(2), height: length(60))
                        .offset(x: length(x(Double(day) + 1) - 1), y: length(-48))
                }
            }
            ForEach(scene.days, id: \.index) { day in
                VStack(spacing: length(2)) {
                    ForEach(Array(day.cards.enumerated()), id: \.offset) { deck, count in
                        if count > 0 {
                            Text(count, format: .number)
                                .scaledFont(size: 10, weight: .semibold)
                                .monospacedDigit()
                                .foregroundStyle(deck == 0 ? Color.white : WelcomeAnimationView.ink)
                                .frame(minWidth: length(14))
                                .background(deck == 0 ? Color.accentColor : Color.white, in: .capsule)
                        }
                    }
                }
                .frame(width: length(18))
                .offset(x: length(x(Double(day.index) + 0.5) - 9), y: length(-38))
                .opacity(day.index < frame.shown ? 1 : 0)
            }
            HStack(spacing: length(1)) {
                ForEach(0..<scene.shows, id: \.self) { _ in
                    Rectangle().fill(Color.white.opacity(0.4))
                }
            }
            .frame(width: length(Self.width), height: length(10))
            .clipShape(.rect(cornerRadius: length(3)))
            Rectangle()
                .fill(Color.white)
                .frame(width: length(1.5), height: length(56))
                .offset(x: length(x(frame.now)), y: length(-40))
        }
        .frame(width: length(Self.width), height: length(10), alignment: .topLeading)
    }

    /// What the scene says over it: the new cards a day, then when the deck
    /// is met; or the decks in a row.
    private var callout: Text {
        switch scene.script {
        case .howFast:
            if frame.met > 0, let day = scene.decks.first?.metOnDay {
                Text(
                    "Deck met in \(day + 1) days",
                    comment: """
                        A setting's animation, in Settings' ⓘ of How fast?: once a line of days passes it, the day a \
                        deck's new cards are all met, counting today, like “Deck met in 4 days”.
                        """)
            } else {
                Text(
                    "\(scene.newCardsPerDay) new cards a day",
                    comment: """
                        A setting's animation, in Settings' ⓘ of How fast?: the new cards each day brings, the \
                        pace's, like “2 new cards a day”.
                        """)
            }
        case .upNext:
            if frame.met > 0 {
                Text(
                    "First deck met: the next one starts",
                    comment: """
                        A setting's animation, in Settings' ⓘ of Up next: the first deck's new cards are all met, \
                        and new cards now come from the next deck in the queue.
                        """)
            } else {
                Text(
                    "New cards from the first deck",
                    comment: """
                        A setting's animation, in Settings' ⓘ of Up next: new cards come from the first deck in the \
                        queue until it's met.
                        """)
            }
        }
    }
}

/// A card over time's scene at `frame`: each answer to the card a bar, as
/// tall as the interval it got, on a scale of logarithms so minutes and
/// years both show, as the review log's chart draws intervals as steps that
/// grow: a step's bar faint, a graduated one white, a Forgot's red. Desired
/// retention draws the other retention's bars beside them, in yellow;
/// Longest interval, the limit as a yellow line; the offer to flag, a flag
/// over the lapse it comes at.
struct CardSceneView: View {
    let scene: SettingsCardScene
    let frame: SettingsCardScene.Frame
    @Environment(\.appSize) private var appSize
    /// Where the bars stand, and how tall the tallest is, as written.
    private static let width: CGFloat = SettingAnimationView.size.width - 28
    private static let floor: CGFloat = 160
    private static let tallest: CGFloat = 104

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    /// The longest interval any bar shows, the scale's top.
    private var top: Double {
        let spans = (scene.hops + scene.compared).map(\.span.timeInterval) + [scene.longest?.timeInterval ?? 0]
        return max(spans.max() ?? 1, 86_400)
    }

    /// How tall a bar of `span` is, as written: from ten minutes, at the
    /// foot, to `top`, on a scale of logarithms.
    private func height(_ span: Duration) -> CGFloat {
        let bottom = log(300.0)
        let share = (log(max(300, span.timeInterval)) - bottom) / (log(max(top, 600)) - bottom)
        return max(3, CGFloat(share) * Self.tallest)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            SceneCallout(text: callout)
                .padding(.top, length(14))
                .padding(.horizontal, length(12))
            if let longest = scene.longest {
                Rectangle()
                    .fill(settingSceneYellow)
                    .frame(width: length(Self.width), height: length(1.5))
                    .offset(x: length(14), y: length(Self.floor - height(longest)))
            }
            HStack(alignment: .bottom, spacing: length(3)) {
                ForEach(Array(scene.hops.enumerated()), id: \.offset) { place, hop in
                    HStack(alignment: .bottom, spacing: length(1)) {
                        bar(hop)
                        if place < scene.compared.count {
                            Rectangle()
                                .fill(settingSceneYellow)
                                .frame(height: length(height(scene.compared[place].span)))
                        }
                    }
                    .overlay(alignment: .top) {
                        if hop.offersToFlag {
                            Image(systemName: "flag.fill")
                                .scaledFont(size: 10)
                                .foregroundStyle(settingSceneYellow)
                                .offset(y: length(-14))
                        }
                    }
                    .opacity(place < frame.shown ? 1 : 0)
                }
            }
            .frame(width: length(Self.width), height: length(Self.tallest), alignment: .bottomLeading)
            .offset(x: length(14), y: length(Self.floor - Self.tallest))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// A hop's bar: faint in its steps, white once graduated, red for a
    /// Forgot.
    private func bar(_ hop: SettingsCardScene.Hop) -> some View {
        let fill: Color =
            hop.rating == .again
            ? Color(red: 1, green: 0.45, blue: 0.45)
            : hop.stage == .graduated ? Color.white : Color.white.opacity(0.45)
        return Rectangle()
            .fill(fill)
            .frame(height: length(height(hop.span)))
    }

    /// The last hop that came, or nil before any.
    private var last: SettingsCardScene.Hop? {
        frame.shown > 0 ? scene.hops[frame.shown - 1] : nil
    }

    /// The desired retention, and the other one, as percents.
    private var retentionText: String {
        scene.retention.formatted(.percent)
    }
    private var comparedText: String {
        (scene.comparedRetention ?? scene.retention).formatted(.percent)
    }

    /// What the scene says over it, as its script's setting does.
    private var callout: Text {
        switch scene.script {
        case .learningSteps, .relearningSteps, .longestInterval:
            if let last {
                if let longest = scene.longest, scene.isAtTheLongest(last) {
                    Text(
                        "Up to \(intervalText(longest)), and no further",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Longest interval: the card's intervals reached \
                            the longest, which they don't pass, like “Up to 1.5mo, and no further”.
                            """)
                } else if last.rating == .again {
                    Text(
                        "Forgot: back in \(intervalText(last.span))",
                        comment: """
                            A setting's animation, in Settings' ⓘ of the relearning steps: a card forgotten comes \
                            back after the relearning step, like “Forgot: back in 1h”. “Forgot” is the review \
                            panel's button.
                            """)
                } else {
                    Text(
                        "Got it: back in \(intervalText(last.span))",
                        comment: """
                            A setting's animation, in Settings' ⓘ of the learning and relearning steps and of \
                            Longest interval: a card answered Got it comes back after this interval, like “Got it: \
                            back in 4h”. “Got it” is the review panel's button.
                            """)
                }
            } else {
                Text(
                    "A new card",
                    comment: """
                        A setting's animation, in Settings' ⓘ of an Advanced setting: a new card, before its first \
                        answer.
                        """)
            }
        case .desiredRetention:
            Text(
                "\(retentionText), and \(comparedText) in yellow",
                comment: """
                    A setting's animation, in Settings' ⓘ of Desired retention: the setting's retention, whose \
                    intervals show white, and another one, whose intervals show yellow beside them, like “85%, and \
                    90% in yellow”.
                    """)
        case .offerToFlag, .forgottenOftenAfter:
            if last?.offersToFlag == true {
                Text(
                    "Forgotten \(last?.lapses ?? 0) times: flag it?",
                    comment: """
                        A setting's animation, in Settings' ⓘ of the offer to flag a card forgotten often: the card \
                        was forgotten this many times, and the panel offers to flag it, like “Forgotten 8 times: flag \
                        it?”.
                        """)
            } else if let after = scene.flagsAfter {
                Text(
                    "Forgotten \(last?.lapses ?? 0) of \(after) times",
                    comment: """
                        A setting's animation, in Settings' ⓘ of the offer to flag a card forgotten often: how many \
                        times the card was forgotten so far, and how many bring the offer, like “Forgotten 3 of 8 \
                        times”.
                        """)
            } else {
                Text(
                    "Forgotten \(last?.lapses ?? 0) times, never offered",
                    comment: """
                        A setting's animation, in Settings' ⓘ of the offer to flag a card forgotten often, while it's \
                        off: how many times the card was forgotten so far, and the panel never offers to flag it, \
                        like “Forgotten 3 times, never offered”.
                        """)
            }
        }
    }
}

/// The backups' scene at `frame`: a pile of backups, each a small sheet
/// with its number, the newest on top, as many as the pile keeps, at most
/// eight drawn, with the one going sliding off it faint.
struct BackupsSceneView: View {
    let scene: SettingsBackupsScene
    let frame: SettingsBackupsScene.Frame
    @Environment(\.appSize) private var appSize
    /// How many sheets the pile draws at most.
    private static let drawn = 8

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            SceneCallout(text: callout)
                .padding(.top, length(14))
                .padding(.horizontal, length(12))
            ZStack(alignment: .bottom) {
                ForEach(Array(frame.pile.prefix(Self.drawn).enumerated().reversed()), id: \.element) { place, number in
                    sheet(number)
                        .offset(y: length(CGFloat(-place) * 13))
                }
                if let going = frame.going {
                    sheet(going)
                        .opacity(0.35)
                        .offset(x: length(70))
                }
            }
            .frame(width: length(240), height: length(128), alignment: .bottom)
            .offset(x: length(20), y: length(48))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// A backup's sheet, with its number.
    private func sheet(_ number: Int) -> some View {
        HStack(spacing: length(6)) {
            Image(systemName: "externaldrive.fill")
            Text(number, format: .number)
                .monospacedDigit()
        }
        .scaledFont(size: 11, weight: .medium)
        .foregroundStyle(WelcomeAnimationView.ink)
        // At the sheet's top, so a sheet under a newer one still shows its
        // number in the strip that peeks out.
        .padding(.top, length(2))
        .frame(width: length(110), height: length(26), alignment: .top)
        .background(Color.white, in: .rect(cornerRadius: length(5)))
        .shadow(color: Color.black.opacity(0.3), radius: length(3), y: length(2))
    }

    /// What the scene says over it: how often a backup lands, or how many
    /// the pile keeps.
    private var callout: Text {
        switch scene.script {
        case .backUp:
            switch scene.frequency {
            case .hourly:
                Text(
                    "A backup every hour",
                    comment: "A setting's animation, in Settings' ⓘ of Back up, set to hourly.")
            case .daily:
                Text(
                    "A backup every day",
                    comment: "A setting's animation, in Settings' ⓘ of Back up, set to daily.")
            case .weekly:
                Text(
                    "A backup every week",
                    comment: "A setting's animation, in Settings' ⓘ of Back up, set to weekly.")
            }
        case .backupsToKeep:
            Text(
                "Keeps the last \(scene.kept)",
                comment: """
                    A setting's animation, in Settings' ⓘ of Backups to keep: the pile keeps this many backups, the \
                    newest, and the oldest goes as a new one comes, like “Keeps the last 7”.
                    """)
        }
    }
}

/// iCloud's scene at `frame`: the Mac on the left and an iPhone on the
/// right, iCloud between them, and each card answered on the Mac, a small
/// sheet in its deck's color, the ticked deck's in the accent and the
/// other's in white, travelling over to the iPhone while it syncs, or
/// staying put; Decks to sync's and Cards to sync's decks with their ticks.
/// It keeps those physical sides, as the day's line keeps time running
/// left to right: the cards travel the way the drawing reads, from where
/// they're answered to where they arrive, and the app's UI is English
/// alone (ADR 0036).
struct ICloudSceneView: View {
    let scene: SettingsICloudScene
    let frame: SettingsICloudScene.Frame
    @Environment(\.appSize) private var appSize
    /// Where the Mac's cards and the iPhone's are, as written.
    private static let from: CGFloat = 40
    private static let to: CGFloat = 214

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            SceneCallout(text: callout)
                .padding(.top, length(14))
                .padding(.horizontal, length(12))
            Image(systemName: "laptopcomputer")
                .scaledFont(size: 34)
                .foregroundStyle(Color.white)
                .offset(x: length(18), y: length(60))
            Image(systemName: scene.syncs ? "icloud" : "icloud.slash")
                .scaledFont(size: 22)
                .foregroundStyle(Color.white.opacity(0.7))
                .offset(x: length(126), y: length(44))
            Image(systemName: "iphone")
                .scaledFont(size: 34)
                .foregroundStyle(Color.white)
                .offset(x: length(226), y: length(60))
            ForEach(Array(scene.cards.enumerated()), id: \.offset) { place, card in
                let y = CGFloat(112 + place * 26)
                // Each device's copy, answered on the Mac once it's done
                // there, and on the iPhone once it arrives.
                sheet(card, answered: place < frame.answered)
                    .offset(x: length(Self.from - 22), y: length(y))
                sheet(card, answered: frame.arrived[place] >= 1)
                    .offset(x: length(Self.to - 10), y: length(y))
                if card.travels, frame.arrived[place] > 0, frame.arrived[place] < 1 {
                    sheet(card, answered: true)
                        .offset(
                            x: length(Self.from - 22 + (Self.to - Self.from + 12) * CGFloat(frame.arrived[place])),
                            y: length(y - 20 * sin(.pi * frame.arrived[place])))
                }
                if scene.onlyChosenDecks {
                    Image(systemName: card.deck == 0 ? "checkmark.square.fill" : "square")
                        .scaledFont(size: 11)
                        .foregroundStyle(Color.white)
                        .offset(x: length(4), y: length(y + 4))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// A card's sheet, in its deck's color, with a check once it's answered.
    private func sheet(_ card: SettingsICloudScene.Card, answered: Bool) -> some View {
        Image(systemName: answered ? "checkmark" : "rectangle.portrait")
            .scaledFont(size: 10, weight: .bold)
            .foregroundStyle(card.deck == 0 ? Color.white : WelcomeAnimationView.ink)
            .frame(width: length(30), height: length(20))
            .background(card.deck == 0 ? Color.accentColor : Color.white, in: .rect(cornerRadius: length(4)))
    }

    /// What the scene says over it, as its script's setting does.
    private var callout: Text {
        if !scene.syncs {
            Text(
                "Not syncing: each device keeps its own",
                comment: """
                    A setting's animation, in Settings' ⓘ of a setting of Sync, while sync is off: the cards answered \
                    on the Mac stay on it, and the other device keeps its own.
                    """)
        } else {
            switch scene.script {
            case .syncWithICloud:
                Text(
                    "Answered here, answered there",
                    comment: """
                        A setting's animation, in Settings' ⓘ of Sync with iCloud: a card answered on the Mac shows \
                        answered on the user's other device.
                        """)
            case .cardsToSync, .decksToSync:
                if scene.onlyChosenDecks {
                    Text(
                        "Only the ticked decks travel",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Cards to sync and Decks to sync: only the cards \
                            in the decks the user ticked sync; each device keeps its own copy of the others.
                            """)
                } else {
                    Text(
                        "Every card travels",
                        comment: """
                            A setting's animation, in Settings' ⓘ of Cards to sync, set to every card: every card \
                            syncs to the user's other device.
                            """)
                }
            }
        }
    }
}
