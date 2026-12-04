import AppKit
import FichaCore
import FichaData
import SwiftUI

/// The formatting bar's Text Color: a color well that opens the system's
/// color panel beside the Cards window, at its trailing side, on its
/// display, each time it opens it, while the panel isn't open already, as
/// `ColorPanel.frameToOpen(ofSize:isOpen:window:sheetParent:in:layoutIsRightToLeft:)`
/// decides; once open, the panel stays where the user drags it (#643). It
/// shows `color`, or the text's primary color while the text has none, and
/// hands each color picked in the panel, opaque, to `pick`.
/// `closeColorPanel()` closes the panel as an edit of a card's text ends.
struct TextColorWell: NSViewRepresentable {
    let color: Formatting.Color?
    let pick: (Formatting.Color) -> Void

    func makeNSView(context: Context) -> PlacingColorWell {
        let well = PlacingColorWell(frame: .zero)
        well.colorWellStyle = .default
        // The panel shows no opacity slider, and picks only opaque colors.
        well.supportsAlpha = false
        well.color = Self.shown(color)
        well.target = context.coordinator
        well.action = #selector(Coordinator.pickColor(_:))
        return well
    }

    func updateNSView(_ well: PlacingColorWell, context: Context) {
        context.coordinator.pick = pick
        // The bar draws again with each color picked while the panel is open:
        // the well takes the marks' color only when it isn't the one it
        // shows, so it doesn't fight the panel.
        guard color != context.coordinator.shown else { return }
        context.coordinator.shown = color
        well.color = Self.shown(color)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(shown: color, pick: pick)
    }

    /// What the well shows for `color`: it, or the text's primary color for
    /// none.
    private static func shown(_ color: Formatting.Color?) -> NSColor {
        color?.nsColor ?? .labelColor
    }

    /// Closes the system's color panel, when it was ever created, so nothing
    /// creates it just to close it, and lets go of the wells it colored, so
    /// that the colors picked from then on color no text.
    static func closeColorPanel() {
        guard NSColorPanel.sharedColorPanelExists else { return }
        NotificationCenter.default.post(name: PlacingColorWell.panelCloses, object: nil)
        NSColorPanel.shared.close()
    }

    /// Hands the colors picked in the well to the bar.
    final class Coordinator: NSObject {
        /// The color the well shows, nil for the text's primary color.
        var shown: Formatting.Color?
        var pick: (Formatting.Color) -> Void

        init(shown: Formatting.Color?, pick: @escaping (Formatting.Color) -> Void) {
            self.shown = shown
            self.pick = pick
        }

        /// The well's action, as the user picks a color in the panel.
        @objc func pickColor(_ well: NSColorWell) {
            // As the well opens the panel, the panel takes the well's color,
            // which may send this action: that color is no pick, and the
            // text's primary color, for none, would color the text.
            if let placing = well as? PlacingColorWell, placing.isOpeningPanel { return }
            guard let picked = Formatting.Color(well.color), picked != shown else { return }
            shown = picked
            pick(picked)
        }
    }
}

/// A color well that places the system's color panel before it shows it.
///
/// Its style is `.default`, whose click "displays the system color panel",
/// as SwiftUI's `ColorPicker` did, where `.minimal` and `.expanded` show a
/// popover there
/// (https://developer.apple.com/documentation/appkit/nscolorwell/style/default).
/// `activate(_:)` "displays the color panel, and synchronizes the two UI
/// elements"
/// (https://developer.apple.com/documentation/appkit/nscolorwell/activate(_:)):
/// a click opens the panel through it, so the override places the panel for
/// every open. `deactivate()` "detaches the color well from the system color
/// panel"
/// (https://developer.apple.com/documentation/appkit/nscolorwell/deactivate()),
/// which the well does as `TextColorWell.closeColorPanel()` closes it.
final class PlacingColorWell: NSColorWell {
    /// Posted as `TextColorWell.closeColorPanel()` closes the panel.
    static let panelCloses = Notification.Name("com.lucastkacz.ficha.TextColorWell.panelCloses")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        NotificationCenter.default.addObserver(
            self, selector: #selector(panelCloses(_:)), name: Self.panelCloses, object: nil)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        NotificationCenter.default.addObserver(
            self, selector: #selector(panelCloses(_:)), name: Self.panelCloses, object: nil)
    }

    /// Whether the well is opening the panel, which then takes the well's
    /// color: a color the well's action sends meanwhile is no pick.
    private(set) var isOpeningPanel = false

    override func activate(_ exclusive: Bool) {
        let panel = NSColorPanel.shared
        // Before the panel's size is read, since the opacity slider takes
        // room of its own.
        panel.showsAlpha = false
        if let window, let screen = window.screen,
            let frame = ColorPanel.frameToOpen(
                ofSize: panel.frame.size, isOpen: panel.isVisible, window: window.frame,
                sheetParent: window.sheetParent?.frame, in: screen.visibleFrame,
                layoutIsRightToLeft: userInterfaceLayoutDirection == .rightToLeft)
        {
            panel.setFrame(frame, display: false)
        }
        isOpeningPanel = true
        super.activate(exclusive)
        isOpeningPanel = false
    }

    @objc private func panelCloses(_ notification: Notification) {
        if isActive {
            deactivate()
        }
    }
}
