import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on the backups' scene and its two scripts (ADR 0062, #710): when
/// backups land on the pile, as the backups' own rule says they're due,
/// and which stay, from the settings given to it.
struct SettingsBackupsSceneTests {
    let calendar: Calendar

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Argentina/Buenos_Aires"))
        self.calendar = calendar
    }

    func backups(_ frequency: BackupSettings.Frequency, kept: Int = 7) throws -> BackupSettings {
        try #require(BackupSettings(frequency: frequency, kept: kept))
    }

    @Test("Back up: a backup lands on the pile once an hour, a day or a week, as the setting says", .bug(id: 710))
    func backUp() throws {
        let periods: [BackupSettings.Frequency: TimeInterval] = [.hourly: 3_600, .daily: 86_400, .weekly: 604_800]

        for (frequency, period) in periods {
            let scene = SettingsBackupsScene(.backUp, backups: try backups(frequency), calendar: calendar)
            #expect(scene.frequency == frequency)
            #expect(scene.saves.count == 4, "\(frequency)")
            for (earlier, later) in zip(scene.saves, scene.saves.dropFirst()) {
                #expect(abs(later.timeIntervalSince(earlier) - period) < 1, "\(frequency)")
            }
        }
    }

    @Test(
        "Backups to keep: the pile reaches the number, a new one comes, and the oldest goes",
        .bug(id: 710))
    func backupsToKeep() throws {
        let scene = SettingsBackupsScene(.backupsToKeep, backups: try backups(.daily, kept: 3), calendar: calendar)

        #expect(scene.kept == 3)
        #expect(scene.saves.count == 5)
        #expect(scene.frame(at: 0.2).saved == 0)
        #expect(scene.frame(at: 0.2).pile.isEmpty)
        #expect(scene.stillFrame.saved == 5)
        #expect(scene.stillFrame.pile == [5, 4, 3])
        #expect(scene.stillFrame.going == nil)
        // Right after the fourth lands, the first goes.
        let fourth = 0.3 + 3.5 * 6.5 / 5
        #expect(scene.frame(at: fourth + 0.1).saved == 4)
        #expect(scene.frame(at: fourth + 0.1).pile == [4, 3, 2])
        #expect(scene.frame(at: fourth + 0.1).going == 1)
        #expect(scene.frame(at: 7.5) == scene.stillFrame)
        #expect(scene.frame(at: 8.2) == scene.frame(at: 0.2))
    }

    @Test("Back up keeps its pile to the number kept too", .bug(id: 710))
    func backUpKeepsItsPile() throws {
        let scene = SettingsBackupsScene(.backUp, backups: try backups(.hourly, kept: 2), calendar: calendar)

        #expect(scene.stillFrame.pile == [4, 3])
    }

    @Test("Backups to keep plays daily backups whatever the frequency set", .bug(id: 710))
    func backupsToKeepPlaysDaily() throws {
        for frequency in [BackupSettings.Frequency.hourly, .weekly] {
            let scene = SettingsBackupsScene(
                .backupsToKeep, backups: try backups(frequency, kept: 3), calendar: calendar)
            #expect(scene.frequency == .daily, "\(frequency)")
            #expect(scene.stillFrame.pile == [5, 4, 3], "\(frequency)")
        }
    }

    @Test("Back up: the backups land in turn over the loop", .bug(id: 710))
    func backUpOverTheLoop() throws {
        let scene = SettingsBackupsScene(.backUp, backups: try backups(.daily), calendar: calendar)
        let landed = [0.2, 2, 4, 6, 7.5].map { scene.frame(at: $0).saved }

        #expect(landed.first == 0)
        #expect(landed.last == 4)
        #expect(zip(landed, landed.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(landed.contains { $0 > 0 && $0 < 4 })
        #expect(scene.stillFrame.saved == 4)
    }
}
