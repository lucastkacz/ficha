import Foundation

// How tall Settings is (ADR 0050, #603): each tab as tall as its rows, up to
// a cap, past which it scrolls; the cap three quarters of the visible height
// of the screen Settings opens on, until the user drags the window's corner,
// and then the height they dragged to, which this Mac keeps for every tab.
// What the window decides lives here, and the app's window follows it.

/// How tall Settings shows a tab, and what it keeps of a height the user
/// drags it to.
public struct SettingsHeight: Sendable, Equatable {
    /// The least the user can drag Settings to: a few rows of any tab.
    public static let floor: Double = 320
    /// The part of the screen's visible height a tab shows, at most, while
    /// the user hasn't dragged Settings.
    public static let partOfTheScreen = 0.75

    /// The tallest a tab shows, past which it scrolls.
    public let cap: Double

    /// The cap on a screen whose visible height is `screen`: the height the
    /// user dragged Settings to, `stored`, within `floor` and the screen, or
    /// three quarters of the screen while none is stored.
    public init(stored: Int?, screen: Double) {
        guard let stored else {
            cap = (screen * Self.partOfTheScreen).rounded(.down)
            return
        }
        cap = Self.within(Double(stored), screen: screen)
    }

    /// How tall a tab whose rows are `content` tall shows: as tall as them,
    /// up to the cap.
    public func height(ofContent content: Double) -> Double {
        min(content, cap)
    }

    /// What Settings keeps of a height the user dragged it to, `dragged`, on
    /// a screen whose visible height is `screen`: within `floor` and the
    /// screen, in whole points.
    public static func kept(dragged: Double, screen: Double) -> Int {
        Int(within(dragged, screen: screen).rounded())
    }

    /// The tallest the user can drag Settings to on a screen whose visible
    /// height is `screen`: the screen, or the floor on a screen shorter than
    /// it.
    public static func tallest(screen: Double) -> Double {
        max(floor, screen)
    }

    /// `height` within `floor` and `tallest(screen:)`.
    private static func within(_ height: Double, screen: Double) -> Double {
        max(floor, min(height, tallest(screen: screen)))
    }
}
