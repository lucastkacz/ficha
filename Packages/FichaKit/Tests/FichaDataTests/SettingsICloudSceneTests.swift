import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on iCloud's scene and Sync's three scripts (ADR 0062, #711): which
/// cards answered on the Mac travel to the other device, and when, from the
/// settings given to it.
struct SettingsICloudSceneTests {
    /// Ficha's defaults, syncing as `syncs` and `onlyChosenDecks` say.
    func values(syncs: Bool = true, onlyChosenDecks: Bool = false) -> SettingValues {
        var values = SettingValues.defaults
        values.syncs = syncs
        values.onlyChosenDecks = onlyChosenDecks
        return values
    }

    @Test(
        "Sync with iCloud: a card answered on one device shows answered on the other, and stays put while it's off",
        .bug(id: 711))
    func syncWithICloud() {
        let on = SettingsICloudScene(.syncWithICloud, values: values(syncs: true))
        let off = SettingsICloudScene(.syncWithICloud, values: values(syncs: false))

        #expect(on.cards.map(\.travels) == [true])
        #expect(off.cards.map(\.travels) == [false])
        #expect(on.frame(at: 0.5).answered == 0)
        #expect(on.frame(at: 1.2).answered == 1)
        #expect(on.frame(at: 1.2).arrived == [0])
        #expect(on.frame(at: 4.5).arrived == [1])
        #expect(off.frame(at: 4.5).arrived == [0])
        #expect(on.stillFrame == on.frame(at: 4.5))
        #expect(on.frame(at: 6.5) == on.frame(at: 0.5))
    }

    @Test("Cards to sync: every card travels, or only those in the decks picked", .bug(id: 711))
    func cardsToSync() {
        let every = SettingsICloudScene(.cardsToSync, values: values(onlyChosenDecks: false))
        let picked = SettingsICloudScene(.cardsToSync, values: values(onlyChosenDecks: true))

        #expect(every.cards.map(\.deck) == [0, 1])
        #expect(every.cards.map(\.travels) == [true, true])
        #expect(picked.cards.map(\.travels) == [true, false])
        #expect(picked.onlyChosenDecks)
        #expect(!every.onlyChosenDecks)
        #expect(every.stillFrame.arrived == [1, 1])
        #expect(picked.stillFrame.arrived == [1, 0])
    }

    @Test(
        "Decks to sync: the ticked deck's cards travel, the other's don't, and each device keeps its copy",
        .bug(id: 711))
    func decksToSync() {
        let scene = SettingsICloudScene(.decksToSync, values: values(onlyChosenDecks: true))
        let off = SettingsICloudScene(.decksToSync, values: values(syncs: false, onlyChosenDecks: true))

        #expect(scene.onlyChosenDecks)
        #expect(scene.cards.map(\.travels) == [true, false])
        #expect(off.cards.map(\.travels) == [false, false])
        #expect(scene.stillFrame.answered == 2)
    }

    @Test("Decks to sync plays the ticked decks even while the values say every card syncs", .bug(id: 711))
    func decksToSyncAlwaysPlaysTheTickedDecks() {
        let scene = SettingsICloudScene(.decksToSync, values: values(onlyChosenDecks: false))

        #expect(scene.onlyChosenDecks)
        #expect(scene.cards.map(\.travels) == [true, false])
    }

    @Test("Cards to sync: a card answered is on its way partway through the loop", .bug(id: 711))
    func cardsToSyncMidLoop() {
        let scene = SettingsICloudScene(.cardsToSync, values: values(onlyChosenDecks: true))
        let midway = scene.frame(at: 2.2)

        #expect(midway.answered == 2)
        #expect(midway.arrived[0] > 0 && midway.arrived[0] < 1)
        #expect(midway.arrived[1] == 0)
    }
}
