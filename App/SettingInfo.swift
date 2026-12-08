import FichaCore
import FichaData
import SwiftUI

// The ⓘ after a setting's name, and the popover it opens (ADR 0062, #701):
// FichaData decides which rows have one, where it sits and which line its
// popover shows (`SettingsRow.animation`, `infoPlace`, `popoverLine(with:)`),
// and which one is open, one at a time (`SettingsInfoPopover`), which the
// app's model keeps while Settings is open.

/// A setting's name, with its ⓘ after it once its animation is built and the
/// ⓘ sits on its row, or alone.
struct SettingName: View {
    let row: SettingsRow
    @Bindable var model: AppModel
    let name: Text
    @Environment(\.appSize) private var appSize

    var body: some View {
        if row.hasInfoAfterItsName {
            HStack(spacing: CGFloat(appSize.scaled(4))) {
                name
                SettingInfoButton(row: row, model: model, name: name)
            }
        } else {
            name
        }
    }
}

/// The ⓘ of `row`'s setting, `name`: a click opens its popover, whose arrow
/// points at it, in place of any other open, and closes it while it's open;
/// a click outside it, or Escape, closes it, as a transient popover does,
/// and so does Settings closing, or its tab changing.
/// Tab reaches it while macOS's Keyboard navigation is on, and Space opens
/// it, as any button; VoiceOver names it "About" and the setting's name.
struct SettingInfoButton: View {
    let row: SettingsRow
    @Bindable var model: AppModel
    let name: Text
    /// When its popover last closed by a click outside it, Escape or the
    /// view going.
    @State private var closedAt: Date?

    var body: some View {
        Button {
            // A click on the ⓘ of the open popover closes it first, as one
            // outside a transient popover does, before the button's action:
            // that click only closes it.
            if let closedAt, SystemTimeSource().now.timeIntervalSince(closedAt) < Self.sameClick {
                self.closedAt = nil
                return
            }
            model.settingsInfo.click(row)
        } label: {
            Image(systemName: "info.circle")
                .scaledFont(.body)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(
            Text(
                "About \(name)",
                comment: """
                    Settings: what VoiceOver names the ⓘ after a setting's name, which opens its animation, with the \
                    setting's name, as in “About Meetings”.
                    """)
        )
        .popover(isPresented: isOpen, arrowEdge: .bottom) {
            SettingPopover(row: row, settings: model.settings, motion: .loops)
                .sizedAsTheApp(model.size)
        }
        .onDisappear {
            if model.settingsInfo.open == row {
                model.settingsInfo.close()
            }
        }
    }

    /// How soon after the popover closes a click on its ⓘ counts as the
    /// click that closed it, in seconds: our own.
    private static let sameClick = 0.3

    /// Whether its popover is open, which a click outside or Escape closes.
    private var isOpen: Binding<Bool> {
        Binding(
            get: { model.settingsInfo.open == row },
            set: { isOpen in
                if !isOpen, model.settingsInfo.open == row {
                    model.settingsInfo.close()
                    closedAt = SystemTimeSource().now
                }
            })
    }
}

/// What an ⓘ's popover shows: the setting's animation, and under it the line
/// that says what the setting does, the one under its name or its section's
/// footer.
struct SettingPopover: View {
    let row: SettingsRow
    let settings: ReviewSettings
    let motion: WelcomeAnimation.Motion

    @Environment(\.appSize) private var appSize

    var body: some View {
        let line = row.popoverLine(with: settings)?.text
        VStack(alignment: .leading, spacing: CGFloat(appSize.scaled(8))) {
            if case .animation(let animation) = row.animation {
                SettingAnimationView(animation: animation, settings: settings, motion: motion, description: line)
            }
            if let line {
                line
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .scaledFrame(maxWidth: SettingAnimationView.size.width, alignment: .leading)
                    // The animation reads it to VoiceOver as its description.
                    .accessibilityHidden(true)
            }
        }
        .padding(CGFloat(appSize.scaled(10)))
    }
}
