import Foundation

/// The system's color panel, which the formatting bar's Text Color opens
/// (ADR 0052, ADR 0053): where it opens, and when it closes (#643).
public enum ColorPanel {
    /// The frame the panel opens at, `panel` its size, beside `window`, the
    /// Cards window's frame, on `display`, the visible frame of the window's
    /// display, all in the screen's coordinates, whose origin is at the
    /// bottom left and whose y goes up, as AppKit's: at the window's trailing
    /// side while the panel fits between it and the display's edge, else at
    /// its leading side while it fits there, else over the window's trailing
    /// edge; its top at the window's, and always inside the display, when
    /// the panel fits in it.
    ///
    /// Screen coordinates have physical sides alone, so the trailing side is
    /// the window's right, or its left when `layoutIsRightToLeft`.
    public static func frame(
        ofSize panel: CGSize, beside window: CGRect, in display: CGRect, layoutIsRightToLeft: Bool = false
    ) -> CGRect {
        let fitsRight = display.maxX - window.maxX >= panel.width
        let fitsLeft = window.minX - display.minX >= panel.width
        let atTheRight = window.maxX
        let atTheLeft = window.minX - panel.width
        let x: CGFloat
        switch (layoutIsRightToLeft, fitsRight, fitsLeft) {
        case (false, true, _): x = atTheRight
        case (false, false, true): x = atTheLeft
        case (true, _, true): x = atTheLeft
        case (true, true, false): x = atTheRight
        case (false, false, false):
            x = clamped(min(window.maxX, display.maxX) - panel.width, panel.width, into: display)
        case (true, false, false):
            x = clamped(max(window.minX, display.minX), panel.width, into: display)
        }
        let top = min(window.maxY, display.maxY)
        let y = max(top - panel.height, display.minY)
        return CGRect(x: x, y: y, width: panel.width, height: panel.height)
    }

    /// The frame the panel takes as Text Color opens it, `panel` its size,
    /// or nil while it's open already, `isOpen`, since once open it stays
    /// where the user drags it: beside `window`, the frame of the window
    /// the well is in, or, while that's a sheet, beside `sheetParent`, the
    /// frame of the window the sheet is on, such as the card form's on the
    /// Cards window's, on `display`, as `frame(ofSize:beside:in:layoutIsRightToLeft:)`
    /// places it.
    public static func frameToOpen(
        ofSize panel: CGSize, isOpen: Bool, window: CGRect, sheetParent: CGRect?, in display: CGRect,
        layoutIsRightToLeft: Bool = false
    ) -> CGRect? {
        guard !isOpen else { return nil }
        return frame(
            ofSize: panel, beside: sheetParent ?? window, in: display, layoutIsRightToLeft: layoutIsRightToLeft)
    }

    /// `x`, moved so that `width` from it stays inside `display`, from side
    /// to side.
    private static func clamped(_ x: CGFloat, _ width: CGFloat, into display: CGRect) -> CGFloat {
        max(display.minX, min(x, display.maxX - width))
    }
}

/// The edits of a card's text the Cards window holds open, the form's and
/// the editor's: the color panel closes each time they change (#643), as an
/// edit ends or another starts, never as the user types.
public struct TextEdits: Sendable, Equatable {
    /// How many cards the open card form added, each Add starting a new
    /// card's edit, or nil while the form is closed or set aside.
    public let form: Int?
    /// The id of the card the editor edits, or nil while it edits none.
    public let editor: Int64?
}

extension CardsWindowState {
    /// The edits of a card's text the window holds open now.
    public var textEdits: TextEdits {
        let editor: Int64? =
            switch editing {
            case .card(let card): card.id
            case nil: nil
            }
        return TextEdits(form: cardForm?.addedCards.count, editor: editor)
    }
}
