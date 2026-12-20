import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What Settings and Backup say about the copies.
@Suite struct BackupWordsTests {
    let calendar = Calendar.newYork
    let locale = Locale(identifier: "en_US")

    func lastCopy(_ date: Date?) -> String {
        BackupWords.lastCopy(date, now: calendar.day(2026, 3, 8), calendar: calendar, locale: locale)
    }

    @Test func settingsSaysWhenTheLastCopyWasMade() {
        #expect(lastCopy(calendar.day(2026, 2, 12)) == "Feb 12")
        #expect(lastCopy(calendar.day(2025, 12, 12)) == "Dec 12, 2025")
        #expect(BackupWords.lastCopyNote(calendar.day(2026, 2, 12)) == "The date of your last copy.")
    }

    @Test func settingsSaysSoWhenThereIsNone() {
        #expect(lastCopy(nil) == "None yet")
        #expect(BackupWords.lastCopyNote(nil) == "Nothing is backed up yet. A copy is made only when you ask.")
    }

    @Test func theLastCopyIsTheNewestOneAskedFor() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Backups-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(Backup.lastCopyDate(in: folder) == nil)

        // What a restore kept isn't a copy anyone asked for.
        try await BackupTests.sample.write(to: folder, named: Backup.beforeRestore)
        #expect(Backup.lastCopyDate(in: folder) == nil)

        var backup = BackupTests.sample
        var dates: [Date] = []
        for days in [3, 1] {
            backup.writtenAt = BackupTests.sample.writtenAt + Double(days) * 86_400
            let file = try await backup.write(to: folder)
            try FileManager.default.setAttributes(
                [.modificationDate: backup.writtenAt], ofItemAtPath: file.path(percentEncoded: false))
            dates.append(backup.writtenAt)
        }
        var last = try #require(Backup.lastCopyDate(in: folder))
        #expect(abs(last.timeIntervalSince(dates[0])) < 1)

        // The older one, renamed in the Files app, now sorts as the newest by name.
        let older = try #require(Backup.files(in: folder).last)
        try FileManager.default.moveItem(at: older, to: folder.appending(path: "HabitPanda before a trip.json"))
        #expect(Backup.files(in: folder).count == 2)
        last = try #require(Backup.lastCopyDate(in: folder))
        #expect(abs(last.timeIntervalSince(dates[0])) < 1)
    }

    @Test func aRestoreSaysWhatTheCopyHoldsWhatIsLostAndWhatIsKept() {
        #expect(
            BackupWords.restoreQuestion(BackupTests.sample, calendar: calendar, locale: locale)
                == "It holds 2 habits and 4 check-ins, the last on Mar 9, 2026. Everything in the app now is replaced. "
                + "What's here now is kept first, as Before restore.json.")
    }

    @Test func anEmptyCopySaysSo() {
        let empty = Backup(writtenAt: calendar.day(2026, 3, 8))
        #expect(
            BackupWords.restoreQuestion(empty, calendar: calendar, locale: locale)
                .hasPrefix("It holds 0 habits and 0 check-ins. Everything in the app now is replaced."))
    }

    @Test func largeCountsAreGrouped() {
        var backup = BackupTests.sample
        let checkIn = backup.habits[1].checkIns[0]
        backup.habits = [backup.habits[1]]
        backup.habits[0].checkIns = Array(repeating: checkIn, count: 2357)
        #expect(BackupWords.holdings(backup, locale: locale) == "1 habit and 2,357 check-ins")
    }
}
