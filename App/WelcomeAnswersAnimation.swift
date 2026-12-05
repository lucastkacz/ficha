import FichaCore
import FichaData
import SwiftUI

/// The Welcome page's step on what each answer does (ADR 0056, #664), as it
/// moves: a small card on a line of time whose stops say now and each span
/// the scheduler gives (`WelcomeAnswers`), with the review panel's three
/// buttons under it. In a loop, a button lights and the card hops to its
/// span's stop, its line under the track: Got it three times, each further,
/// then Forgot, back to an hour; then the card slides back to now. Where the
/// drawing stands is a pure function of the time in the loop, so `make
/// render` draws any moment of it. The loop's length and its moments are our
/// own, and provisional, from the decision's mock.
enum WelcomeAnswersAnimation {
    /// How long one loop lasts, in seconds.
    static let loop = 12.0

    /// Where the drawing stands at a moment of the loop.
    struct Frame: Equatable {
        /// Where the card is along the line of time, by its stops: 0 is now,
        /// and a fraction is between two stops, as it hops.
        var position: Double
        /// The button lit, or nil.
        var pressed: AnswerButton?
        /// The hop whose line shows, by its place among the hops, or nil.
        var line: Int?
    }

    /// When the first hop's button lights, in seconds into the loop, and
    /// how long from one hop to the next.
    private static let firstPress = 1.0
    private static let hopEvery = 2.6
    /// How long a button stays lit.
    private static let pressLasts = 0.5
    /// When, after its button lights, a hop starts and ends.
    private static let hopStarts = 0.2
    private static let hopEnds = 0.9
    /// When the card starts sliding back to now, and when it's there.
    private static let returnStarts = 11.2
    private static let returnEnds = 11.8

    /// The frame `seconds` into the loop of `hops`, which a time past it, or
    /// before it, wraps into.
    static func frame(at seconds: Double, of hops: [WelcomeAnswers.Hop]) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: loop)
        let time = remainder < 0 ? remainder + loop : remainder
        var frame = Frame(position: 0, pressed: nil, line: nil)
        for (index, hop) in hops.enumerated() {
            let press = firstPress + Double(index) * hopEvery
            guard time >= press else { break }
            let from = frame.position
            let to = Double(hop.stop)
            if time < press + pressLasts {
                frame.pressed = hop.button
            } else {
                frame.pressed = nil
            }
            if time >= press + hopStarts {
                frame.line = index
                let progress = min(1, (time - press - hopStarts) / (hopEnds - hopStarts))
                frame.position = from + (to - from) * eased(progress)
            }
        }
        if time >= returnStarts {
            let progress = min(1, (time - returnStarts) / (returnEnds - returnStarts))
            frame.position *= 1 - eased(progress)
            frame.line = nil
            frame.pressed = nil
        }
        return frame
    }

    /// `progress`, from 0 to 1, eased in and out, as smoothstep eases it.
    private static func eased(_ progress: Double) -> Double {
        progress * progress * (3 - 2 * progress)
    }
}

/// The drawing of the Welcome page's step on what each answer does, as wide
/// as the page's content, on the app icon's bordeaux storm, as the first
/// step's animation (`WelcomeAnimationView`), the same in light and dark
/// mode. With Reduce Motion on, or `make render`'s still, it draws still:
/// the line of time with its stops, and each answer's line with its arrow.
/// VoiceOver reads it as one element, its lines. It draws at the app's one
/// size, as the page does, each of its lengths grown with it (ADR 0056).
struct WelcomeAnswersView: View {
    /// Its size at 100%: as wide as the page's content, and as tall as holds
    /// the still drawing's four lines under the line of time.
    static let size = CGSize(width: WelcomeAnimationView.size.width, height: 280)
    /// How far in from each side the line of time's first and last stops
    /// are, so their words fit, at 100%.
    private static let trackInset: CGFloat = 56
    /// The card that hops, a small white card, at 100%.
    private static let cardSize = CGSize(width: 40, height: 28)

    let answers: WelcomeAnswers
    let motion: WelcomeAnimation.Motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the loop started: as the view first showed, so it starts at its
    /// first frame.
    @State private var startedAt = SystemTimeSource().now
    /// The app's size, which the drawing grows with.
    @Environment(\.appSize) private var appSize

