import CoreData
import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// `Fixtures/store-v1.sqlite` is a store file written by the last Core Data build, at the end of the SwiftData port's
/// pass 1, so that pass 2 can test opening what the phone holds. Pass 2's migration test opens a copy under SwiftData,
/// through the V1 to V2 stage, and checks the rows below and both indexes.
///
/// Its data is synthetic and covers the awkward rows:
/// - every check-in type, a miss, a day off, a check-in with no type and no value, one with an empty value, one saved
///   at another hour, one added days later, two on one day, and one on a daylight-saving day;
/// - a habit with no time window, one with two, and one never checked in;
/// - reminders, one turned off, and uneven day bitmasks.
///
/// Each test works on a copy; the file is never opened in place. The owner's backup never goes in the repo.
///
/// `WriteStoreFixture` wrote it. The suite here checks what it holds.
@Suite struct StoreFixtureTests {
    static let calendar = Calendar.newYork

    // MARK: - What it holds

    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/HabitPandaSwiftUI.sqlite")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let fixture = try #require(
            Bundle(for: Marker.self).url(forResource: "store-v1", withExtension: "sqlite"),
            "Fixtures/store-v1.sqlite is in the test bundle")
        try FileManager.default.copyItem(at: fixture, to: url)
    }

    func text(_ date: Date?) -> String {
        guard let date else { return "nil" }
        let parts = Self.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(
            format: "%04d-%02d-%02d %02d:%02d", parts.year!, parts.month!, parts.day!, parts.hour!, parts.minute!)
    }

    func number(_ uuid: UUID?) -> String {
        uuid.map { String($0.uuidString.suffix(3)) } ?? "nil"
    }

    @Test func itMatchesThisBuildsModel() throws {
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        let model = TestStore().controller.container.managedObjectModel
        #expect(model.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata))
    }

    @Test func itHoldsEveryRow() throws {
        let context = PersistenceController(url: url).container.viewContext

        let windows = TimeWindow.getAll(context: context).map {
            "\(number($0.uuid)) \($0.displayEmoji) \($0.displayName) | order \($0.order) | days \($0.applicableDayIndexes)"
        }
        #expect(
            windows == [
                "201 🌅 Morning | order 0 | days [0, 1, 2, 3, 4, 5, 6]",
                "202 🌤️ Afternoon | order 1 | days [1, 2, 3, 4, 5]",
                "203 🌙 Evening | order 2 | days [0, 1, 2, 3, 4, 5, 6]",
            ])

        let habits = Habit.getAll(sortedBy: [("order", .asc)], context: context).map { habit in
            let windows = (habit.timeWindows as? Set<TimeWindow> ?? []).sorted { $0.order < $1.order }
            return [
                "\(number(habit.uuid)) \(habit.name ?? "nil")", "order \(habit.order)", habit.checkInTypeRaw ?? "nil",
                "\(habit.frequencyPerWeek)x/wk", "days \(habit.applicableDayIndexes)",
                "cooldown \(habit.checkInCooldownDays)", "windows \(windows.map(\.displayName))",
                "created \(text(habit.createdAt))", "first \(text(habit.firstCheckInDate))",
            ].joined(separator: " | ")
        }
        #expect(
            habits == [
                "101 Make the bed | order 0 | success | 7x/wk | days [0, 1, 2, 3, 4, 5, 6] | cooldown 0 | windows [\"Morning\"] | created 2026-03-01 08:01 | first 2026-03-02 00:00",
                "102 Run | order 1 | successOrFailure | 3x/wk | days [1, 3, 5] | cooldown 1 | windows [\"Morning\", \"Evening\"] | created 2026-03-01 08:02 | first 2026-03-02 00:00",
                "103 Journal | order 2 | sentimentEmoji | 7x/wk | days [0, 1, 2, 3, 4, 5, 6] | cooldown 0 | windows [] | created 2026-03-01 08:03 | first 2026-03-02 00:00",
                "104 Deep work | order 3 | letterGrade | 10x/wk | days [1, 2, 3, 4, 5] | cooldown 0 | windows [\"Afternoon\"] | created 2026-03-01 08:04 | first 2026-03-02 00:00",
                "105 Old habit | order 4 | success | 1x/wk | days [0, 1, 2, 3, 4, 5, 6] | cooldown 0 | windows [] | created 2026-03-01 08:05 | first 2026-03-02 00:00",
                "106 Never checked in | order 5 | letterGrade | 2x/wk | days [0, 6] | cooldown 0 | windows [] | created 2026-03-01 08:06 | first nil",
            ])

        let checkIns = CheckIn.getAll(sortedBy: [("uuid", .asc)], context: context).map { checkIn in
            [
                number(checkIn.uuid), checkIn.habit?.name ?? "nil", text(checkIn.checkInDate),
                checkIn.typeRaw ?? "nil", checkIn.valueRaw.map { "\"\($0)\"" } ?? "nil",
                "created \(text(checkIn.createdAt))",
            ].joined(separator: " | ")
        }
        #expect(
            checkIns == [
                "401 | Make the bed | 2026-03-02 00:00 | success | nil | created 2026-03-02 21:00",
                "402 | Make the bed | 2026-03-03 00:00 | success | nil | created 2026-03-05 21:00",
                "403 | Make the bed | 2026-03-04 00:00 | success | nil | created 2026-03-04 21:00",
                "404 | Make the bed | 2026-03-05 00:00 | dayOff | nil | created 2026-03-05 21:00",
                "405 | Make the bed | 2026-03-08 00:00 | success | nil | created 2026-03-08 21:00",
                "406 | Run | 2026-03-02 00:00 | successOrFailure | \"✅\" | created 2026-03-02 21:00",
                "407 | Run | 2026-03-04 00:00 | successOrFailure | \"❌\" | created 2026-03-04 21:00",
                "408 | Run | 2026-03-06 00:00 | successOrFailure | \"✅\" | created 2026-03-06 21:00",
                "409 | Journal | 2026-03-02 00:00 | sentimentEmoji | \"😄\" | created 2026-03-02 21:00",
                "410 | Journal | 2026-03-03 00:00 | sentimentEmoji | \"😢\" | created 2026-03-03 21:00",
                "411 | Journal | 2026-03-05 01:00 | sentimentEmoji | \"🙂\" | created 2026-03-05 21:00",
                "412 | Deep work | 2026-03-02 00:00 | letterGrade | \"A\" | created 2026-03-02 21:00",
                "413 | Deep work | 2026-03-03 00:00 | letterGrade | \"F\" | created 2026-03-03 21:00",
                "414 | Deep work | 2026-03-04 00:00 | letterGrade | \"B\" | created 2026-03-04 21:00",
                "415 | Deep work | 2026-03-04 00:00 | letterGrade | \"C\" | created 2026-03-04 21:00",
                "416 | Old habit | 2026-03-02 00:00 | nil | nil | created 2026-03-02 21:00",
                "417 | Old habit | 2026-03-03 00:00 | successOrFailure | \"\" | created 2026-03-03 21:00",
            ])

        let reminders = Reminder.getAll(context: context).sorted { number($0.uuid) < number($1.uuid) }.map {
            "\(number($0.uuid)) \($0.habit?.name ?? "nil") | \(String(format: "%d:%02d", $0.hour, $0.minute)) | days \($0.frequencyDays) | "
                + "\($0.isEnabled ? "on" : "off") | created \(text($0.createdAt))"
        }
        #expect(
            reminders == [
                "301 Make the bed | 7:30 | days [0, 1, 2, 3, 4, 5, 6] | on | created 2026-03-01 09:01",
                "302 Run | 6:15 | days [1, 3, 5] | on | created 2026-03-01 09:02",
                "303 Never checked in | 20:00 | days [0, 6] | off | created 2026-03-01 09:03",
            ])
    }

    @Test func itHoldsHistory() throws {
        let context = PersistenceController(url: url).container.viewContext
        let request = NSPersistentHistoryChangeRequest.fetchHistory(after: nil as NSPersistentHistoryToken?)
        let result = try context.execute(request) as? NSPersistentHistoryResult
        let transactions = try #require(result?.result as? [NSPersistentHistoryTransaction])
        #expect(!transactions.isEmpty)
    }
}

