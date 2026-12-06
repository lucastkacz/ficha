import AppKit
import FichaData
import SwiftUI

extension AppWindow {
    /// The Statistics window (ADR 0058), the app's own, one at a time, as
    /// the app's delegate keeps it, on the cards in `model`, opening on the
    /// deck `deck`, by its whole name, as a deck's Statistics… in the Cards
    /// window opens it, or on All decks when it's nil, as the menu's
    /// Statistics… does: drawn at the app's size, never past its screen
    /// (`StatisticsView`). It reads what it shows before its first layout,
    /// so it opens at its size with its numbers, and again as it listens for
    /// the engine's changes. Its Open in Cards calls `openCards` once it
    /// set the card the Cards window shows (`AppModel.cardToShowInCards`,
    /// #683), which opens that window, or brings it forward.
    static func statistics(
        model: AppModel, onDeck deck: String?, openCards: @escaping @MainActor () -> Void = {}
    ) -> AppWindow {
        statistics(model: model, state: model.openStatistics(on: deck), openCards: openCards)
    }

    /// The Statistics window, as `statistics(model:onDeck:openCards:)`
    /// opens it, showing `state`, already read, as `make render` gives it a
    /// card chosen or Show All's list.
    static func statistics(
        model: AppModel, state: StatisticsState, openCards: @escaping @MainActor () -> Void = {}
    ) -> AppWindow {
        AppWindow(
            title: StatisticsView.windowTitle,
            content: StatisticsView(model: model, state: state, openCards: openCards))
    }
}

extension EnvironmentValues {
    /// Opens the Statistics window on a deck, by its whole name, as a deck's
    /// Statistics… in the Cards window does: the app's Cards window sets it
    /// (`CardsWindow`), and where none did, as in `make render`'s windows,
    /// it does nothing.
    @Entry var openStatistics: @MainActor @Sendable (String) -> Void = { _ in }
}
