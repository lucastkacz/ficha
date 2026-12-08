import FichaCore
import FichaData
import OSLog
import SwiftUI

private let logger = Logger(subsystem: "com.lucastkacz.ficha", category: "settings")

/// A setting's animation (ADR 0062), as its ⓘ's popover shows it: its scene,
/// on the app icon's bordeaux storm, as the Welcome page's, moved by the
/// setting's script, which FichaData works out from the setting's value and
/// the planners (`SettingsPanelScene`, `SettingsDayScene`, and the others,
/// `App/SettingAnimationScenes.swift`'s views draw). Where it stands
/// is a function of the time in its loop, so `make render` draws any moment
/// of it; with Reduce Motion on, it draws its still frame, with no timeline
/// ticking. It draws at the app's one size, 280 by 180 points at 100% (ADR
/// 0062, provisional), one element for VoiceOver, which reads
/// `description`, the setting's line.
struct SettingAnimationView: View {
    /// Its size at 100%.
    static let size = CGSize(width: 280, height: 180)

    let animation: SettingAnimation
    /// The values of Settings its script reads.
    let values: SettingValues
    let motion: WelcomeAnimation.Motion
    /// What VoiceOver reads for it: the line the popover shows under it.
    let description: Text?
    @Environment(\.appSize) private var appSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the loop started: as the view first showed, so it starts at its
    /// first frame.
    @State private var startedAt = SystemTimeSource().now

