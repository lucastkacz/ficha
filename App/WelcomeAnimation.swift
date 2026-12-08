import FichaCore
import SwiftUI

/// The Welcome page's animation, its first step (#597, ADR 0052): on the app
/// icon's bordeaux storm, a strip like the menu bar, with Ficha's menu-bar
/// icon at its trailing end, and a small review panel that drops from under
/// the icon, with a card's front and the panel's three buttons, has Got it
/// pressed, and goes back up into the icon, in a loop. Where the drawing
/// stands is a pure function of the time in the loop, so `make render` draws
/// any moment of it, and Reduce Motion's still frame shows the card in the
/// panel, nothing pressed. The loop's length and its moments are our own, and
/// provisional.
enum WelcomeAnimation {
    /// How long one loop lasts, in seconds.
    static let loop = 6.0

    /// Where the drawing stands at a moment of the loop.
    struct Frame {
        /// How far the panel has come down from under the icon: from 0, up
        /// in the icon, out of sight, to 1, where it rests.
        var lowered: Double
        /// Whether Got it is pressed.
        var pressesGotIt: Bool
    }

    /// How the animation moves.
    enum Motion {
        /// In its loop, from its first frame as it shows, or, with Reduce
        /// Motion on, still at its still frame.
        case loops
        /// Still, `seconds` into its loop, for `make render`.
        case frozen(at: Double)
        /// Still at its still frame, as with Reduce Motion on, for `make
        /// render`, which can't turn the setting on.
        case still
    }

    /// Reduce Motion's still frame: the card in the panel, nothing pressed.
    static let stillFrame = Frame(lowered: 1, pressesGotIt: false)

    /// When the panel starts dropping from under the icon, in seconds into
    /// the loop, and when it rests.
    private static let dropStarts = 0.4
    private static let dropEnds = 1.2
    /// When Got it is pressed, and let go.
    private static let pressStarts = 3.4
    private static let pressEnds = 3.9
    /// When the panel starts going back up into the icon, and when it's
    /// gone, until the loop starts again.
    private static let riseStarts = 4.2
    private static let riseEnds = 5.0

    /// The frame `seconds` into the loop, which a time past it, or before
    /// it, wraps into: the panel up in the icon, dropping, resting, with Got
    /// it pressed for a moment, and going back up.
    static func frame(at seconds: Double) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: loop)
        let time = remainder < 0 ? remainder + loop : remainder
        if time < dropStarts {
            return Frame(lowered: 0, pressesGotIt: false)
        }
        if time < dropEnds {
            return Frame(lowered: eased((time - dropStarts) / (dropEnds - dropStarts)), pressesGotIt: false)
        }
        if time < pressStarts {
            return stillFrame
        }
        if time < pressEnds {
            return Frame(lowered: 1, pressesGotIt: true)
        }
        if time < riseStarts {
            return stillFrame
        }
        if time < riseEnds {
            return Frame(lowered: 1 - eased((time - riseStarts) / (riseEnds - riseStarts)), pressesGotIt: false)
        }
        return Frame(lowered: 0, pressesGotIt: false)
    }

    /// `progress`, from 0 to 1, eased in and out, as smoothstep eases it.
    private static func eased(_ progress: Double) -> Double {
        progress * progress * (3 - 2 * progress)
    }
}

/// The Welcome page's animation (`WelcomeAnimation`), as wide as the page's
/// content, one element for VoiceOver, which reads what it shows. With Reduce
/// Motion on, it draws its still frame, with no timeline ticking. It draws at
/// the app's one size, as the page does (ADR 0056).
struct WelcomeAnimationView: View {
    /// How much larger than written the drawing is at 100%: each of its
    /// lengths, an offset, a size, a corner's radius or a font's size, is
    /// written as a drawing of 440 by 200 points has it, and multiplied by
    /// this and by the app's size (`length(_:)`, `scaledFont`), so the drawing
    /// grows as a whole, its text and icon drawn at their size, sharp, as a
    /// picture of them enlarged wouldn't be (#639, ADR 0056).
    private static let scale: CGFloat = 1.5
    /// Its size at 100%, 660 by 300 points: as wide as the Welcome page's
    /// content, which it sits over, and grown with the app's size, as the
    /// page is.
    static let size = CGSize(width: 440 * scale, height: 200 * scale)
    /// The app's size, which the drawing grows with.
    @Environment(\.appSize) private var appSize
    /// How far the panel goes up from where it rests, under the strip, which
    /// hides it as it goes, as if into the icon: past its top margin, its
    /// height and its shadow.
    private var panelTravel: CGFloat { length(130) }

