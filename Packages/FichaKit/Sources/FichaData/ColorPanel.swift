import Foundation

/// The system's color panel, which the formatting bar's Text Color opens
/// (ADR 0052, ADR 0053): where it opens, and when it closes (#643).
public enum ColorPanel {
    /// The frame the panel opens at, `panel` its size, beside `window`, the
    /// Cards window's frame, on `display`, the visible frame of the window's
    /// display, all in the screen's coordinates.
    public static func frame(
        ofSize panel: CGSize, beside window: CGRect, in display: CGRect, layoutIsRightToLeft: Bool = false
    ) -> CGRect {
        // A stub for the tests first: #643's code places it.
        .zero
    }
}

/// The edits of a card's text the Cards window holds open, the form's and
/// the editor's: the color panel closes each time they change (#643).
public struct TextEdits: Sendable, Equatable {}

extension CardsWindowState {
    /// The edits of a card's text the window holds open now.
    public var textEdits: TextEdits {
        // A stub for the tests first: #643's code tells them apart.
        TextEdits()
    }
}
