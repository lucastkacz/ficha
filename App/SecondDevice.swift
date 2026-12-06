import AppKit
import FichaData
import FichaICloud

/// Ficha Dev's second device: another copy of the cards on the same Mac, in
/// a folder of its own, which syncs through iCloud's Development environment
/// as another device would, so Lucas watches a change made on one reach the
/// other. Ficha Dev's debug menu opens it, its Cards window and its review
/// now, and a deck's Statistics… in that Cards window opens its own
/// Statistics window; it never shows up on its own, and has no Settings or
/// backups of its own. Like the debug menu, it's Ficha Dev's alone, and its
/// texts are verbatim, never translated (ADR 0009).
///
/// iCloud doesn't push a change to the device that made it, and both devices
/// run on one Mac, so each fetches once the other sent what iCloud took: our
/// own stand-in for the push another Mac or iPhone would get.
final class SecondDevice {
    private let model: AppModel
    private let iCloud: CloudKitSync
    private let panel: ReviewPanel
    /// Its Cards window, once Lucas opened it.
    private var cardsWindow: CardsWindow?
    /// Its Statistics window, once a deck's Statistics… in its Cards window
    /// opened it.
    private var statisticsWindow: AppWindow?

    /// Opens the second device's cards with `debugTools`, on Ficha Dev's
    /// time, and starts syncing them beside `thisMac`, in its zones.
    init(debugTools: DebugTools, beside thisMac: CloudKitSync) throws {
        let model = try AppModel(engine: try debugTools.openSecondDevice())
        let iCloud = CloudKitSync(engine: model.engine, zones: thisMac.zones, device: "Second device")
        self.model = model
        self.iCloud = iCloud
        panel = ReviewPanel(model: model, mac: SystemMacSignals { model.now })
        Task {
            await iCloud.afterSending { await thisMac.fetchNow() }
            await thisMac.afterSending { await iCloud.fetchNow() }
            await iCloud.run()
        }
        // Its review panel's "You've met them all" opens its own Cards
        // window on one of Ficha's decks, with How fast?.
        panel.whenAddingFichaDeck = { [weak self] deck in
            self?.model.fichaDeckToAdd = deck
            self?.openCards()
        }
    }

    /// Opens its Cards window, apart from this Mac's, or brings it forward.
    func openCards() {
        let window = cardsWindow ?? madeCardsWindow()
        window.subtitle = "Second device"
        window.open()
        cardsWindow = window
    }

    /// Its Cards window, new, whose decks' Statistics… open its own
    /// Statistics window.
    private func madeCardsWindow() -> CardsWindow {
        let statistics: @MainActor @Sendable (String) -> Void = { [weak self] deck in
            self?.openStatistics(onDeck: deck)
        }
        return CardsWindow(model: model, frameName: "Cards of the second device", openStatistics: statistics)
    }

    /// Opens its Statistics window on `deck`, by its whole name, apart from
    /// this Mac's, or brings it forward, picking `deck`, as this Mac's does.
    private func openStatistics(onDeck deck: String) {
        if let window = statisticsWindow, window.isVisible {
            model.deckToOpenStatisticsOn = deck
            window.bringForward()
            return
        }
        let window = AppWindow.statistics(model: model, onDeck: deck) { [weak self] in
            self?.openCards()
        }
        window.subtitle = "Second device"
        window.show()
        statisticsWindow = window
    }

    /// Opens its review panel with the cards a review now brings there.
    func reviewNow() {
        panel.openReviewNow()
    }

    /// Sends what waits and fetches what changed now, on this device.
    func syncNow() async {
        await iCloud.syncNow()
    }
}