/// Writes `Fixtures/store-v1.sqlite`, through this build's `PersistenceController`, on demand only. To write it
/// again, only while the app is still on Core Data:
/// `TEST_RUNNER_WRITE_FIXTURE=1 xcodebuild test -project HabitPandaSwiftUI.xcodeproj -scheme HabitPandaSwiftUI
/// -destination "id=<simulator>" -only-testing:HabitPandaSwiftUITests/WriteStoreFixture`
@Suite struct WriteStoreFixture {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WRITE_FIXTURE"] == "1"))
    func writeTheFixture() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "HabitPandaSwiftUI.sqlite")

        // Opening it as the app does seeds the three time windows, as on a first launch.
        let controller = PersistenceController(url: url)
        let context = controller.container.viewContext
        Self.insertRows(into: context)
        try PersistenceController.save(context: context)

        // Reopened in rollback-journal mode, SQLite folds its write-ahead log into the one file, so the fixture is a
        // single file.
        let coordinator = controller.container.persistentStoreCoordinator
        for store in coordinator.persistentStores {
            try coordinator.remove(store)
        }
        let options: [String: Any] = [
            NSPersistentHistoryTrackingKey: true,
            NSSQLitePragmasOption: ["journal_mode": "DELETE"],
        ]
        let store = try coordinator.addPersistentStore(type: .sqlite, at: url, options: options)
        try coordinator.remove(store)
        #expect(!FileManager.default.fileExists(atPath: url.path(percentEncoded: false) + "-wal"))

        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(
            path: "Fixtures/store-v1.sqlite")
        try FileManager.default.createDirectory(
            at: fixture.deletingLastPathComponent(), withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: fixture.path(percentEncoded: false)) {
            try FileManager.default.removeItem(at: fixture)
        }
        try FileManager.default.copyItem(at: url, to: fixture)
    }

    private static func insertRows(into context: NSManagedObjectContext) {
        let calendar = Calendar.newYork
        let windows = TimeWindow.getAll(context: context)
        for (window, number) in zip(windows, [201, 202, 203]) {
            window.uuid = id(number)
        }
        let (morning, afternoon, evening) = (windows[0], windows[1], windows[2])
        afternoon.applicableDayIndexes = [1, 2, 3, 4, 5]  // edited: weekdays only

        func habit(
            _ number: Int, _ name: String, _ type: CheckInType, perWeek: Int, days: [Int] = Array(0...6),
            windows: [TimeWindow] = [], cooldown: Int = 0
        ) -> Habit {
            let habit = Habit(context: context)
            habit.uuid = id(number)
            habit.name = name
            habit.order = Int32(number - 101)
            habit.createdAt = march(1, 8, number - 100)
            habit.checkInTypeRaw = type.rawValue
            habit.frequencyPerWeek = Int32(perWeek)
            habit.applicableDayIndexes = days
            habit.timeWindows = NSSet(array: windows)
            habit.checkInCooldownDays = Int32(cooldown)
            return habit
        }

        var checkInNumber = 400
        func checkIn(_ habit: Habit, on day: Date, _ type: CheckInType?, _ value: String?, added: Date? = nil) {
            checkInNumber += 1
            let checkIn = CheckIn(context: context)
            checkIn.uuid = id(checkInNumber)
            checkIn.habit = habit
            checkIn.checkInDate = day
            checkIn.createdAt = added ?? calendar.date(bySettingHour: 21, minute: 0, second: 0, of: day)
            checkIn.typeRaw = type?.rawValue
            checkIn.valueRaw = value
            habit.noteCheckIn(on: day)
        }

        func reminder(_ number: Int, _ habit: Habit, _ hour: Int, _ minute: Int, days: [Int], isEnabled: Bool = true) {
            let reminder = Reminder(context: context)
            reminder.uuid = id(number)
            reminder.habit = habit
            reminder.hour = Int32(hour)
            reminder.minute = Int32(minute)
            reminder.frequencyDays = days
            reminder.isEnabled = isEnabled
            reminder.createdAt = march(1, 9, number - 300)
        }

        let bed = habit(101, "Make the bed", .success, perWeek: 7, windows: [morning])
        checkIn(bed, on: march(2), .success, nil)
        checkIn(bed, on: march(3), .success, nil, added: march(5, 21))  // added two days later
        checkIn(bed, on: march(4), .success, nil)
        checkIn(bed, on: march(5), .dayOff, nil)
        checkIn(bed, on: march(8), .success, nil)  // 23 hours long in New York

        let run = habit(
            102, "Run", .successOrFailure, perWeek: 3, days: [1, 3, 5], windows: [morning, evening], cooldown: 1)
        checkIn(run, on: march(2), .successOrFailure, "✅")
        checkIn(run, on: march(4), .successOrFailure, "❌")
        checkIn(run, on: march(6), .successOrFailure, "✅")

        let journal = habit(103, "Journal", .sentimentEmoji, perWeek: 7)
        checkIn(journal, on: march(2), .sentimentEmoji, "😄")
        checkIn(journal, on: march(3), .sentimentEmoji, "😢")
        checkIn(journal, on: march(5, 1), .sentimentEmoji, "🙂")  // saved at another hour, as from another time zone

        let deepWork = habit(104, "Deep work", .letterGrade, perWeek: 10, days: [1, 2, 3, 4, 5], windows: [afternoon])
        checkIn(deepWork, on: march(2), .letterGrade, "A")
        checkIn(deepWork, on: march(3), .letterGrade, "F")
        checkIn(deepWork, on: march(4), .letterGrade, "B")
        checkIn(deepWork, on: march(4), .letterGrade, "C")

        let old = habit(105, "Old habit", .success, perWeek: 1)
        checkIn(old, on: march(2), nil, nil)  // no type and no value
        checkIn(old, on: march(3), .successOrFailure, "")  // an empty value, from a type changed since

        let never = habit(106, "Never checked in", .letterGrade, perWeek: 2, days: [0, 6])

        reminder(301, bed, 7, 30, days: Array(0...6))
        reminder(302, run, 6, 15, days: [1, 3, 5])
        reminder(303, never, 20, 0, days: [0, 6], isEnabled: false)
    }

}

/// Only to find the test bundle, where the fixture is.
private final class Marker {}

/// A fixed ID per row, so a test can tell a row came through by its ID, as notification identifiers need.
private func id(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

/// The given day in March 2026, in New York, at the given time.
private func march(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    Calendar.newYork.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
}
