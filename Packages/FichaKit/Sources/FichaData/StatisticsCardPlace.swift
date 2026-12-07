import FichaCore

/// The place of the card chosen in Statistics (ADR 0061, #700), beside
/// Hardest cards or beside Show All's list, whose divider the user drags.
public struct StatisticsCardPlace: Sendable, Equatable {
    /// What the card's place is beside.
    public enum Neighbor: String, Sendable, Hashable, CaseIterable {
        /// Hardest cards, the five forgotten most.
        case hardestCards
        /// Show All's list of every card.
        case list
    }

    /// The widths the user gave the card's place, beside each neighbor, in
    /// points.
    public private(set) var given: [Neighbor: Double]

    public init(given: [Neighbor: Double] = [:]) {
        self.given = given
    }

    /// The card's place's width beside `neighbor` in a room `room` wide, at
    /// the app's size `size`.
    public func width(beside neighbor: Neighbor, in room: Double, at size: CardSize) -> Double {
        0
    }

    /// Gives the card's place `width` beside `neighbor`, as a drag of its
    /// divider does, in a room `room` wide, at the app's size `size`.
    public mutating func give(_ width: Double, beside neighbor: Neighbor, in room: Double, at size: CardSize) {}
}

extension CardsWindowState {
    /// What the card chosen in Statistics is beside: Show All's list while
    /// it shows, and Hardest cards otherwise.
    public var statisticsCardNeighbor: StatisticsCardPlace.Neighbor {
        statistics.showsAll ? .list : .hardestCards
    }

    /// The width of the place of the card chosen in Statistics, beside what
    /// it's beside now, in a room `room` wide, at the app's size `size`.
    public func statisticsCardWidth(in room: Double, at size: CardSize) -> Double {
        statisticsCardPlace.width(beside: statisticsCardNeighbor, in: room, at: size)
    }

    /// Gives the place of the card chosen in Statistics `width`, beside
    /// what it's beside now, as a drag of its divider does.
    public mutating func giveStatisticsCardWidth(_ width: Double, in room: Double, at size: CardSize) {
        statisticsCardPlace.give(width, beside: statisticsCardNeighbor, in: room, at: size)
    }
}
