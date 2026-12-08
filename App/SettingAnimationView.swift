import FichaCore
import FichaData
import OSLog
import SwiftUI

private let logger = Logger(subsystem: "com.lucastkacz.ficha", category: "settings")

/// A setting's animation (ADR 0062), as its ⓘ's popover shows it: its scene,
/// on the app icon's bordeaux storm, as the Welcome page's, moved by the
/// setting's script, which FichaData works out from the setting's value and
/// the planner (`SettingsPanelScene`). Where it stands is a function of the
/// time in its loop, so `make render` draws any moment of it; with Reduce
/// Motion on, it draws its still frame, with no timeline ticking. It draws
/// at the app's one size, 280 by 180 points at 100% (ADR 0062,
/// provisional), one element for VoiceOver, which reads `description`, the
/// setting's line.
struct SettingAnimationView: View {
    /// Its size at 100%.
    static let size = CGSize(width: 280, height: 180)

    let animation: SettingAnimation
    let settings: ReviewSettings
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
        case .day:
            EmptyView()
        }
    }

    /// The panel's scene for `script`, with the settings as they are.
    private func panelScene(_ script: PanelScript) -> SettingsPanelScene? {
        do {
            return try SettingsPanelScene(script, settings: settings, calendar: .autoupdatingCurrent)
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
                "Waiting \(wait.formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated)))",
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
