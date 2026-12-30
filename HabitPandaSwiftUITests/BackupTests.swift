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
        // Apart, each with its type, since the compiler gives up on all of it as one expression.
        let reminders: [Backup.Reminder] = [
            .init(createdAt: added + 60, frequencyDaysRaw: 42, hour: 7, isEnabled: false, minute: 45, uuid: ids[2]),
            .init(createdAt: added + 120, frequencyDaysRaw: nil, hour: 21, isEnabled: true, minute: 5, uuid: nil),
        ]
        let checkIns: [Backup.CheckIn] = [
            .init(dayRaw: "2026-03-07", createdAt: added + 3600.5, typeRaw: "dayOff", uuid: nil, valueRaw: nil),
            .init(
                dayRaw: "2026-03-08", createdAt: added, sourceRaw: "health", typeRaw: "letterGrade", uuid: ids[3],
                valueRaw: "B"),
            .init(dayRaw: "2026-03-08", createdAt: added + 1, typeRaw: nil, uuid: ids[4], valueRaw: ""),
            .init(dayRaw: "2026-03-09", createdAt: added + 2, typeRaw: "number", uuid: nil, valueRaw: "1234.5"),
        ]
        // None of them the target the habit has now.
        let targetRecords: [Backup.TargetRecord] = [
            .init(frequencyPerWeek: 2),
            .init(
                amount: 12.5, amountRule: "weeklyTotal", applicableDaysOfWeekBitmask: 62,
                checkInTypeRaw: "number", dayRaw: "2026-03-08", frequencyPerWeek: 6, lowestCounting: "🙂",
                unit: "min"),
        ]
        return Backup(
            writtenAt: added,
            timeWindows: [
                .init(applicableDaysOfWeekBitmask: nil, emoji: "🌙", name: "Evening", order: nil, uuid: nil),
                .init(applicableDaysOfWeekBitmask: 62, emoji: "🌅", name: "Morning, early", order: 0, uuid: ids[0]),
            ],
            habits: [
                .init(
                    applicableDaysOfWeekBitmask: nil, checkInCooldownDays: nil, checkInTypeRaw: nil,
                    createdAt: added - 86_400, frequencyPerWeek: 14, name: "Stretch", order: nil,
                    showsWhyInReminders: false, uuid: ids[5],
                    timeWindows: [], reminders: [], checkIns: [], targetRecords: [.init(frequencyPerWeek: 14)]),
                .init(
                    // A number habit's columns are kept when its type changes, so a grade habit can hold them.
                    amount: 7.5, amountRule: "orFewer",
                    applicableDaysOfWeekBitmask: 65, checkInCooldownDays: 2, checkInTypeRaw: "letterGrade",
                    createdAt: added, frequencyPerWeek: 3, healthDaysRaw: ["2026-03-07", "2026-03-08"],
                    healthRuleRaw: "workout:run:20", lowestCounting: "B", name: "Read \"slowly\", daily",
                    order: 0, picture: "📖", priorityDaysRaw: ["2026-03-07", "2026-03-08"], quickAmounts: [10, 2.5],
                    setAsideDayRaw: "2026-03-09", showsWhyInReminders: true, unit: "pages, \"short\"", uuid: ids[1],
                    valueMeanings: ["A": "A chapter, \"slowly\"", "😄": "Any, with tea"],
                    why: "So the last thing I see isn't a \"screen\",\nor two",
                    timeWindows: [0, 1], reminders: reminders, checkIns: checkIns, targetRecords: targetRecords),
            ])
    }()

    let folder = FileManager.default.temporaryDirectory.appending(path: "Backups-\(UUID().uuidString)")

    /// The guard on every later model change: a column is in the backup, or it's named here with its reason.
    @Test func everyStoredColumnIsInTheBackup() throws {
        let habit = Self.sample.habits[1]
        let kept: [String: Any] = [
            "Habit": habit, "CheckIn": habit.checkIns[0], "Reminder": habit.reminders[0],
            "TimeWindow": Self.sample.timeWindows[0],
            "TargetRecord": try #require(habit.targetRecords?[0]),
        ]
        // Set again from the habit's check-ins on the way in.
        let leftOut: [String: Set<String>] = ["Habit": ["firstCheckInDayRaw"]]
        // Held by where the row sits in the file: under its habit, or in the habit's list of time windows.
        let byPlace: [String: Set<String>] = [
            "CheckIn": ["habit"], "Reminder": ["habit"], "TimeWindow": ["habits"], "TargetRecord": ["habit"],
        ]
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
        #expect(try again.fetchCount(FetchDescriptor<TargetRecord>()) == 3)
        // Each habit's days on the grid start at its earliest check-in again.
        let firstDays = try Habit.getAll(sortBy: [SortDescriptor(\.name)], context: again).map(\.firstCheckInDay)
        #expect(firstDays == [Day(2026, 3, 7), nil])
    }

    /// A file from before a column was added has no value for it, not even null.
    @Test func aBackupFromBeforeTheNewestColumnsStillReads() throws {
        let file = try JSONEncoder().encode(Self.sample)
        var json = try #require(try JSONSerialization.jsonObject(with: file) as? [String: Any])
        var habits = try #require(json["habits"] as? [[String: Any]])
        for name in [
            "amount", "amountRule", "healthDaysRaw", "healthRuleRaw", "lowestCounting", "picture", "priorityDaysRaw",
            "quickAmounts", "setAsideDayRaw", "showsWhyInReminders", "unit", "targetRecords", "valueMeanings", "why",
        ] {
            #expect(habits[1].removeValue(forKey: name) != nil, "\(name) is in the file")
        }
        json["habits"] = habits

        let read = try Backup.decode(JSONSerialization.data(withJSONObject: json))

        var expected = Self.sample
        expected.habits[1].amount = nil
        expected.habits[1].amountRule = nil
        expected.habits[1].healthDaysRaw = nil
        expected.habits[1].healthRuleRaw = nil
        expected.habits[1].lowestCounting = nil
        expected.habits[1].picture = nil
        expected.habits[1].priorityDaysRaw = nil
        expected.habits[1].quickAmounts = nil
        expected.habits[1].setAsideDayRaw = nil
        expected.habits[1].showsWhyInReminders = nil
        expected.habits[1].targetRecords = nil
        expected.habits[1].unit = nil
        expected.habits[1].valueMeanings = nil
        expected.habits[1].why = nil
        #expect(read.habits[1] == expected.habits[1])
        #expect(read.habits[1].priorityDaysRaw == nil)
        #expect(read.habits.map(\.checkIns.count) == expected.habits.map(\.checkIns.count))
    }

    /// In a file from before habits had a picture, an emoji at the start of a name is the picture, as it is in a store
    /// from then. The rest of the file is as it was.
    @Test func aFileFromBeforePicturesTurnsLeadingEmojiIntoThem() throws {
        for (before, picture, after) in StoreMigrationTests.names {
            let read = try Backup.decode(file(version: 2, name: before, picture: nil))
            #expect(read.version == Backup.currentVersion)
            #expect(read.habits[1].picture == picture && read.habits[1].name == after)
            var expected = Self.sample
            expected.habits[1].picture = picture
            expected.habits[1].name = after
            #expect(read == expected)
        }
    }

    /// Once a file holds pictures, a name is only a name.
    @Test func aFileWithPicturesIsReadAsItIs() throws {
        for picture in ["🎸", nil] {
            let read = try Backup.decode(file(version: 3, name: "📖 Read", picture: picture))
            #expect(read.habits[1].picture == picture && read.habits[1].name == "📖 Read")
        }
    }

    /// In a store from then, a habit's target becomes its first record as the store migrates. So does one's in a file.
    @Test func aHabitFromBeforeTargetsWereKeptStartsWithTheOneItHas() throws {
        var older = Self.sample
        older.version = 3
        for index in older.habits.indices { older.habits[index].targetRecords = nil }
        let file = try JSONEncoder().encode(older)
        // No history is no key at all, as a file from then has it.
        #expect(!String(decoding: file, as: UTF8.self).contains("targetRecords"))

        let store = TestStore()
        try Backup.decode(file).restore(into: store.context)

        let habits = try Habit.getAll(context: store.context)
        #expect(habits.count == 2)
        for habit in habits {
            let records = try TargetRecord.all(of: habit, context: store.context)
            #expect(records.map(\.day) == [nil] && records.map(\.target) == [habit.target])
        }
        // Every column, so one the target doesn't read is kept too. Backed up again, it's in the file.
        let again = try Backup.make(context: store.context, now: Self.sample.writtenAt)
        #expect(again.version == Backup.currentVersion)
        #expect(
            again.habits[1].targetRecords == [
                .init(
                    amount: 7.5, amountRule: "orFewer", applicableDaysOfWeekBitmask: 65,
                    checkInTypeRaw: "letterGrade", dayRaw: nil, frequencyPerWeek: 3, lowestCounting: "B",
                    unit: "pages, \"short\"")
            ])
    }

    /// Such a file has a target history and no whys: the first comes in as it is, and the habits have no why.
    @Test func aFileFromBeforeHabitsHadAWhyIsReadAsItIs() throws {
        var older = Self.sample
        older.version = 4
        for index in older.habits.indices {
            older.habits[index].why = nil
            older.habits[index].showsWhyInReminders = nil
        }
        let file = try JSONEncoder().encode(older)
        #expect(!String(decoding: file, as: UTF8.self).contains("\"why\""))

        let store = TestStore()
        try Backup.decode(file).restore(into: store.context)

        older.version = Backup.currentVersion
        for index in older.habits.indices { older.habits[index].showsWhyInReminders = false }
        #expect(try Backup.make(context: store.context, now: Self.sample.writtenAt) == older)
    }

    /// Reminders said every why then, and its owner never chose that, so a why from such a file comes in private.
    @Test func aWhyFromBeforeItsSwitchComesInPrivate() throws {
        var older = Self.sample
        older.version = 5
        for index in older.habits.indices { older.habits[index].showsWhyInReminders = nil }
        let file = try JSONEncoder().encode(older)
        #expect(!String(decoding: file, as: UTF8.self).contains("showsWhyInReminders"))

        let store = TestStore()
        try Backup.decode(file).restore(into: store.context)

        let habits = try Habit.getAll(sortBy: [SortDescriptor(\.name)], context: store.context)
        let whys = habits.map(\.why)
        #expect(whys == [Self.sample.habits[1].why, nil])
        #expect(habits.allSatisfy { !$0.showsWhyInReminders })
    }

    /// Such a file has no rules for Apple Health and nothing set aside, and is otherwise as it is now.
    @Test func aFileFromBeforeAppleHealthIsReadAsItIs() throws {
        var older = Self.sample
        older.version = 6
        for index in older.habits.indices {
            older.habits[index].healthDaysRaw = nil
            older.habits[index].healthRuleRaw = nil
            older.habits[index].setAsideDayRaw = nil
            for checkIn in older.habits[index].checkIns.indices {
                older.habits[index].checkIns[checkIn].sourceRaw = nil
            }
        }
        let file = try JSONEncoder().encode(older)
        #expect(!String(decoding: file, as: UTF8.self).contains("ealth"))

        let store = TestStore()
        try Backup.decode(file).restore(into: store.context)

        older.version = Backup.currentVersion
        #expect(try Backup.make(context: store.context, now: Self.sample.writtenAt) == older)
    }

    /// One edited by hand, say: a rule this app can't read, or a day that isn't one.
    @Test func aRuleOrADayItCantReadIsRefused() throws {
        var broken = Self.sample
        broken.habits[1].healthRuleRaw = "sleep:8"
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(JSONEncoder().encode(broken)) }
        broken = Self.sample
        broken.habits[1].healthDaysRaw = ["2026-13-01"]
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(JSONEncoder().encode(broken)) }
        broken = Self.sample
        broken.habits[1].setAsideDayRaw = "yesterday"
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(JSONEncoder().encode(broken)) }
    }

    /// One edited by hand, say. A picture is one emoji or none.
    @Test(arguments: ["abc", "", "5", "❤", "📖📚", "📖 ", "📖 Read"])
    func aPictureThatIsntOneEmojiIsRefused(_ picture: String) throws {
        #expect(throws: Backup.Failure.notABackup) {
            try Backup.decode(file(version: 3, name: "Read", picture: picture))
        }
    }

    /// The sample as a file of a version, with its second habit's name and picture.
    func file(version: Int, name: String, picture: String?) throws -> Data {
        var backup = Self.sample
        backup.version = version
        backup.habits[1].name = name
        backup.habits[1].picture = picture
        let data = try JSONEncoder().encode(backup)
        // No picture is no key at all, as a file from before there were any has it.
        #expect(String(decoding: data, as: UTF8.self).contains("picture") == (picture != nil))
        return data
    }

    /// A file from before days were kept as text holds instants this app doesn't read, so it's refused, and says so.
    @Test func aFileFromBeforeDaysWereTextIsRefused() throws {
        var json = try #require(
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(Self.sample)) as? [String: Any])
        json["version"] = 1

        #expect(throws: Backup.Failure.olderVersion) {
            try Backup.decode(JSONSerialization.data(withJSONObject: json))
        }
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
        #expect(throws: Backup.Failure.olderVersion) { try Backup.decode(Data(#"{"version":1}"#.utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"version":2}"#.utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"version":3}"#.utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"version":4}"#.utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"version":5}"#.utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"version":6}"#.utf8)) }
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"version":7}"#.utf8)) }
        #expect(throws: Backup.Failure.newerVersion) { try Backup.decode(Data(#"{"version":8}"#.utf8)) }
        // A habit in a time window the file doesn't have.
        var broken = Self.sample
        broken.habits[1].timeWindows = [2]
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(JSONEncoder().encode(broken)) }
        // A check-in whose day isn't one, and one with no day.
        var notADay = Self.sample
        notADay.habits[1].checkIns[0].dayRaw = "March 8"
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(JSONEncoder().encode(notADay)) }
        // A target that starts on a day that isn't one.
        var notAStart = Self.sample
        notAStart.habits[1].targetRecords?[1].dayRaw = "March 8"
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(JSONEncoder().encode(notAStart)) }
        var json = try #require(
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(Self.sample)) as? [String: Any])
        var habits = try #require(json["habits"] as? [[String: Any]])
        var checkIns = try #require(habits[1]["checkIns"] as? [[String: Any]])
        checkIns[0].removeValue(forKey: "dayRaw")
        habits[1]["checkIns"] = checkIns
        json["habits"] = habits
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(JSONSerialization.data(withJSONObject: json)) }
    }

    @Test func theCSVHasALineACheckInWithItsFieldsQuoted() throws {
        let lines = Self.sample.csv().components(separatedBy: "\r\n")

        #expect(lines.count == 6 && lines[5].isEmpty)
        #expect(lines[0] == "Date,Habit,Type,Value,Added")
        #expect(lines[1].hasPrefix(#"2026-03-07,"📖 Read ""slowly"", daily",dayOff,,"#))
        #expect(lines[2].hasPrefix(#"2026-03-08,"📖 Read ""slowly"", daily",letterGrade,B,"#))
        // A check-in with no type has the default one.
        #expect(lines[3].hasPrefix(#"2026-03-08,"📖 Read ""slowly"", daily",success,,"#))
        // An amount as it's stored, with a period whatever the phone's language.
        #expect(lines[4].hasPrefix(#"2026-03-09,"📖 Read ""slowly"", daily",number,1234.5,"#))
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
