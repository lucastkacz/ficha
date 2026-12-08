import FichaCore
import Foundation

/// A script of iCloud's scene (ADR 0062, #711).
public enum ICloudScript: Sendable, Hashable, CaseIterable {
    case syncWithICloud
    case cardsToSync
    case decksToSync
}

/// iCloud's scene as a script moves it.
public struct SettingsICloudScene: Sendable {
    public struct Card: Sendable, Equatable {
        public let deck: Int
        public let travels: Bool
    }

    public struct Frame: Sendable, Equatable {
        public let answered: Int
        public let arrived: [Double]
    }

    public static let loop = 6.0
    public let script: ICloudScript
    public let syncs: Bool
    public let onlyChosenDecks: Bool
    public let cards: [Card]
    public private(set) var stillFrame: Frame

    public init(_ script: ICloudScript, values: SettingValues) {
        self.script = script
        syncs = values.syncs
        onlyChosenDecks = false
        cards = []
        stillFrame = Frame(answered: 0, arrived: [])
    }

    public func frame(at seconds: Double) -> Frame {
        stillFrame
    }
}
