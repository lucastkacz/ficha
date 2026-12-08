import FichaCore
import Foundation

/// The values of Settings a setting's animation reads (ADR 0062): the
/// review settings, and those the app keeps on its own, so each script
/// shows the user's own value, such as their 30 minutes or their 120%.
public struct SettingValues: Sendable, Equatable {
    /// The settings that decide which cards come, and when, and how the
    /// review panel behaves.
    public var review: ReviewSettings
    /// Whether the app starts at login.
    public var startsAtLogin: Bool
    /// Whether the menu bar shows how many cards are due.
    public var showsDueCount: Bool
    /// The app's one size (ADR 0056).
    public var size: CardSize
    /// How often the app backs up, and how many backups it keeps.
    public var backups: BackupSettings
    /// Whether cards sync through iCloud.
    public var syncs: Bool
    /// Whether only the cards in the decks the user chooses sync.
    public var onlyChosenDecks: Bool

    public init(
        review: ReviewSettings, startsAtLogin: Bool, showsDueCount: Bool, size: CardSize, backups: BackupSettings,
        syncs: Bool, onlyChosenDecks: Bool
    ) {
        self.review = review
        self.startsAtLogin = startsAtLogin
        self.showsDueCount = showsDueCount
        self.size = size
        self.backups = backups
        self.syncs = syncs
        self.onlyChosenDecks = onlyChosenDecks
    }

    /// Ficha's own, as a new install has them: starting at login, the menu
    /// bar's icon alone, at 100%, backing up daily and keeping 7, syncing
    /// every card.
    public static let defaults = SettingValues(
        review: .defaults, startsAtLogin: true, showsDueCount: false, size: .normal, backups: .defaults, syncs: true,
        onlyChosenDecks: false)
}
