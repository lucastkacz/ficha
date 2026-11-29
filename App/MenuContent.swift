import AppKit
import FichaCore
import FichaData
import SwiftUI

/// The menu under Ficha's icon in the menu bar (#541): the backup's and
/// iCloud's warnings while they apply, Review now, the deck in progress,
/// Cards…, Settings…, Ficha Dev's debug menu, and Quit.
struct MenuContent: View {
    let model: AppModel
    /// Opens the review panel with the cards a review now brings.
    let openReviewPanel: () -> Void
    /// Opens the Cards window.
    let openCards: () -> Void
    /// Opens the Settings window.
    let openSettings: () -> Void
    /// Opens the Settings window on its Advanced tab, scrolled to its foot,
    /// where Backups shows.
    let openBackupSettings: () -> Void
    /// Opens the Settings window on its Sync tab.
    let openSyncSettings: () -> Void
    /// Asks right away whether the review panel shows up on its own, for
    /// Ficha Dev's debug menu.
    let checkAppearance: () -> AppearanceCheck?
    /// What to do once Ficha Dev's debug menu moved its time forward.
    let timeMoved: () -> Void
    /// What Ficha Dev's debug menu does with its second device and with sync.
    let secondDevice: SecondDeviceActions
    /// Shows the Welcome page, for Ficha Dev's debug menu.
    let showWelcomePage: () -> Void

    var body: some View {
        let saysICloudIsFull = model.sync?.saysICloudIsFull == true
        if model.backups.lastBackupFailed {
            Button(action: openBackupSettings) {
                Label {
                    Text(
                        "Last backup failed",
                        comment: """
                            A menu item while the last backup failed, which opens Settings on Backups, in its Advanced \
                            tab, where it says why.
                            """)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            }
        }
        if saysICloudIsFull {
            Button(action: openSyncSettings) {
                Label {
                    Text(
                        "iCloud is full",
                        comment: """
                            A menu item while iCloud is full, which opens Settings' Sync tab, where it says changes wait \
                            until there's room.
                            """)
                } icon: {
                    Image(systemName: "exclamationmark.icloud")
                }
            }
        }
        if model.backups.lastBackupFailed || saysICloudIsFull {
            Divider()
        }
        Button(reviewNowTitle, action: openReviewPanel)
        Divider()
        if let deckLine {
            Text(deckLine)
        }
        Button(
            String(
                localized: "Cards…", comment: "A menu item that opens the Cards window, where Lucas sees all his cards."
            ),
            action: openCards)
        Button("Settings…", action: openSettings)
            .keyboardShortcut(",")
        if let debugTools = model.debugTools {
            Divider()
            DebugMenu(
                tools: debugTools, settings: model.settings, timeMoved: timeMoved,
                checkAppearance: checkAppearance, secondDevice: secondDevice, showWelcomePage: showWelcomePage)
        }
        Divider()
        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    /// "Review now", with how many cards it brings today when it brings some:
    /// the cards due, within the reviews a day (ADR 0046).
    private var reviewNowTitle: String {
        guard let due = model.progress?.due, due > 0 else {
            return String(localized: "Review now")
        }
        return String(localized: "Review now (\(due) due)")
    }

    /// The deck in progress, the queue's first deck with new cards left, by
    /// the name the app shows it by, with how many of its cards are met of
    /// all its cards, as its row in the Cards window counts them: "Arte
    /// argentino · 9 of 50". Nil while no deck has new cards left, and the
    /// menu shows no line.
    private var deckLine: String? {
        guard let deck = model.deckInProgress else {
            return nil
        }
        return String(
            localized: "\(Deck.shownName(deck.deck)) · \(deck.met) of \(deck.of)",
            comment: """
                The menu's line under Review now: the deck new cards come from now, by its name, with how many of \
                its cards are met of all its cards.
                """)
    }
}
