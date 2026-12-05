import FichaCore
import Foundation

// How wide Settings is (ADR 0056): as wide as its toolbar's tabs need, 500
// points at least, at 100%, grown with the app's one size, within the screen
// it's on. What the window decides lives here, beside `SettingsHeight`, and
// the app's window follows it.

/// How wide Settings shows its tabs, and so the window, at the app's size.
public enum SettingsWidth {
    /// The least Settings is at 100%.
    public static let least: Double = 500

    /// How wide the tabs are at `size`, when the toolbar's tabs need
    /// `toolbar` points to show every name, at macOS's size, which they keep
    /// at any size: as wide as at 100%, the toolbar's width or `least`,
    /// grown with the size, but never wider than `visible`, the width the
    /// window's screen shows, when there's one
    /// (`CardSize.windowSize(_:within:)`), nor narrower than the toolbar.
    public static func width(toolbar: Double, at size: CardSize, within visible: Double?) -> Double {
        let normal = WindowArea(width: max(least, toolbar), height: 0)
        let area = size.windowSize(normal, within: WindowArea(width: visible ?? .infinity, height: 0))
        return max(toolbar, area.width)
    }
}
