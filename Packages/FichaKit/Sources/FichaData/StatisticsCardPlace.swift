import FichaCore

/// The place of the card chosen in Statistics (ADR 0061, #700), beside
/// Hardest cards or beside Show All's list, whose divider the user drags, as
/// the Cards view's detail's: its width for the room at hand, the width the
/// user gave it beside each, which this device's preferences keep, and its
/// limits. Before any drag it takes half the room beside Hardest cards,
/// whose rows are a name and a count, and a third beside the list, which
/// keeps its columns. The card's place is never narrower than 260 points at
/// 100%, nor Hardest cards than 320, nor the list than 480, all at the app's
/// size, nor what's beside it than the least the view measures it needs,
/// such as the list's columns at their least, so a width
/// given past them is held to them, and a width kept for more room than
/// there is gives way to them, and comes back when the room does. Where the
/// room holds neither limit whole, the card's place gives way first, down to
/// a third of the room, and then what's beside it. The shares, the limits
/// and the third are our own (ADR 0061's provisional numbers).
public struct StatisticsCardPlace: Sendable, Equatable {
    /// What the card's place is beside, each with its own width kept.
    public enum Neighbor: String, Sendable, Hashable, CaseIterable {
        /// Hardest cards, the five forgotten most.
        case hardestCards
        /// Show All's list of every card.
        case list

        /// The share of the room the card's place takes before any drag.
        var firstShare: Double {
            switch self {
            case .hardestCards: 1.0 / 2
            case .list: 1.0 / 3
            }
        }

        /// Its least width, at 100%, whatever the view measures it needs:
        /// room for Hardest cards' names and counts, or for the list's
        /// columns, whose measure can ask more.
        public var leastWidth: Double {
            switch self {
            case .hardestCards: 320
            case .list: 480
            }
        }
    }

    /// The least width of the card's place, at 100%.
    public static let leastWidth = 260.0

    /// The widths the user gave the card's place, beside each neighbor, in
    /// points, each within its limits in the room it was given in: none
    /// before any drag.
    public private(set) var given: [Neighbor: Double]

    /// The place with the widths `given`, as this device's preferences keep
    /// them, leaving out one that isn't a width, such as a negative one.
    public init(given: [Neighbor: Double] = [:]) {
        self.given = given.filter { $0.value.isFinite && $0.value > 0 }
    }

    /// The card's place's width beside `neighbor` in a room `room` wide, at
    /// the app's size `size`, where `neighbor` needs at least
    /// `neighborAtLeast`: the width the user gave it there, or its first
    /// share of the room, within the limits.
    public func width(
        beside neighbor: Neighbor, in room: Double, at size: CardSize, neighborAtLeast: Double = 0
    ) -> Double {
        Self.held(
            given[neighbor] ?? room * neighbor.firstShare, beside: neighbor, in: room, at: size,
            neighborAtLeast: neighborAtLeast)
    }

    /// Gives the card's place `width` beside `neighbor`, as a drag of its
    /// divider does, in a room `room` wide, at the app's size `size`, where
    /// `neighbor` needs at least `neighborAtLeast`: held to the limits
    /// there, and kept apart from the width beside the other.
    public mutating func give(
        _ width: Double, beside neighbor: Neighbor, in room: Double, at size: CardSize, neighborAtLeast: Double = 0
    ) {
        given[neighbor] = Self.held(width, beside: neighbor, in: room, at: size, neighborAtLeast: neighborAtLeast)
    }

    /// `width` within the limits in a room `room` wide at `size`: no
    /// narrower than the card's least, and leaving `neighbor` its least, or
    /// `neighborAtLeast` when that's more, the card giving way first, but
    /// never under a third of the room, nor its own least.
    private static func held(
        _ width: Double, beside neighbor: Neighbor, in room: Double, at size: CardSize, neighborAtLeast: Double
    ) -> Double {
        let leastCard = size.scaled(leastWidth)
        let most = room - max(size.scaled(neighbor.leastWidth), neighborAtLeast)
        let held = min(max(width, leastCard), most)
        return max(held, min(leastCard, room / 3))
    }
}

extension CardsWindowState {
    /// What the card chosen in Statistics is beside: Show All's list while
    /// it shows, and Hardest cards otherwise.
    public var statisticsCardNeighbor: StatisticsCardPlace.Neighbor {
        statistics.showsAll ? .list : .hardestCards
    }

    /// The width of the place of the card chosen in Statistics, beside what
    /// it's beside now, in a room `room` wide, at the app's size `size`,
    /// where what's beside it needs at least `neighborAtLeast`.
    public func statisticsCardWidth(in room: Double, at size: CardSize, neighborAtLeast: Double = 0) -> Double {
        statisticsCardPlace.width(
            beside: statisticsCardNeighbor, in: room, at: size, neighborAtLeast: neighborAtLeast)
    }

    /// Gives the place of the card chosen in Statistics `width`, beside
    /// what it's beside now, as a drag of its divider does, where what's
    /// beside it needs at least `neighborAtLeast`.
    public mutating func giveStatisticsCardWidth(
        _ width: Double, in room: Double, at size: CardSize, neighborAtLeast: Double = 0
    ) {
        statisticsCardPlace.give(
            width, beside: statisticsCardNeighbor, in: room, at: size, neighborAtLeast: neighborAtLeast)
    }
}
