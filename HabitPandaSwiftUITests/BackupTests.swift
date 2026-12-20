import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A backup holds every stored value, reads back as it was written, and goes in whole or not at all.
@Suite struct BackupTests {
    static let calendar = Calendar.newYork
    /// A daylight-saving day.
    static let day = calendar.day(2026, 3, 8)

    /// Every value differs from its model's default, and the optional ones are nil somewhere, so one that's dropped
    /// on the way in shows. In the order a backup lists them.
    static let sample: Backup = {
        let ids = (0..<6).map { UUID(uuidString: "00000000-0000-0000-0000-00000000000\($0)")! }
        // A date with a fraction that decimal seconds can't hold: files must keep it exactly.
        let added = Date(timeIntervalSinceReferenceDate: 820_000_000.1234567)
        return Backup(
            writtenAt: added,
            timeWindows: [
                .init(applicableDaysOfWeekBitmask: nil, emoji: "🌙", name: "Evening", order: nil, uuid: nil),
                .init(applicableDaysOfWeekBitmask: 62, emoji: "🌅", name: "Morning, early", order: 0, uuid: ids[0]),
            ],
            habits: [
                .init(
                    applicableDaysOfWeekBitmask: nil, checkInCooldownDays: nil, checkInTypeRaw: nil,
                    createdAt: added - 86_400, frequencyPerWeek: 14, name: "Stretch", order: nil, uuid: ids[5],
                    timeWindows: [], reminders: [], checkIns: []),
                .init(
                    // A number habit's columns are kept when its type changes, so a grade habit can hold them.
                    amount: 7.5, amountRule: "orFewer",
                    applicableDaysOfWeekBitmask: 65, checkInCooldownDays: 2, checkInTypeRaw: "letterGrade",
                    createdAt: added, frequencyPerWeek: 3, lowestCounting: "B", name: "Read \"slowly\", daily",
                    order: 0, priorityDays: [calendar.adding(days: -1, to: day), day], quickAmounts: [10, 2.5],
                    unit: "pages, \"short\"", uuid: ids[1],
                    valueMeanings: ["A": "A chapter, \"slowly\"", "😄": "Any, with tea"],
                    timeWindows: [0, 1],
                    reminders: [
                        .init(
                            createdAt: added + 60, frequencyDaysRaw: 42, hour: 7, isEnabled: false, minute: 45,
                            uuid: ids[2]),
                        .init(
                            createdAt: added + 120, frequencyDaysRaw: nil, hour: 21, isEnabled: true, minute: 5,
                            uuid: nil),
                    ],
                    checkIns: [
                        .init(
                            checkInDate: calendar.adding(days: -1, to: day), createdAt: added + 3600.5,
                            typeRaw: "dayOff", uuid: nil, valueRaw: nil),
                        .init(checkInDate: day, createdAt: added, typeRaw: "letterGrade", uuid: ids[3], valueRaw: "B"),
                        .init(checkInDate: day, createdAt: added + 1, typeRaw: nil, uuid: ids[4], valueRaw: ""),
                        .init(
                            checkInDate: calendar.adding(days: 1, to: day), createdAt: added + 2, typeRaw: "number",
                            uuid: nil, valueRaw: "1234.5"),
                    ]),
            ])
    }()

    let folder = FileManager.default.temporaryDirectory.appending(path: "Backups-\(UUID().uuidString)")

    /// The guard on every later model change: a column is in the backup, or it's named here with its reason.
    @Test func everyStoredColumnIsInTheBackup() throws {
        let habit = Self.sample.habits[1]
        let kept: [String: Any] = [
            "Habit": habit, "CheckIn": habit.checkIns[0], "Reminder": habit.reminders[0],
            "TimeWindow": Self.sample.timeWindows[0],
        ]
        // Set again from the habit's check-ins on the way in.
        let leftOut: [String: Set<String>] = ["Habit": ["firstCheckInDate"]]
        // Held by where the row sits in the file: under its habit, or in the habit's list of time windows.
        let byPlace: [String: Set<String>] = ["CheckIn": ["habit"], "Reminder": ["habit"], "TimeWindow": ["habits"]]
        let entities = TestStore().container.schema.entities
        #expect(Set(entities.map(\.name)) == Set(kept.keys))
        for entity in entities {
            let value = try #require(kept[entity.name])
            let names = Set(Mirror(reflecting: value).children.compactMap(\.label))
            let stored = Set(entity.attributes.map(\.name)).union(entity.relationships.map(\.name))
            let missing = stored.subtracting(names).subtracting(leftOut[entity.name] ?? [])
                .subtracting(byPlace[entity.name] ?? [])
            #expect(missing.isEmpty, "\(entity.name) has columns the backup drops")
        }
    }

