import AppKit
import FichaCore
import FichaData
import SwiftUI

/// The menu under Ficha's icon in the menu bar (#541): the backup's and
/// iCloud's warnings while they apply, when the next card comes while none
/// waits (ADR 0052), Review now, the deck in progress, Cards…,
/// Statistics…, which opens the Cards window on Statistics, Settings…, Ficha Dev's debug menu, and Quit.
struct MenuContent: View {
    let model: AppModel
    /// Opens the review panel with the cards a review now brings.
    let openReviewPanel: () -> Void
    /// Opens the Cards window on its cards.
    let openCards: () -> Void
    /// Opens the Cards window on Statistics, with All Decks chosen (ADR
    /// 0060).
    let openStatistics: () -> Void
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
        if let nextCardLine {
            Text(nextCardLine)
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
        Button(
            String(
                localized: "Statistics…",
                comment: """
                    A menu item that opens the Cards window on Statistics, the numbers of the user's answers, in all \
                    decks.
                    """),
            action: openStatistics)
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

    /// The line at the menu's top, when the next card comes, as the state
    /// says it with the count Review now's title says (`NextCard.menuLine`,
    /// ADR 0052): "Next card around 16:40", or "That's all for today" when
    /// it comes in a later day, or "That's all for now", a time with the hour
    /// and minute as the user's Mac writes them. Nil while cards wait, and
    /// when the count or the next card couldn't be read, and the menu shows
    /// no line.
    private var nextCardLine: String? {
        guard let due = model.progress?.due, let line = model.nextCard?.menuLine(due: due) else {
            return nil
        }
        return switch line {
        case .around(let time):
            String(
                localized: "Next card around \(time.formatted(date: .omitted, time: .shortened))",
                comment: """
                    The menu's line at its top while no card waits: about when the next card comes, before Ficha's \
                    day ends, like “Next card around 4:40 PM”.
                    """)
        case .tomorrow, .notToday:
            String(
                localized: "That's all for today",
                comment: "The menu's line at its top while no card waits: no other card comes before Ficha's next day.")
        case .allForNow:
            String(
                localized: "That's all for now",
                comment: """
                    The menu's line at its top while no card waits: no card comes until the user does something, such \
                    as add cards.
                    """)
        }
    }

    /// The deck in progress, the queue's first deck with new cards left, by
    /// the name the app shows it by, with how many of its cards are met of
    /// all its cards, as its row in the Cards window counts them: "Arte
    /// argentino › Pinturas · 9 of 50". Nil while no deck has new cards
    /// left, and the menu shows no line.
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