    /// `written`, a length as the drawing of 280 by 180 points has it, at
    /// the app's size.
    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    var body: some View {
        scene
            .frame(width: length(Self.size.width), height: length(Self.size.height))
            .background(WelcomeAnimationView.storm, in: .rect)
            .clipShape(.rect(cornerRadius: length(10)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(description ?? Text(verbatim: ""))
            .accessibilityAddTraits(.isImage)
    }

    /// The scene, moved by its script, or the storm alone when the script
    /// couldn't be worked out, which it logs.
    @ViewBuilder private var scene: some View {
        switch animation {
        case .panel(let script):
            if let panel = panelScene(script) {
                frames { seconds in
                    PanelSceneView(scene: panel, frame: seconds.map(panel.frame(at:)) ?? panel.stillFrame)
                }
            }
        case .day(let script):
            if let day = dayScene(script) {
                frames { seconds in
                    DaySceneView(scene: day, frame: seconds.map(day.frame(at:)) ?? day.stillFrame)
                }
            }
        case .panelBehavior(let script):
            if let panel = worked({ () throws(SchedulingError) in
                try SettingsPanelBehavior(script, values: values, calendar: .autoupdatingCurrent)
            }) {
                frames { seconds in
                    PanelBehaviorSceneView(scene: panel, frame: seconds.map(panel.frame(at:)) ?? panel.stillFrame)
                }
            }
        case .newCards(let script):
            let days = SettingsNewCardsScene(script, settings: values.review, calendar: .autoupdatingCurrent)
            frames { seconds in
                NewCardsSceneView(scene: days, frame: seconds.map(days.frame(at:)) ?? days.stillFrame)
            }
        case .card(let script):
            if let card = worked({ () throws(SchedulingError) in
                try SettingsCardScene(script, settings: values.review)
            }) {
                frames { seconds in
                    CardSceneView(scene: card, frame: seconds.map(card.frame(at:)) ?? card.stillFrame)
                }
            }
        case .backups(let script):
            let backups = SettingsBackupsScene(script, backups: values.backups, calendar: .autoupdatingCurrent)
            frames { seconds in
                BackupsSceneView(scene: backups, frame: seconds.map(backups.frame(at:)) ?? backups.stillFrame)
            }
        case .iCloud(let script):
            let iCloud = SettingsICloudScene(script, values: values)
            frames { seconds in
                ICloudSceneView(scene: iCloud, frame: seconds.map(iCloud.frame(at:)) ?? iCloud.stillFrame)
            }
        }
    }

    /// The scene `make` works out, or nil when the scheduler couldn't,
    /// which it logs.
    private func worked<Scene>(_ make: () throws(SchedulingError) -> Scene) -> Scene? {
        do {
            return try make()
        } catch {
            logger.error("Couldn't work out the scene of \(String(describing: animation)): \(error)")
            return nil
        }
    }

    /// The day's scene for `script`, with the settings as they are.
    private func dayScene(_ script: DayScript) -> SettingsDayScene? {
        do {
            return try SettingsDayScene(script, settings: values.review, calendar: .autoupdatingCurrent)
        } catch {
            logger.error("Couldn't work out the day's scene for \(String(describing: script)): \(error)")
            return nil
        }
    }

    /// The panel's scene for `script`, with the settings as they are.
    private func panelScene(_ script: PanelScript) -> SettingsPanelScene? {
        do {
            return try SettingsPanelScene(script, settings: values.review, calendar: .autoupdatingCurrent)
        } catch {
            logger.error("Couldn't work out the panel's scene for \(String(describing: script)): \(error)")
            return nil
        }
    }

    /// `draw` at the moment of the loop `motion` and Reduce Motion give, in
    /// seconds into the loop, which the scene wraps, or nil for its still
    /// frame.
    @ViewBuilder
    private func frames<Content: View>(draw: @escaping (Double?) -> Content) -> some View {
        switch motion {
        case .loops:
            if reduceMotion {
                draw(nil)
            } else {
                TimelineView(.animation) { context in
                    draw(context.date.timeIntervalSince(startedAt))
                }
            }
        case .frozen(let seconds):
            draw(seconds)
        case .still:
            draw(nil)
        }
    }
}

/// The day's scene at `frame`, as the desktop mock draws it: over the bar
/// of Ficha's day, with the active hours filled in, the appearances as marks
/// with the cards each brings, which show as the line sweeping the day
/// passes them; what the script points at, an hour as a pin or a span of
/// the day, in yellow, and said over the scene; the Mac asleep, as a shade;
/// and, at the end of the sweep, how many cards wait for the next day. It
/// shows the stretch of the day the scene says, with its hours under it.
private struct DaySceneView: View {
    let scene: SettingsDayScene
    let frame: SettingsDayScene.Frame
    @Environment(\.appSize) private var appSize
    /// The track's width, and where its top is, as written.
    private static let width: CGFloat = SettingAnimationView.size.width - 28
    private static let top: CGFloat = 96

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    /// Where `share`, of the day, falls on the track, as written.
    private func x(_ share: Double) -> CGFloat {
        let shows = scene.shows
        return CGFloat((share - shows.lowerBound) / (shows.upperBound - shows.lowerBound)) * Self.width
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            callout
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Color.white)
                .padding(.top, length(14))
                .padding(.horizontal, length(12))
            track
                .frame(width: length(Self.width), height: length(10))
                .offset(x: length(14), y: length(Self.top))
            hours
                .frame(width: length(Self.width))
                .offset(x: length(14), y: length(SettingAnimationView.size.height - 26))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The track: the day line, and over it what the scene marks.
    private var track: some View {
        ZStack(alignment: .topLeading) {
            if let asleep = scene.asleep {
                Text(
                    "Asleep",
                    comment: "A setting's animation, in Settings' ⓘ of After the Mac wakes: the Mac sleeps."
                )
                .scaledFont(size: 9)
                .foregroundStyle(Color.white.opacity(0.7))
                .frame(
                    width: length(x(asleep.upperBound) - x(asleep.lowerBound)), height: length(52), alignment: .top
                )
                .background(Color.black.opacity(0.45))
                .offset(x: length(x(asleep.lowerBound)), y: length(-40))
            }
            pointer
            ForEach(Array(scene.appearances.enumerated()), id: \.offset) { place, appearance in
                mark(appearance)
                    .scaledFont(size: 10, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, length(3))
                    .padding(.vertical, length(1))
                    .frame(minWidth: length(14))
                    .background(Color.accentColor, in: .capsule)
                    // As wide as its words, past the mark's width, centered.
                    .fixedSize()
                    .frame(width: length(16))
                    .offset(x: length(x(appearance.at) - 8), y: length(-22))
                    .opacity(place < frame.shown ? 1 : 0)
            }
            dayLine
            Rectangle()
                .fill(Color.white)
                .frame(width: length(1.5), height: length(56))
                .offset(x: length(x(frame.now)), y: length(-40))
            if frame.showsWaiting, scene.waitingForNextDay > 0 {
                Text(
                    "Next day: \(scene.waitingForNextDay)",
                    comment: """
                        A setting's animation, in Settings' ⓘ of a setting of When the app shows up: once the line \
                        sweeping the day ends, how many of the day's due cards wait for the next day, like \
                        “Next day: 4”.
                        """
                )
                .scaledFont(size: 10)
                .foregroundStyle(Self.yellow)
                .frame(width: length(Self.width), alignment: .trailing)
                .offset(y: length(18))
            }
        }
        .frame(width: length(Self.width), height: length(10), alignment: .topLeading)
    }

    /// The yellow of what the script points at, as the mock's.
    private static let yellow = settingSceneYellow

    /// What an appearance's mark says: the cards it brings, or, for Next
    /// day starts at, the day its review counts for.
    private func mark(_ appearance: SettingsDayScene.Appearance) -> Text {
        guard scene.script == .nextDayStartsAt else {
            return Text(appearance.cards, format: .number)
        }
        return appearance.countsForNextDay
            ? Text(
                "Today",
                comment: """
                    A setting's animation, in Settings' ⓘ of How fast? and Up next, under today on a line of days; \
                    and of Next day starts at, over a review answered after the app's day turned, which counts for \
                    the new day.
                    """)
            : Text(
                "Yesterday",
                comment: """
                    A setting's animation, in Settings' ⓘ of Next day starts at: over a review answered before the \
                    app's day turned, past midnight, which counts for the day before.
                    """)
    }

    /// What the script points at on the track: a pin at an hour, or at the
    /// appearance that brings the most cards, or a span of the day.
    @ViewBuilder private var pointer: some View {
        switch scene.callout {
        case .hour(_, let at), .cards(_, let at):
            Rectangle()
                .fill(Self.yellow)
                .frame(width: length(2), height: length(60))
                .offset(x: length(x(at) - 1), y: length(-48))
        case .span(let from, let to, _):
            Rectangle()
                .fill(Self.yellow.opacity(0.35))
                .border(Self.yellow, width: length(1))
                .frame(width: max(length(2), length(x(to) - x(from))), height: length(60))
                .offset(x: length(x(from)), y: length(-48))
        case .reviews:
            EmptyView()
        }
    }

    /// The bar of Ficha's day, with the active hours filled in, drawn whole
    /// and clipped to the stretch the scene shows.
    private var dayLine: some View {
        HStack(spacing: 0) {
            ForEach(Array(scene.bar.stretches.enumerated()), id: \.offset) { _, stretch in
                Rectangle()
                    .fill(Color.white.opacity(stretch.filled ? 0.4 : 0))
                    .frame(width: length((x(1) - x(0)) * CGFloat(stretch.hours) / 24))
            }
        }
        .frame(height: length(10))
        .offset(x: length(x(0)))
        .frame(width: length(Self.width), height: length(10), alignment: .leading)
        .background(Color.white.opacity(0.12))
        .clipShape(.rect(cornerRadius: length(3)))
    }

    /// The hours at the stretch's start, middle and end.
    private var hours: some View {
        HStack {
            ForEach(Array(scene.hourMarks.enumerated()), id: \.offset) { place, hour in
                if place > 0 {
                    Spacer()
                }
                Text(hourOfDay(hour))
            }
        }
        .scaledFont(size: 10)
        .monospacedDigit()
        .foregroundStyle(Color.white.opacity(0.6))
    }

    /// What the scene says over it: the hour, the span or the cards the
    /// script points at, or the reviews the day had so far.
    private var callout: Text {
        switch scene.callout {
        case .hour(let hour, _):
            if scene.script == .nextDayStartsAt {
                Text(
                    "A new day at \(hourOfDay(hour))",
                    comment: """
                        A setting's animation, in Settings' ⓘ of Next day starts at: the hour the app's day turns, \
                        like “A new day at 4:00”.
                        """)
            } else if scene.script == .endAt {
                Text(
                    "Until \(hourOfDay(hour))",
                    comment: """
                        A setting's animation, in Settings' ⓘ of End at: the hour active hours end, like \
                        “Until 22:00”.
                        """)
            } else {
                Text(
                    "From \(hourOfDay(hour))",
                    comment: """
                        A setting's animation, in Settings' ⓘ of Start at: the hour active hours start, like \
                        “From 9:00”.
                        """)
            }
        case .span(_, _, let length):
            spanText(length.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
        case .cards(let count, _):
            Text(
                "\(count) cards",
                comment: """
                    A setting's animation, in Settings' ⓘ of Cards per appearance: the cards one appearance brings \
                    at most, like “5 cards”.
                    """)
        case .reviews(let limit?):
            Text(
                "\(frame.reviews) of \(limit) reviews",
                comment: """
                    A setting's animation, in Settings' ⓘ of Reviews a day: the reviews the day had so far, and the \
                    most it has, like “12 of 20 reviews”.
                    """)
        case .reviews(nil):
            Text(
                "\(frame.reviews) reviews",
                comment: """
                    A setting's animation, in Settings' ⓘ of Reviews a day, with no limit: the reviews the day had \
                    so far, like “12 reviews”.
                    """)
        }
    }

    /// The span the script points at, `length` long, said as its setting
    /// does.
    private func spanText(_ length: String) -> Text {
        switch scene.script {
        case .bringAlong:
            Text(
                "Within \(length)",
                comment: """
                    A setting's animation, in Settings' ⓘ of Bring along: how soon a card is due to come along in \
                    the same appearance, like “Within 20 min”.
                    """)
        case .afterWaking:
            Text(
                "Wakes, then \(length)",
                comment: """
                    A setting's animation, in Settings' ⓘ of After the Mac wakes: the Mac wakes, and the app waits \
                    that long before it shows up, like “Wakes, then 2 min”.
                    """)
        case .startAt, .endAt, .apart, .cardsPerAppearance, .reviewsADay, .nextDayStartsAt:
            Text(
                "\(length) apart",
                comment: """
                    A setting's animation, in Settings' ⓘ of At least this long apart: how long after one \
                    appearance the next may come, like “30 min apart”.
                    """)
        }
    }
}

/// The panel's scene at `frame`: the strip like the menu bar, the small
/// review panel under Ficha's icon, which slides up under the strip and out
/// of sight as it goes, and, at its foot, a chip with what holds
/// appearances back, white while it's on and faint once it's over, and,
/// for Then wait, the wait as a bar that empties, with its value.
private struct PanelSceneView: View {
    let scene: SettingsPanelScene
    let frame: SettingsPanelScene.Frame
    @Environment(\.appSize) private var appSize
    /// How much larger than the Welcome page's drawing writes them the strip
    /// and the panel are, and how far the panel goes up from where it rests.
    private static let scale: CGFloat = 0.8
    private static let travel: CGFloat = 110

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written))
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            VStack(spacing: 0) {
                MenuBarStrip(app: .current, scale: Self.scale)
                SmallReviewPanel(pressesGotIt: false, scale: Self.scale)
                    .padding(.top, length(8))
                    .padding(.trailing, length(8))
                    .offset(y: CGFloat(frame.lowered - 1) * length(Self.travel))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .clipped()
            }
            VStack(alignment: .leading, spacing: length(8)) {
                if let left = frame.waitLeft {
                    wait(left: left)
                }
                chip
            }
            .padding(length(10))
        }
    }

    /// What holds appearances back, on or over.
    private var chip: some View {
        HStack(spacing: length(5)) {
            Image(systemName: symbol)
            holdText
        }
        .scaledFont(size: 11, weight: .medium)
        .foregroundStyle(frame.isOn ? WelcomeAnimationView.ink : Color.white.opacity(0.6))
        .padding(.horizontal, length(8))
        .padding(.vertical, length(3))
        .background(Color.white.opacity(frame.isOn ? 0.9 : 0.15), in: .capsule)
    }

    /// Then wait's value, and what's left of it, as a bar that empties.
    private func wait(left: Duration) -> some View {
        let wait = scene.wait
        let share = wait > .zero ? min(1, max(0, left / wait)) : 0
        return VStack(alignment: .leading, spacing: length(3)) {
            Text(
                "Waiting \(wait.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))",
                comment: """
                    A setting's animation, in Settings' ⓘ of Then wait: over a bar that empties, how long the app \
                    waits once a meeting, a video, a full-screen app or a Focus ends, as the setting says, like \
                    “Waiting 2 min”.
                    """
            )
            .scaledFont(size: 11, weight: .medium)
            .foregroundStyle(Color.white)
            Capsule()
                .fill(Color.white)
                .frame(width: length(110) * CGFloat(share), height: length(4))
                .frame(width: length(110), alignment: .leading)
        }
    }

    /// The SF Symbol of what holds appearances back.
    private var symbol: String {
        switch frame.suppression {
        case .meeting: "video.fill"
        case .video: "play.rectangle.fill"
        case .fullScreen: "arrow.up.left.and.arrow.down.right"
        case .focus: "moon.fill"
        }
    }

    /// What holds appearances back, as the chip says it while it's on, and
    /// once it's over.
    private var holdText: Text {
        switch (frame.suppression, frame.isOn) {
        case (.meeting, true):
            Text("In a meeting", comment: "A setting's animation, in Settings: a meeting is on.")
        case (.meeting, false):
            Text("Meeting over", comment: "A setting's animation, in Settings: the meeting ended.")
        case (.video, true):
            Text("A video playing", comment: "A setting's animation, in Settings: a video is playing.")
        case (.video, false):
            Text("Video over", comment: "A setting's animation, in Settings: the video ended.")
        case (.fullScreen, true):
            Text("A full-screen app", comment: "A setting's animation, in Settings: an app is in full screen.")
        case (.fullScreen, false):
            Text("Full screen over", comment: "A setting's animation, in Settings: the app left full screen.")
        case (.focus, true):
            Text("A Focus on", comment: "A setting's animation, in Settings: a Focus of macOS is on.")
        case (.focus, false):
            Text("Focus over", comment: "A setting's animation, in Settings: the Focus of macOS ended.")
        }
    }
}
