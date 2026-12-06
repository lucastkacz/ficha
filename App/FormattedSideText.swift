import FichaCore
import SwiftUI

/// The text on a card's side, as the review panel, the Cards window's detail
/// and the card of one of Ficha's decks not added, or the Statistics
/// window's card chosen (`FichaDeckCardView`), show it in `style` at the
/// app's size: with its formatting when it has some (`FormattedSideText`),
/// and else as it always showed, a `TextAsItReads` in the style's font
/// (`cardFont(_:)`).
struct SideText: View {
    let text: String
    /// Its formatting, or nil when it has none.
    let formatting: Formatting?
    let style: CardTextStyle

    var body: some View {
        if let formatting {
            FormattedSideText(formatting: formatting, style: style)
        } else {
            TextAsItReads(text)
                .cardFont(style)
        }
    }
}

/// A side's text with its formatting (ADR 0052), at the app's size: Body at
/// `style`'s size and weight, Title larger and Small smaller, so each grows
/// with the app's size (`Formatting.Marks.swiftUIFont(bodySize:weight:)`), in
/// the system's design each run names, bold a weight above, and a run's color
/// as it is in light mode and lightened in dark mode
/// (`Formatting.Color.nightVariant`); a run without one in the text's own
/// color, dimmed by `colorOpacity`. Its paragraphs follow their own direction,
/// as `TextAsItReads` does, or are centered, as on a tile of the Cards
/// window's grid, where a list lines up at the side it reads from, and a list's
/// items each start with a bullet or their number, which stands on the side
/// the item starts reading from: the item lays out in its own direction, as
/// `alignedAsItReads(_:)` aligns a text at the side it starts from.
struct FormattedSideText: View {
    let formatting: Formatting
    let style: CardTextStyle
    /// Whether its lines are centered, as on a tile of the grid, rather than
    /// aligned as each reads.
    var isCentered = false
    /// How much of a run's own color shows, 1 for all of it, so that a tile
    /// dimmed with its text, while its card is new or set aside, dims its
    /// colors too.
    var colorOpacity: Double = 1
    @Environment(\.appSize) private var appSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        VStack(alignment: isCentered ? .center : .leading, spacing: 4) {
            ForEach(formatting.blocks.indices, id: \.self) { place in
                block(formatting.blocks[place])
            }
        }
    }

    @ViewBuilder
    private func block(_ block: Formatting.Block) -> some View {
        switch block {
        case .paragraph(let runs):
            if isCentered {
                Text(attributed(runs))
                    .multilineTextAlignment(.center)
            } else {
                Text(attributed(runs))
                    .fixedSize(horizontal: false, vertical: true)
                    .alignedAsItReads(plainText(of: runs))
            }
        case .list(let listStyle, let items):
            // Centered, a list's items line up at the side it starts reading
            // from, its first item's; else each item's frame aligns it.
            let readsFromLeadingSide = layoutDirection.readsFromLeadingSide(plainText(of: items.first ?? []))
            VStack(alignment: isCentered && !readsFromLeadingSide ? .trailing : .leading, spacing: 2) {
                ForEach(items.indices, id: \.self) { place in
                    item(items[place], marker: marker(of: listStyle, number: place + 1))
                }
            }
        }
    }

    /// A list's item, `runs`, after its `marker`, in the font of its first
    /// run.
    private func item(_ runs: [Formatting.Run], marker: String) -> some View {
        var direction = layoutDirection
        if !layoutDirection.readsFromLeadingSide(plainText(of: runs)) {
            direction = layoutDirection == .leftToRight ? .rightToLeft : .leftToRight
        }
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            let marks = runs.first?.marks ?? Formatting.Marks()
            Text(verbatim: marker)
                .sideFont(marks, style: style)
            Text(attributed(runs))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: isCentered ? nil : .infinity, alignment: .leading)
        .environment(\.layoutDirection, direction)
    }

    /// The size of Body on this side, at the app's size.
    private var bodySize: CGFloat {
        style.pointSize(at: appSize)
    }

    /// `runs` as SwiftUI draws them, each in its font and its color.
    private func attributed(_ runs: [Formatting.Run]) -> AttributedString {
        var text = AttributedString()
        for run in runs {
            var attributes = AttributeContainer()
            let font = run.marks.swiftUIFont(bodySize: bodySize, weight: style.weight)
            let color = run.marks.color.map { colorScheme == .dark ? $0.nightVariant : $0 }
            attributes[AttributeScopes.SwiftUIAttributes.FontAttribute.self] = font
            attributes[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] =
                color?.swiftUIColor.opacity(colorOpacity)
            text.append(AttributedString(run.text, attributes: attributes))
        }
        return text
    }

    /// The text of `runs`, which their direction is read from.
    private func plainText(of runs: [Formatting.Run]) -> String {
        runs.map(\.text).joined()
    }

    /// The mark before a list's item: a bullet, or its `number` and a
    /// period, which read the same in every language Ficha's cards are in.
    private func marker(of style: Formatting.ListStyle, number: Int) -> String {
        switch style {
        case .bulleted: "•"
        case .numbered: "\(number)."
        }
    }
}
