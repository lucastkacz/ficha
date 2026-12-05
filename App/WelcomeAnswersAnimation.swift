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
/// VoiceOver reads it as one element, its lines.
struct WelcomeAnswersView: View {
    /// Its size: as wide as the page's content, and as tall as holds the
    /// still drawing's four lines under the line of time.
    static let size = CGSize(width: WelcomeAnimationView.size.width, height: 280)
    /// How far in from each side the line of time's first and last stops
    /// are, so their words fit.
    private static let trackInset: CGFloat = 56
    /// The card that hops, a small white card.
    private static let cardSize = CGSize(width: 40, height: 28)

    let answers: WelcomeAnswers
    let motion: WelcomeAnimation.Motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the loop started: as the view first showed, so it starts at its
    /// first frame.
    @State private var startedAt = SystemTimeSource().now

    var body: some View {
        drawing
            .frame(width: Self.size.width, height: Self.size.height)
            .background(WelcomeAnimationView.storm, in: .rect(cornerRadius: 18))
            .clipShape(.rect(cornerRadius: 18))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                answers.hops.indices.map { line(of: $0) }.reduce(Text(verbatim: "")) { all, line in
                    // One line after another, as the still drawing lists
                    // them: each is a sentence of its own.
                    all + line + Text(verbatim: "\n")
                })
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
        VStack(spacing: 18) {
            track(cardAt: moment.position)
            Group {
                if let index = moment.line {
                    line(of: index)
                } else {
                    Text(verbatim: " ")
                }
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            HStack(spacing: 9) {
                button(.forgot, on: WelcomeAnimationView.gray, in: WelcomeAnimationView.ink, lit: moment.pressed)
                button(.kindOf, on: Color.yellow, in: Color.black, lit: moment.pressed)
                button(.gotIt, on: Color.accentColor, in: Color.white, lit: moment.pressed)
            }
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// The still drawing, as with Reduce Motion: the line of time, the card
    /// at now, and each answer's line with its arrow, forward for Got it and
    /// back for Forgot.
    private var still: some View {
        VStack(spacing: 12) {
            track(cardAt: 0)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(answers.hops.indices, id: \.self) { index in
                    HStack(spacing: 10) {
                        Image(
                            systemName: answers.hops[index].button == .forgot
                                ? "arrow.uturn.backward" : "arrow.forward")
                        line(of: index)
                    }
                }
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.white)
        }
        .padding(.vertical, 20)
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
        return GeometryReader { geometry in
            let width = geometry.size.width - 2 * Self.trackInset
            let gap = words.count > 1 ? width / CGFloat(words.count - 1) : 0
            let lineY: CGFloat = Self.cardSize.height + 14
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: width, height: 2)
                    .offset(x: Self.trackInset, y: lineY - 1)
                ForEach(words.indices, id: \.self) { index in
                    let x = Self.trackInset + CGFloat(index) * gap
                    Circle()
                        .fill(Color.white)
                        .frame(width: 10, height: 10)
                        .offset(x: x - 5, y: lineY - 5)
                    words[index]
                        .font(.body)
                        .foregroundStyle(Color.white.opacity(0.85))
                        .fixedSize()
                        .frame(width: 2 * Self.trackInset)
                        .offset(x: x - Self.trackInset, y: lineY + 10)
                }
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.4), radius: 4, y: 2)
                    .frame(width: Self.cardSize.width, height: Self.cardSize.height)
                    .offset(x: Self.trackInset + CGFloat(position) * gap - Self.cardSize.width / 2, y: 4)
            }
        }
        .frame(height: Self.cardSize.height + 50)
    }

    /// `button`, as the panel names it, on `fill`, its title in `title`, as
    /// the first step's panel draws it, darker and smaller while lit.
    private func button(_ button: AnswerButton, on fill: Color, in title: Color, lit: AnswerButton?) -> some View {
        ReviewPanelView.answerName(of: button, isNew: false)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(title)
            .padding(.horizontal, 15)
            .padding(.vertical, 7)
            .background(fill, in: .rect(cornerRadius: 10))
            .brightness(lit == button ? -0.15 : 0)
            .scaleEffect(lit == button ? 0.92 : 1)
            .opacity(lit == nil || lit == button ? 1 : 0.6)
    }

    /// The line of the hop at `index`: what its answer does, with its span
    /// in words.
    private func line(of index: Int) -> Text {
        let hop = answers.hops[index]
        let span = Self.inWords(hop.words)
        switch hop.line {
        case .gotIt:
            return Text(
                "Got it → back \(span)",
                comment: """
                    On the Welcome page's step on what each answer does: a new card answered Got it comes back after \
                    the span, written as “in 4 hours”.
                    """)
        case .gotItAgain:
            return Text(
                "Got it again → \(span)",
                comment: """
                    On the Welcome page's step on what each answer does: the card answered Got it a second time comes \
                    back after the span, written as “in 5 days”.
                    """)
        case .andAgain:
            return Text(
                "And again → \(span)",
                comment: """
                    On the Welcome page's step on what each answer does: the card answered Got it a third time comes \
                    back after the span, written as “in a month”.
                    """)
        case .forgot:
            return Text(
                "Forgot → back \(span)",
                comment: """
                    On the Welcome page's step on what each answer does: the card answered Forgot comes back after \
                    the span, written as “in an hour”.
                    """)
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

    /// A span as a line of the step says it, after an answer: "in an hour",
    /// "in 5 days", "in a month".
    static func inWords(_ span: RoundedSpan) -> String {
        switch span {
        case .minutes(let count):
            String(
                localized: "in \(count) minutes",
                comment: "On the Welcome page's step on what each answer does: when a card comes back, in minutes.")
        case .hours(let count):
            String(
                localized: "in \(count) hours",
                comment: "On the Welcome page's step on what each answer does: when a card comes back, in hours.")
        case .days(let count):
            String(
                localized: "in \(count) days",
                comment: "On the Welcome page's step on what each answer does: when a card comes back, in days.")
        case .months(let count):
            String(
                localized: "in \(count) months",
                comment: "On the Welcome page's step on what each answer does: when a card comes back, in months.")
        case .years(let count):
            String(
                localized: "in \(count) years",
                comment: "On the Welcome page's step on what each answer does: when a card comes back, in years.")
        }
    }
}
