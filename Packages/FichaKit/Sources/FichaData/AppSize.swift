import FichaCore
import Foundation

/// The app's one size (ADR 0056), which every window's state carries: the app
/// holds one, and each window reads its size from it, so no two windows can
/// show at different sizes. ⌘+, ⌘=, ⌘− and ⌘0 change it from any window
/// (`press(_:)`), and Settings' Size row sets it (`choose(_:)`); a key steps
/// from whatever size the row chose. It opens at what this Mac kept, moved
/// once from the review panel's card size an older build kept
/// (`opening(from:)`).
public struct AppSize: Sendable, Hashable {
    /// The size every window shows at, from 80% to 200%.
    public private(set) var size: CardSize

    /// The app at `size`, 100% unless given another.
    public init(_ size: CardSize = .normal) {
        self.size = size
    }

    /// The app's size as this Mac kept it, `kept`, and what it keeps from
    /// now on, as `CardSize.moved(from:)` decides: the app's own size, or, on
    /// the first run of a build with one size, the review panel's card size
    /// an older build kept.
    public static func opening(from kept: KeptSizes) -> (appSize: AppSize, kept: KeptSizes) {
        let moved = CardSize.moved(from: kept)
        return (AppSize(moved.size), moved.kept)
    }

    /// A press of `key` in any of the app's windows: a step larger or
    /// smaller, which stays at a limit, or back to 100%.
    public mutating func press(_ key: CardSizeKey) {
        size = key.applied(to: size)
    }

    /// The size picked in Settings' Size row.
    public mutating func choose(_ size: CardSize) {
        self.size = size
    }
}