    @Test func aBackupGoesThroughAFileAndTheStoreUnchanged() async throws {
        let file = try await Self.sample.write(to: folder)
        let read = try await Backup.read(file)
        #expect(read == Self.sample)

        // On disk, over a store that already holds something else.
        let store = TestStore(onDisk: true)
        let old = store.makeHabit(name: "Old")
        store.makeCheckIn(for: old, on: Self.day, type: .success, value: nil)
        store.context.insert(Reminder(habit: old))
        old.timeWindows = [store.makeTimeWindow(name: "Old window", order: 0)]
        try store.save()
        let saves = try store.saveCount { try read.restore(into: store.context) }
        #expect(saves == 1)
        #expect(try Backup.make(context: store.context, now: read.writtenAt) == read)

        let url: URL = try #require(store.url)
        // Kept: a context doesn't keep its container.
        let reopened = try ModelContainer.habitPanda(url: url)
        let again = reopened.mainContext
        #expect(try Backup.make(context: again, now: read.writtenAt) == read)
        // Nothing of the old store is left behind.
        #expect(try again.fetchCount(FetchDescriptor<Habit>()) == 2)
        #expect(try again.fetchCount(FetchDescriptor<CheckIn>()) == 4)
        #expect(try again.fetchCount(FetchDescriptor<Reminder>()) == 2)
        #expect(try again.fetchCount(FetchDescriptor<TimeWindow>()) == 2)
        // Each habit's days on the grid start at its earliest check-in again.
        let firstDays = try Habit.getAll(sortBy: [SortDescriptor(\.name)], context: again).map(\.firstCheckInDate)
        #expect(firstDays == [Self.calendar.adding(days: -1, to: Self.day), nil])
    }

    /// A file from before a column was added has no value for it, not even null.
    @Test func aBackupFromBeforeTheNewestColumnsStillReads() throws {
        let file = try JSONEncoder().encode(Self.sample)
        var json = try #require(try JSONSerialization.jsonObject(with: file) as? [String: Any])
        var habits = try #require(json["habits"] as? [[String: Any]])
        for name in ["amount", "amountRule", "lowestCounting", "priorityDays", "quickAmounts", "unit", "valueMeanings"]
        {
            #expect(habits[1].removeValue(forKey: name) != nil, "\(name) is in the file")
        }
        json["habits"] = habits

        let read = try Backup.decode(JSONSerialization.data(withJSONObject: json))

        var expected = Self.sample
        expected.habits[1].amount = nil
        expected.habits[1].amountRule = nil
        expected.habits[1].lowestCounting = nil
        expected.habits[1].priorityDays = nil
        expected.habits[1].quickAmounts = nil
        expected.habits[1].unit = nil
        expected.habits[1].valueMeanings = nil
        #expect(read.habits[1] == expected.habits[1])
        #expect(read.habits[1].priorityDays == nil)
        #expect(read.habits.map(\.checkIns.count) == expected.habits.map(\.checkIns.count))
    }

    @Test func restoringKeepsWhatWasThereAsAFile() async throws {
        let store = TestStore()
        store.makeHabit(name: "Old")
        try store.save()

        try await Backup.replaceEverything(with: Self.sample, context: store.context, folder: folder)

        #expect(try Backup.make(context: store.context, now: Self.sample.writtenAt) == Self.sample)
        let before = try await Backup.read(folder.appending(path: Backup.beforeRestore))
        #expect(before.habits.map(\.name) == ["Old"])
        // Outside the count of copies.
        #expect(Backup.files(in: folder).isEmpty)
    }

    @Test func nothingIsRestoredWhenWhatIsThereCantBeKept() async throws {
        let store = TestStore()
        store.makeHabit(name: "Old")
        try store.save()
        // A file where the folder would go.
        try Data("x".utf8).write(to: folder)

        await #expect(throws: (any Error).self) {
            try await Backup.replaceEverything(with: Self.sample, context: store.context, folder: folder)
        }