    /// The app icon's bordeaux storm (ADR 0051), from #7A2433 at the top,
    /// through #40101C at 60%, to #1A060B at the foot, the same in light and
    /// dark mode, as the icon's: a drawing's own colors, as ADR 0051's icons
    /// keep theirs. The step on what each answer does draws on it too, and
    /// so does a setting's animation (ADR 0062).
    static let storm = LinearGradient(
        stops: [
            Gradient.Stop(color: Color(red: 122.0 / 255, green: 36.0 / 255, blue: 51.0 / 255), location: 0),
            Gradient.Stop(color: Color(red: 64.0 / 255, green: 16.0 / 255, blue: 28.0 / 255), location: 0.6),
            Gradient.Stop(color: Color(red: 26.0 / 255, green: 6.0 / 255, blue: 11.0 / 255), location: 1),
        ],
        startPoint: .top, endPoint: .bottom)
    /// The panel's text, #16212A, and its gray button, #E7E9EC, on its white
    /// card, the same in light and dark mode, as the drawing's other colors.
    static let ink = Color(red: 22.0 / 255, green: 33.0 / 255, blue: 42.0 / 255)
    static let gray = Color(red: 231.0 / 255, green: 233.0 / 255, blue: 236.0 / 255)

    let app: AppVariant
    let motion: WelcomeAnimation.Motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the loop started: as the view first showed, so it starts at its
    /// first frame.
    @State private var startedAt = SystemTimeSource().now

    /// `written`, a length as the drawing of 440 by 200 points has it, at
    /// the drawing's scale and the app's size.
    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written * Self.scale))
    }

    var body: some View {
        frames
            .frame(width: CGFloat(appSize.scaled(Self.size.width)), height: CGFloat(appSize.scaled(Self.size.height)))
            .clipShape(.rect(cornerRadius: length(12)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                Text(
                    "A card drops from \(app.name)'s icon in the menu bar, and is answered.",
                    comment: """
                        What VoiceOver reads for the Welcome page's animation, where a card drops from the app's icon \
                        in the menu bar as the review panel, and Got it answers it. The name is the app's.
                        """)
            )
            .accessibilityAddTraits(.isImage)
    }

    /// The drawing as `motion` and Reduce Motion move it.
    @ViewBuilder private var frames: some View {
        switch motion {
        case .loops:
            if reduceMotion {
                stage(WelcomeAnimation.stillFrame)
            } else {
                TimelineView(.animation) { context in
                    stage(WelcomeAnimation.frame(at: context.date.timeIntervalSince(startedAt)))
                }
            }
        case .frozen(let seconds):
            stage(WelcomeAnimation.frame(at: seconds))
        case .still:
            stage(WelcomeAnimation.stillFrame)
        }
    }

    /// The drawing at `moment`: the storm, the strip like the menu bar across
    /// its top, and the panel under the icon, which slides up under the strip
    /// and out of sight as it goes.
    private func stage(_ moment: WelcomeAnimation.Frame) -> some View {
        VStack(spacing: 0) {
            MenuBarStrip(app: app, scale: Self.scale)
            SmallReviewPanel(pressesGotIt: moment.pressesGotIt, scale: Self.scale)
                .padding(.top, length(12))
                .padding(.trailing, length(10))
                .offset(y: CGFloat(moment.lowered - 1) * panelTravel)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .clipped()
        }
        .background(Self.storm, in: .rect)
    }
}

