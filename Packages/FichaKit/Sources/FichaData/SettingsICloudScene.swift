import FichaCore
import Foundation

// iCloud's scene and Sync's three scripts (ADR 0062, #711): two devices,
// the Mac and an iPhone, and the cards between them. A card answered on
// the Mac travels to the iPhone through iCloud while it syncs: every card,
// or, while only the cards in the decks the user chooses sync, only those
// in a ticked deck, and each device keeps its own copy of the others
// (ADR 0047, the glossary's Selective sync). The app draws it
// (`App/SettingAnimationView.swift`).

/// A script of iCloud's scene (ADR 0062, #711).
public enum ICloudScript: Sendable, Hashable, CaseIterable {
    /// Sync with iCloud: a card answered on one device shows answered on
    /// the other.
    case syncWithICloud
    /// Cards to sync: every card travels, or only the decks picked.
    case cardsToSync
    /// Decks to sync: the ticked decks' cards travel, and the others'
    /// don't; each device keeps its copy.
    case decksToSync
}

/// iCloud's scene as a script moves it, a function of the time in its loop,
/// given to it, never of the clock. In a loop of 6 seconds, each card is
/// answered on the Mac in turn, from 1 second, 0.6 seconds apart, and one
/// that travels leaves 0.5 seconds after and reaches the iPhone 1.5 seconds
/// later. Sync with iCloud plays one card; the others, one in a ticked deck
/// and one in a deck that isn't. These moments are our own, and
/// provisional.
public struct SettingsICloudScene: Sendable {
    /// A card the script answers on the Mac.
    public struct Card: Sendable, Equatable {
        /// Its deck: 0, ticked, or 1, not.
        public let deck: Int
        /// Whether it travels to the other device.
        public let travels: Bool
    }

    /// Where the scene stands at a moment of its loop.
    public struct Frame: Sendable, Equatable {
        /// How many cards were answered on the Mac so far.
        public let answered: Int
        /// How far each card has come to the iPhone, from 0, on the Mac, to
        /// 1, there, in the cards' order.
        public let arrived: [Double]
    }

    /// How long one loop lasts, in seconds.
    public static let loop = 6.0
    public let script: ICloudScript
    /// Whether cards sync through iCloud.
    public let syncs: Bool
    /// Whether only the cards in the decks the user ticks sync: as the
    /// setting says, or always for Decks to sync, which is about them.
    public let onlyChosenDecks: Bool
    /// The cards, in the order they're answered.
    public let cards: [Card]
    /// Reduce Motion's still frame: every card answered, and each that
    /// travels there.
    public private(set) var stillFrame: Frame

    /// When the first card is answered, how far apart the cards are, how
    /// long after its answer one leaves, and how long it travels.
    private static let firstAnswer = 1.0
    private static let apart = 0.6
    private static let leaves = 0.5
    private static let travel = 1.5

    /// The scene for `script` with `values` as they are.
    public init(_ script: ICloudScript, values: SettingValues) {
        self.script = script
        syncs = values.syncs
        let onlyChosenDecks = script == .decksToSync || values.onlyChosenDecks
        self.onlyChosenDecks = onlyChosenDecks
        let decks = script == .syncWithICloud ? [0] : [0, 1]
        cards = decks.map { deck in
            Card(deck: deck, travels: values.syncs && (!onlyChosenDecks || deck == 0))
        }
        // A placeholder, until the frame it stands for is worked out.
        stillFrame = Frame(answered: 0, arrived: [])
        stillFrame = frame(at: 4.5)
    }

    /// The frame `seconds` into the loop, which a time past it, or before
    /// it, wraps into.
    public func frame(at seconds: Double) -> Frame {
        let remainder = seconds.truncatingRemainder(dividingBy: Self.loop)
        // To a thousandth of a second, so a time and the same time a loop
        // later make the same frame.
        let time = ((remainder < 0 ? remainder + Self.loop : remainder) * 1000).rounded() / 1000
        let answers = cards.indices.map { Self.firstAnswer + Double($0) * Self.apart }
        return Frame(
            answered: answers.count { $0 <= time },
            arrived: zip(cards, answers).map { card, answer in
                card.travels ? min(1, max(0, (time - answer - Self.leaves) / Self.travel)) : 0
            })
    }
}