        #expect(try Habit.getAll(context: store.context).map(\.name) == ["Old"])
        #expect(!store.context.hasChanges)
    }

    @Test func everyCopyIsKeptNewestFirst() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: folder.appending(path: "Mine.json"))
        try Data("x".utf8).write(to: folder.appending(path: Backup.beforeRestore))
        var backup = Self.sample
        for day in 0..<7 {
            backup.writtenAt = Self.sample.writtenAt + Double(day) * 86_400
            try await backup.write(to: folder)
        }

        #expect(Backup.files(in: folder).count == 7)
        #expect(Backup.files(in: folder).first?.lastPathComponent == backup.fileName)
        // A file that isn't one of these is left alone, and no half-written one stays.
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        #expect(names.count == 9 && names.contains("Mine.json") && names.contains(Backup.beforeRestore))
    }

    /// Undo after a swipe puts the copy back with its bytes and its date, which the list of copies shows.
    @Test func aDeletedCopyGoesBackAsItWas() async throws {
        let file = try await Self.sample.write(to: folder)
        let past = Date(timeIntervalSinceReferenceDate: 820_000_000)
        try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: file.path(percentEncoded: false))
        let bytes = try Data(contentsOf: file)

        let deleted = try Backup.delete(file)
        #expect(Backup.files(in: folder).isEmpty)
        try deleted.putBack()

        #expect(Backup.files(in: folder) == [file])
        #expect(try Data(contentsOf: file) == bytes)
        let modified = try FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))
        #expect((modified[.modificationDate] as? Date) == past)
    }

    @Test func aFileThatIsntABackupIsRefused() throws {
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data("not json".utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"days":[]}"#.utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"version":1}"#.utf8)) }
        #expect(throws: Backup.Failure.newerVersion) { try Backup.decode(Data(#"{"version":2}"#.utf8)) }
        // A habit in a time window the file doesn't have.
        var broken = Self.sample
        broken.habits[1].timeWindows = [2]
        let data = try JSONEncoder().encode(broken)
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(data) }
    }

    @Test func theCSVHasALineACheckInWithItsFieldsQuoted() throws {
        let lines = Self.sample.csv(calendar: Self.calendar).components(separatedBy: "\r\n")

        #expect(lines.count == 6 && lines[5].isEmpty)
        #expect(lines[0] == "Date,Habit,Type,Value,Added")
        #expect(lines[1].hasPrefix(#"2026-03-07,"Read ""slowly"", daily",dayOff,,"#))
        #expect(lines[2].hasPrefix(#"2026-03-08,"Read ""slowly"", daily",letterGrade,B,"#))
        // A check-in with no type has the default one.
        #expect(lines[3].hasPrefix(#"2026-03-08,"Read ""slowly"", daily",success,,"#))
        // An amount as it's stored, with a period whatever the phone's language.
        #expect(lines[4].hasPrefix(#"2026-03-09,"Read ""slowly"", daily",number,1234.5,"#))
    }

    /// The round trip on the owner's data: a duplicate of the newest copy of the phone's store is backed up, restored
    /// into an empty store, and backed up again. Skipped on a machine with no copy.
    @Test(.enabled(if: newestCopy != nil)) func aCopyOfThePhonesStoreGoesRoundUnchanged() async throws {
        let copy = try #require(Self.newestCopy)
        // One place, emptied before and after, so a run that crashes leaves no copy past the next run.
        let place = FileManager.default.temporaryDirectory.appending(path: "PhoneCopy")
        try? FileManager.default.removeItem(at: place)
        defer { try? FileManager.default.removeItem(at: place) }
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        for name in ["HabitPandaSwiftUI.sqlite", "HabitPandaSwiftUI.sqlite-wal", "HabitPandaSwiftUI.sqlite-shm"] {
            let source = copy.appending(path: name)
            if FileManager.default.fileExists(atPath: source.path(percentEncoded: false)) {
                try FileManager.default.copyItem(at: source, to: place.appending(path: name))
            }
        }
        let phone = try ModelContainer.habitPanda(url: place.appending(path: "HabitPandaSwiftUI.sqlite"))
        let backup = try Backup.make(context: phone.mainContext, now: Self.sample.writtenAt)
        let read = try await Backup.read(try await backup.write(to: place.appending(path: "Backups")))

        let empty = TestStore()
        try read.restore(into: empty.context)

        #expect(try Backup.make(context: empty.context, now: Self.sample.writtenAt) == backup)
        #expect(!backup.habits.isEmpty && !backup.timeWindows.isEmpty)
    }

    nonisolated static let newestCopy: URL? = {
        let backups = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Backups")
        let copies = (try? FileManager.default.contentsOfDirectory(atPath: backups.path(percentEncoded: false))) ?? []
        return copies.sorted().last.map { backups.appending(path: $0) }.flatMap {
            let store = $0.appending(path: "HabitPandaSwiftUI.sqlite")
            return FileManager.default.fileExists(atPath: store.path(percentEncoded: false)) ? $0 : nil
        }
    }()
}
