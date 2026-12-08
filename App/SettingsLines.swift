import FichaCore
import FichaData
import SwiftUI

// The line under each row of Settings that says what its setting does (ADR
// 0056, #663): FichaData's `SettingsRow.line(with:)` picks which, and here
// are its words, at most about fourteen, that don't repeat the row's name.
// Each row draws its line under its name, as Meetings' and Videos' are
// drawn, and VoiceOver reads it as the row's help.

extension SettingsLine {
    /// The line's words. A row whose line FichaData never picks, since it
    /// says what it does otherwise or holds no setting, has none.
    var text: Text? {
        switch self {
        case .takeTheKeyboard(.never):
            Text(
                "The keys stay with what you were doing until you click the panel",
                comment: """
                    Settings, in the Panel tab: under Take the keyboard, while it's Never, what that does: the review \
                    panel shows up without taking the keys.
                    """)
        case .takeTheKeyboard(.onceIdle):
            Text(
                "The panel waits until you stop typing. Then the keys answer the card, with no click",
                comment: """
                    Settings, in the Panel tab: under Take the keyboard, while it's Once you're idle, what that does: \
                    the review panel takes the keys once the user has been idle, and its keys then answer the card.
                    """)
        case .takeTheKeyboard(.always):
            Text(
                "The keys answer the card the moment it shows up, even mid-sentence",
                comment: """
                    Settings, in the Panel tab: under Take the keyboard, while it's Always, what that does: the \
                    review panel takes the keys as it shows up, even while the user is typing elsewhere.
                    """)
        case .of(let row): row.lineText
        }
    }
}

extension SettingsRow {
    /// The row's one line, or nil for a row FichaData gives none, or whose
    /// line says its option chosen, as Take the keyboard's.
    fileprivate var lineText: Text? {
        switch self {
        case .startAtLogin:
            Text(
                "\(AppVariant.current.name) opens on its own when you turn on the Mac",
                comment: "Settings, in General, with the app's name: under Start at login, what it does.")
        case .dueCountInMenuBar:
            Text(
                "A number beside \(AppVariant.current.name)'s icon. Off, the icon alone",
                comment: """
                    Settings, in General, with the app's name: under Show how many cards are due in the menu bar, \
                    what it does, and what the menu bar shows while it's off.
                    """)
        case .activeHoursStart:
            Text(
                "The earliest \(AppVariant.current.name) shows up on its own",
                comment: """
                    Settings, in Interruptions, with the app's name: under Start at, the hour active hours start at, \
                    what it does.
                    """)
        case .activeHoursEnd:
            Text(
                "The latest. After it, cards wait for the next day",
                comment: """
                    Settings, in Interruptions: under End at, the hour active hours end at, what it does: the latest \
                    the app shows up on its own.
                    """)
        case .separation:
            Text(
                "The shortest wait between two appearances",
                comment: "Settings, in Interruptions: under At least this long apart, what it does.")
        case .cardsPerAppearance:
            Text(
                "At most this many each time \(AppVariant.current.name) shows up",
                comment: "Settings, in Interruptions, with the app's name: under Cards per appearance, what it does.")
        case .reviewsADay:
            Text(
                "Cards you've learned, coming back. Past this, they wait for the next day",
                comment: """
                    Settings, in Interruptions: under Reviews a day, at most, what it counts, reviews of the cards \
                    the user has learned, and what happens past it.
                    """)
        case .lookAhead:
            Text(
                "A card due this soon comes now, so \(AppVariant.current.name) interrupts you once, not twice",
                comment: """
                    Settings, in Interruptions, with the app's name: under Bring along cards due within, the \
                    look-ahead, what it does.
                    """)
        case .waitAfterWaking:
            Text(
                "So no card greets you the second you open the Mac",
                comment: "Settings, in Interruptions: under After the Mac wakes, wait, why it waits.")
        case .fullScreenApps:
            Text(
                "An app that fills the whole screen",
                comment: """
                    Settings, in Interruptions, under Hold appearances back during: under Full-screen apps, what \
                    holds the appearances back, as Meetings' and Videos' lines say theirs.
                    """)
        case .waitAfterSuppression:
            Text(
                "How long \(AppVariant.current.name) waits once one of these, or a Focus, ends",
                comment: """
                    Settings, in Interruptions, with the app's name: under Then wait, at the end of Hold appearances \
                    back during, what it does; these are the meetings, videos and full-screen apps above it.
                    """)
        case .idleBeforeTakingTheKeyboard:
            Text(
                "No keys and no mouse for this long",
                comment: """
                    Settings, in the Panel tab: under Idle for, what being idle means, before the review panel takes \
                    the keys while Take the keyboard is Once you're idle.
                    """)
        case .closeWhenUntouched:
            Text(
                "A panel you don't touch closes. Its cards come back later",
                comment: "Settings, in the Panel tab: under Close it when untouched for, what it does.")
        case .syncWithICloud:
            Text(
                "The same cards on each of your devices, in your private iCloud",
                comment: "Settings, in Sync: under Sync with iCloud, above how sync stands, what it does.")
        case .cardsToSync:
            Text(
                "Every card, or only the decks you pick",
                comment: "Settings, in Sync: under Cards to sync, above its two choices, what it chooses.")
        case .desiredRetention:
            Text(
                "How sure you want to be of a card when it comes back. Higher means more reviews",
                comment: """
                    Settings, in Advanced: under Desired retention, above its range, what it does, as Anki's manual \
                    says it.
                    """)
        case .longestInterval:
            Text(
                "The longest a card waits between two reviews",
                comment: "Settings, in Advanced: under Longest interval, above its unit, what it does.")
        case .nextDayStartsAt:
            Text(
                "\(AppVariant.current.name)'s day turns over at this hour, not at midnight",
                comment: "Settings, in Advanced, with the app's name: under Next day starts at, what it does.")
        case .backupFrequency:
            Text(
                "A copy of your cards, saved on this Mac",
                comment: "Settings, in Advanced, under Backups: under Back up, how often, what a backup is.")
        case .backupsKept:
            Text(
                "The oldest go as new ones come",
                comment: "Settings, in Advanced, under Backups: under Backups to keep, which backups go.")
        case .takeTheKeyboard, .size, .version, .privacyPolicy, .photoCredits, .pace, .queue, .fichasDay, .meetings,
            .videos, .decksToSync, .learningSteps, .relearningSteps, .offerToFlag, .forgottenOftenAfter,
            .backupsFolder, .lastBackup, .copies, .diagnostics:
            nil
        }
    }
}

extension SettingsRow {
    /// The row's own line under its name, from before #663, which it keeps:
    /// Meetings' and Videos', or nil for a row whose line FichaData picks, or
    /// that has none.
    var ownLineText: Text? {
        switch self {
        case .meetings: Text("The camera or the microphone in use")
        case .videos: Text("An app keeping the display awake")
        default: nil
        }
    }
}

extension SettingsPopoverLine {
    /// The words an ⓘ's popover shows under the setting's animation (ADR
    /// 0062): the line under its name, or its own. A section's footer waits
    /// for the animations of the settings it explains, Pace's and
    /// Advanced's, which #709 and #710 build with their words, so none shows
    /// until then.
    var text: Text? {
        switch self {
        case .line(let line): line.text
        case .itsOwnLine(let row): row.ownLineText
        case .sectionsFooter: nil
        }
    }
}

extension View {
    /// `line` as the view's help, which VoiceOver reads, and the pointer's
    /// tooltip shows, when there is one.
    @ViewBuilder
    func settingsLineHelp(_ line: Text?) -> some View {
        if let line {
            help(line)
        } else {
            self
        }
    }
}
