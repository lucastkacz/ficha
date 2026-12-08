import FichaCore
import FichaData
import SwiftUI

// The ⓘ after a setting's name, or on its section's heading for a setting
// with no name on a row of its own, and the popover it opens (ADR 0062,
// #701, #709):
// FichaData decides which rows have one, where it sits and which line its
// popover shows (`SettingsRow.animation`, `infoPlace`, `popoverLine(with:)`),
// and which one is open, one at a time (`SettingsInfoPopover`), which the
// app's model keeps while Settings is open.

/// A setting's name, with its ⓘ after it when the ⓘ sits on its row, or
/// alone.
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

/// A section's heading, `name`, with the ⓘ of `row`'s setting after it, for
/// a setting with no name on a row of its own, such as the paces under How
/// fast?, or alone.
struct SettingHeading: View {
    let row: SettingsRow
    @Bindable var model: AppModel
    let name: Text
    @Environment(\.appSize) private var appSize

    var body: some View {
        if row.hasInfoOnItsSectionsHeading {
            HStack(spacing: CGFloat(appSize.scaled(4))) {
                name
                SettingInfoButton(row: row, model: model, name: name)
            }
        } else {
            name
        }
    }
}

extension AppModel {
    /// The values of Settings a setting's animation reads, as they are: the
    /// review settings, and those the app keeps on its own.
    var settingValues: SettingValues {
        SettingValues(
            review: settings,
            startsAtLogin: AppVariant.current.mayStartAtLogin && StartAtLogin.status.startsAtLogin,
            showsDueCount: showsDueCount, size: appSize.size, backups: backupSettings,
            syncs: sync?.switchIsOn ?? false, onlyChosenDecks: sync?.onlyChosenDecks ?? false)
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
    var body: some View {
        Button {
            model.settingsInfo.click(row, at: SystemTimeSource().now)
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
                    Settings: what VoiceOver names the ⓘ after a setting's name, or on its section's heading, which \
                    opens its animation, with the name, as in “About Meetings” or “About How fast?”.
                    """)
        )
        .popover(isPresented: isOpen, arrowEdge: .bottom) {
            SettingPopover(row: row, values: model.settingValues, motion: .loops)
                .sizedAsTheApp(model.size)
        }
        .onDisappear {
            if model.settingsInfo.open == row {
                model.settingsInfo.close()
            }
        }
    }

    /// Whether its popover is open, which a click outside or Escape closes.
    private var isOpen: Binding<Bool> {
        Binding(
            get: { model.settingsInfo.open == row },
            set: { isOpen in
                if !isOpen, model.settingsInfo.open == row {
                    model.settingsInfo.dismiss(at: SystemTimeSource().now)
                }
            })
    }
}

/// What an ⓘ's popover shows: the setting's animation, and under it the line
/// that says what the setting does, the one under its name or its section's
/// footer.
struct SettingPopover: View {
    let row: SettingsRow
    /// The values of Settings, which the animation reads.
    let values: SettingValues
    let motion: WelcomeAnimation.Motion

    @Environment(\.appSize) private var appSize

    var body: some View {
        let line = row.popoverLine(with: values.review)?.text
        VStack(alignment: .leading, spacing: CGFloat(appSize.scaled(8))) {
            if case .animation(let animation) = row.animation {
                SettingAnimationView(animation: animation, values: values, motion: motion, description: line)
            }
            if let line {
                line
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    // As wide as the animation, so it wraps there, and the
                    // popover is as tall as its lines.
                    .scaledFrame(width: SettingAnimationView.size.width, alignment: .leading)
                    // The animation reads it to VoiceOver as its description.
                    .accessibilityHidden(true)
            }
        }
        .padding(CGFloat(appSize.scaled(10)))
    }
}