    /// `points`, a length as written for 100%, at the app's size.
    private func length(_ points: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(points))
    }

    var body: some View {
        drawing
            .frame(width: length(Self.size.width), height: length(Self.size.height))
            .background(WelcomeAnimationView.storm, in: .rect(cornerRadius: length(18)))
            .clipShape(.rect(cornerRadius: length(18)))
            .accessibilityElement(children: .ignore)
            // One line after another, as the still drawing lists them: each
            // is a sentence of its own.
            .accessibilityLabel(answers.hops.indices.map { line(of: $0) }.joined(separator: "\n"))
    }

    /// The drawing as `motion` and Reduce Motion move it.
    @ViewBuilder private var drawing: some View {
        switch motion {
        case .loops:
            if reduceMotion {
                still
            } else {
                TimelineView(.animation) { context in
                    moving(
                        WelcomeAnswersAnimation.frame(
                            at: context.date.timeIntervalSince(startedAt), of: answers.hops))
                }
            }
        case .frozen(let seconds):
            moving(WelcomeAnswersAnimation.frame(at: seconds, of: answers.hops))
        case .still:
            still
        }
    }

    /// The drawing at `moment`: the line of time with the card on it, the
    /// line of the hop it made, and the three buttons, the one pressed lit.
    private func moving(_ moment: WelcomeAnswersAnimation.Frame) -> some View {
        VStack(spacing: length(18)) {
            track(cardAt: moment.position)
            Group {
                if let index = moment.line {
                    Text(line(of: index))
                } else {
                    Text(verbatim: " ")
                }
            }
            .scaledFont(.title3, weight: .semibold)
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            HStack(spacing: length(9)) {
                button(.forgot, on: WelcomeAnimationView.gray, in: WelcomeAnimationView.ink, lit: moment.pressed)
                button(.kindOf, on: Color.yellow, in: Color.black, lit: moment.pressed)
                button(.gotIt, on: Color.accentColor, in: Color.white, lit: moment.pressed)
            }
        }
        .padding(.vertical, length(24))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// The still drawing, as with Reduce Motion: the line of time, the card
    /// at now, and each answer's line with its arrow, forward for Got it and
    /// back for Forgot.
    private var still: some View {
        VStack(spacing: length(12)) {
            track(cardAt: 0)
            VStack(alignment: .leading, spacing: length(6)) {
                ForEach(answers.hops.indices, id: \.self) { index in
                    HStack(spacing: length(10)) {
                        Image(
                            systemName: answers.hops[index].button == .forgot
                                ? "arrow.uturn.backward" : "arrow.forward")
                        Text(line(of: index))
                    }
                }
            }
            .scaledFont(.title3, weight: .semibold)
            .foregroundStyle(Color.white)
        }
        .padding(.vertical, length(20))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// The line of time, with its stops, now first, each with its word under
    /// it, and the card above it at `position`, by its stops.
    private func track(cardAt position: Double) -> some View {
        // A key of its own, apart from the Cards window's "now", a card due.
        let now = Text(
            String(
                localized: "welcome.answers.now", defaultValue: "now",
                comment: "On the Welcome page's step on what each answer does: the line of time's first stop."))
        let words = [now] + answers.stops.map { Text(Self.stopWords($0)) }
        let inset = length(Self.trackInset)
        let card = CGSize(width: length(Self.cardSize.width), height: length(Self.cardSize.height))
        return GeometryReader { geometry in
            let width = geometry.size.width - 2 * inset
            let gap = words.count > 1 ? width / CGFloat(words.count - 1) : 0
            let lineY = card.height + length(14)
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: width, height: length(2))
                    .offset(x: inset, y: lineY - length(1))
                ForEach(words.indices, id: \.self) { index in
                    let x = inset + CGFloat(index) * gap
                    Circle()
                        .fill(Color.white)
                        .frame(width: length(10), height: length(10))
                        .offset(x: x - length(5), y: lineY - length(5))
                    words[index]
                        .scaledFont(.body)
                        .foregroundStyle(Color.white.opacity(0.85))
                        .fixedSize()
                        .frame(width: 2 * inset)
                        .offset(x: x - inset, y: lineY + length(10))
                }
                RoundedRectangle(cornerRadius: length(5))
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.4), radius: length(4), y: length(2))
                    .frame(width: card.width, height: card.height)
                    .offset(x: inset + CGFloat(position) * gap - card.width / 2, y: length(4))
            }
        }
        .frame(height: card.height + length(50))
    }

    /// `button`, as the panel names it, on `fill`, its title in `title`, as
    /// the first step's panel draws it, darker and smaller while lit.
    private func button(_ button: AnswerButton, on fill: Color, in title: Color, lit: AnswerButton?) -> some View {
        ReviewPanelView.answerName(of: button, isNew: false)
            .scaledFont(size: 18, weight: .medium)
            .foregroundStyle(title)
            .padding(.horizontal, length(15))
            .padding(.vertical, length(7))
            .background(fill, in: .rect(cornerRadius: length(10)))
            .brightness(lit == button ? -0.15 : 0)
            .scaleEffect(lit == button ? 0.92 : 1)
            .opacity(lit == nil || lit == button ? 1 : 0.6)
    }

    /// The line of the hop at `index`: what its answer does, with its span
    /// in words, each line and unit one sentence of the String Catalog, with
    /// its plural variations, as "Forgot → back in an hour".
    private func line(of index: Int) -> String {
        let hop = answers.hops[index]
        switch (hop.line, hop.words) {
        case (.gotIt, .minutes(let count)):
            return String(
                localized: "Got it → back in \(count) minutes",
                comment: "The Welcome page's step on the answers: Got it on a new card brings it back in minutes.")
        case (.gotIt, .hours(let count)):
            return String(
                localized: "Got it → back in \(count) hours",
                comment: "The Welcome page's step on the answers: Got it on a new card brings it back in hours.")
        case (.gotIt, .days(let count)):
            return String(
                localized: "Got it → back in \(count) days",
                comment: "The Welcome page's step on the answers: Got it on a new card brings it back in days.")
        case (.gotIt, .months(let count)):
            return String(
                localized: "Got it → back in \(count) months",
                comment: "The Welcome page's step on the answers: Got it on a new card brings it back in months.")
        case (.gotIt, .years(let count)):
            return String(
                localized: "Got it → back in \(count) years",
                comment: "The Welcome page's step on the answers: Got it on a new card brings it back in years.")
        case (.gotItAgain, .minutes(let count)):
            return String(
                localized: "Got it again → in \(count) minutes",
                comment: "The Welcome page's step on the answers: a second Got it brings the card back in minutes.")
        case (.gotItAgain, .hours(let count)):
            return String(
                localized: "Got it again → in \(count) hours",
                comment: "The Welcome page's step on the answers: a second Got it brings the card back in hours.")
        case (.gotItAgain, .days(let count)):
            return String(
                localized: "Got it again → in \(count) days",
                comment: "The Welcome page's step on the answers: a second Got it brings the card back in days.")
        case (.gotItAgain, .months(let count)):
            return String(
                localized: "Got it again → in \(count) months",
                comment: "The Welcome page's step on the answers: a second Got it brings the card back in months.")
        case (.gotItAgain, .years(let count)):
            return String(
                localized: "Got it again → in \(count) years",
                comment: "The Welcome page's step on the answers: a second Got it brings the card back in years.")
        case (.andAgain, .minutes(let count)):
            return String(
                localized: "And again → in \(count) minutes",
                comment: "The Welcome page's step on the answers: a third Got it brings the card back in minutes.")
        case (.andAgain, .hours(let count)):
            return String(
                localized: "And again → in \(count) hours",
                comment: "The Welcome page's step on the answers: a third Got it brings the card back in hours.")
        case (.andAgain, .days(let count)):
            return String(
                localized: "And again → in \(count) days",
                comment: "The Welcome page's step on the answers: a third Got it brings the card back in days.")
        case (.andAgain, .months(let count)):
            return String(
                localized: "And again → in \(count) months",
                comment: "The Welcome page's step on the answers: a third Got it brings the card back in months.")
        case (.andAgain, .years(let count)):
            return String(
                localized: "And again → in \(count) years",
                comment: "The Welcome page's step on the answers: a third Got it brings the card back in years.")
        case (.forgot, .minutes(let count)):
            return String(
                localized: "Forgot → back in \(count) minutes",
                comment: "The Welcome page's step on the answers: Forgot brings the card back in minutes.")
        case (.forgot, .hours(let count)):
            return String(
                localized: "Forgot → back in \(count) hours",
                comment: "The Welcome page's step on the answers: Forgot brings the card back in hours.")
        case (.forgot, .days(let count)):
            return String(
                localized: "Forgot → back in \(count) days",
                comment: "The Welcome page's step on the answers: Forgot brings the card back in days.")
        case (.forgot, .months(let count)):
            return String(
                localized: "Forgot → back in \(count) months",
                comment: "The Welcome page's step on the answers: Forgot brings the card back in months.")
        case (.forgot, .years(let count)):
            return String(
                localized: "Forgot → back in \(count) years",
                comment: "The Welcome page's step on the answers: Forgot brings the card back in years.")
        }
    }

    /// A stop's word on the line of time: "1 hour", "4 hours", "5 days".
    static func stopWords(_ span: RoundedSpan) -> String {
        switch span {
        case .minutes(let count):
            String(localized: "\(count) minutes", comment: "A stop on the Welcome page's line of time, in minutes.")
        case .hours(let count):
            String(localized: "\(count) hours", comment: "A stop on the Welcome page's line of time, in hours.")
        case .days(let count):
            String(localized: "\(count) days", comment: "A stop on the Welcome page's line of time, in days.")
        case .months(let count):
            String(localized: "\(count) months", comment: "A stop on the Welcome page's line of time, in months.")
        case .years(let count):
            String(localized: "\(count) years", comment: "A stop on the Welcome page's line of time, in years.")
        }
    }
}