/// The strip like the menu bar, dark and translucent, with a few gray items,
/// where other apps' would be, and Ficha's icon, in white, at its trailing
/// end, as the menu bar's status items are: the Welcome page's animation
/// draws it, and so does the panel's scene of a setting's animation (ADR
/// 0062). Each length is written as a drawing of 440 by 200 points has it,
/// at `scale` and the app's size.
struct MenuBarStrip: View {
    let app: AppVariant
    /// How much larger than written it is at 100%.
    let scale: CGFloat
    /// Whether it shows the app's icon, as a setting's animation of Start at
    /// login may not (#709).
    var showsIcon = true
    /// The number beside the icon, as the menu bar shows how many cards are
    /// due, or nil for the icon alone (#709).
    var count: Int?
    @Environment(\.appSize) private var appSize

    /// Its height at 100%, as written.
    static let height: CGFloat = 24

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written * scale))
    }

    var body: some View {
        HStack(spacing: length(14)) {
            Spacer()
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: length(3))
                    .fill(Color.white.opacity(0.45))
                    .frame(width: length(13), height: length(13))
            }
            if showsIcon {
                HStack(spacing: length(3)) {
                    Image(menuBarSymbol: app.menuBarSymbol)
                        .scaledFont(size: 15 * scale)
                    if let count {
                        Text(count, format: .number)
                            .scaledFont(size: 13 * scale, weight: .medium)
                            .monospacedDigit()
                    }
                }
                .foregroundStyle(Color.white)
            }
        }
        .padding(.horizontal, length(14))
        .frame(height: length(Self.height))
        .background(Color.black.opacity(0.35), in: .rect)
    }
}

/// The small review panel the Welcome page's animation drops from the menu
/// bar, and the panel's scene of a setting's animation does too (ADR 0062):
/// a white card with a card's front, and the panel's three buttons, by the
/// panel's own words, as it draws them with the keyboard: Forgot gray, Kind
/// of yellow with a dark title, and Got it in the accent, darker while it's
/// pressed. Each length is written as `MenuBarStrip`'s are.
struct SmallReviewPanel: View {
    let pressesGotIt: Bool
    /// How much larger than written it is at 100%.
    let scale: CGFloat
    @Environment(\.appSize) private var appSize

    private func length(_ written: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(written * scale))
    }

    var body: some View {
        VStack(spacing: length(12)) {
            // A card's content, not the app's: a word of Palabras lindas, one
            // of Ficha's decks, in Spanish as Ficha's decks are for now (ADR
            // 0040), so no String Catalog holds it. In title 2's 17 points,
            // scaled with the drawing.
            Text(verbatim: "ojalá")
                .scaledFont(size: 17 * scale, weight: .semibold)
                .foregroundStyle(WelcomeAnimationView.ink)
            HStack(spacing: length(6)) {
                answer(.forgot, on: WelcomeAnimationView.gray, in: WelcomeAnimationView.ink)
                answer(.kindOf, on: Color.yellow, in: Color.black)
                answer(.gotIt, on: Color.accentColor, in: Color.white)
                    .brightness(pressesGotIt ? -0.15 : 0)
                    .scaleEffect(pressesGotIt ? 0.92 : 1)
            }
        }
        .padding(length(14))
        .background(Color.white, in: .rect(cornerRadius: length(14)))
        .shadow(color: Color.black.opacity(0.4), radius: length(10), y: length(5))
        .fixedSize()
    }

    /// `button`, as the panel names it, on `fill`, its title in `title`, in
    /// callout's 12 points, scaled with the drawing.
    private func answer(_ button: AnswerButton, on fill: Color, in title: Color) -> some View {
        ReviewPanelView.answerName(of: button, isNew: false)
            .scaledFont(size: 12 * scale, weight: .medium)
            .foregroundStyle(title)
            .padding(.horizontal, length(10))
            .padding(.vertical, length(5))
            .background(fill, in: .rect(cornerRadius: length(7)))
    }
}
