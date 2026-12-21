import Foundation
import SQLite3
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// `Fixtures/store-v1.sqlite` is a store file written by the last Core Data build, standing in for what the
/// phone holds. These tests open a copy as the app does, through every stage of the migration, on a phone in New York
/// where it was written, and check that every row comes through with its day, that both check-in indexes exist, and
/// that the store still records history and takes writes.
///
/// Its data is synthetic and covers the awkward rows:
/// - every check-in type, a miss, a day off, a check-in with no type and no value, one with an empty value, one saved
///   at another hour, one added days later, two on one day, and one on a daylight-saving day;
/// - a habit with no time window, one with two, and one never checked in;
/// - reminders, one turned off, and uneven day bitmasks.
///
/// Each test works on a copy; the file is never opened in place. The owner's backup never goes in the repo. The file
/// is never written again: it is what the Core Data build wrote, and no build can write it now.

@Suite struct StoreFixtureTests {
    static let calendar = Calendar.newYork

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

    @Test func everyRowComesThrough() throws {
        let container = try ModelContainer.habitPanda(url: url, migratingIn: Self.calendar)
        let context = container.mainContext

        let windows = try TimeWindow.getAll(context: context).map {
            "\(number($0.uuid)) \($0.displayEmoji) \($0.displayName) | order \($0.order ?? 0) | days \($0.applicableDayIndexes)"
        }
        #expect(
            windows == [
                "201 🌅 Morning | order 0 | days [0, 1, 2, 3, 4, 5, 6]",
                "202 🌤️ Afternoon | order 1 | days [1, 2, 3, 4, 5]",
                "203 🌙 Evening | order 2 | days [0, 1, 2, 3, 4, 5, 6]",
            ])

        let habits = try Habit.getAll(sortBy: [SortDescriptor(\.order)], context: context).map { habit in
            [
                "\(number(habit.uuid)) \(habit.name)", "order \(habit.order ?? 0)", habit.checkInTypeRaw ?? "nil",
                "\(habit.frequencyPerWeek)x/wk", "days \(habit.applicableDayIndexes)",
                "cooldown \(habit.checkInCooldownDays ?? 0)", "windows \(habit.orderedTimeWindows.map(\.displayName))",
                "created \(text(habit.createdAt))", "first \(habit.firstCheckInDayRaw ?? "nil")",
            ].joined(separator: " | ")
        }
        #expect(
            habits == [
                "101 Make the bed | order 0 | success | 7x/wk | days [0, 1, 2, 3, 4, 5, 6] | cooldown 0 | windows [\"Morning\"] | created 2026-03-01 08:01 | first 2026-03-02",
                "102 Run | order 1 | successOrFailure | 3x/wk | days [1, 3, 5] | cooldown 1 | windows [\"Morning\", \"Evening\"] | created 2026-03-01 08:02 | first 2026-03-02",
                "103 Journal | order 2 | sentimentEmoji | 7x/wk | days [0, 1, 2, 3, 4, 5, 6] | cooldown 0 | windows [] | created 2026-03-01 08:03 | first 2026-03-02",
                "104 Deep work | order 3 | letterGrade | 10x/wk | days [1, 2, 3, 4, 5] | cooldown 0 | windows [\"Afternoon\"] | created 2026-03-01 08:04 | first 2026-03-02",
                "105 Old habit | order 4 | success | 1x/wk | days [0, 1, 2, 3, 4, 5, 6] | cooldown 0 | windows [] | created 2026-03-01 08:05 | first 2026-03-02",
                "106 Never checked in | order 5 | letterGrade | 2x/wk | days [0, 6] | cooldown 0 | windows [] | created 2026-03-01 08:06 | first nil",
            ])

        let checkIns = try context.fetch(FetchDescriptor<CheckIn>()).sorted { number($0.uuid) < number($1.uuid) }.map {
            checkIn in
            [
                number(checkIn.uuid), checkIn.habit.name, checkIn.dayRaw,
                checkIn.typeRaw ?? "nil", checkIn.valueRaw.map { "\"\($0)\"" } ?? "nil",
                "created \(text(checkIn.createdAt))",
            ].joined(separator: " | ")
        }
        #expect(
            checkIns == [
                "401 | Make the bed | 2026-03-02 | success | nil | created 2026-03-02 21:00",
                "402 | Make the bed | 2026-03-03 | success | nil | created 2026-03-05 21:00",
                "403 | Make the bed | 2026-03-04 | success | nil | created 2026-03-04 21:00",
                "404 | Make the bed | 2026-03-05 | dayOff | nil | created 2026-03-05 21:00",
                "405 | Make the bed | 2026-03-08 | success | nil | created 2026-03-08 21:00",
                "406 | Run | 2026-03-02 | successOrFailure | \"✅\" | created 2026-03-02 21:00",
                "407 | Run | 2026-03-04 | successOrFailure | \"❌\" | created 2026-03-04 21:00",
                "408 | Run | 2026-03-06 | successOrFailure | \"✅\" | created 2026-03-06 21:00",
                "409 | Journal | 2026-03-02 | sentimentEmoji | \"😄\" | created 2026-03-02 21:00",
                "410 | Journal | 2026-03-03 | sentimentEmoji | \"😢\" | created 2026-03-03 21:00",
                "411 | Journal | 2026-03-05 | sentimentEmoji | \"🙂\" | created 2026-03-05 21:00",
                "412 | Deep work | 2026-03-02 | letterGrade | \"A\" | created 2026-03-02 21:00",
                "413 | Deep work | 2026-03-03 | letterGrade | \"F\" | created 2026-03-03 21:00",
                "414 | Deep work | 2026-03-04 | letterGrade | \"B\" | created 2026-03-04 21:00",
                "415 | Deep work | 2026-03-04 | letterGrade | \"C\" | created 2026-03-04 21:00",
                "416 | Old habit | 2026-03-02 | nil | nil | created 2026-03-02 21:00",
                "417 | Old habit | 2026-03-03 | successOrFailure | \"\" | created 2026-03-03 21:00",
            ])

        let reminders = try Reminder.getAll(context: context).sorted { number($0.uuid) < number($1.uuid) }.map {
            "\(number($0.uuid)) \($0.habit.name) | \(String(format: "%d:%02d", $0.hour, $0.minute)) | days \($0.frequencyDays) | "
                + "\($0.isEnabled ? "on" : "off") | created \(text($0.createdAt))"
        }
        #expect(
            reminders == [
                "301 Make the bed | 7:30 | days [0, 1, 2, 3, 4, 5, 6] | on | created 2026-03-01 09:01",
                "302 Run | 6:15 | days [1, 3, 5] | on | created 2026-03-01 09:02",
                "303 Never checked in | 20:00 | days [0, 6] | off | created 2026-03-01 09:03",
            ])
    }

    /// Both indexes, which the grid's and All Check-Ins' fetches use, as their columns in the file: on the day since
    /// version 7, where version 2 put them on the instant.
    @Test func checkInsGetBothIndexes() throws {
        _ = try ModelContainer.habitPanda(url: url, migratingIn: Self.calendar)

        let indexes = try checkInIndexColumns()

        #expect(indexes.contains(["ZHABIT", "ZDAYRAW"]))
        #expect(indexes.contains(["ZDAYRAW"]))
        #expect(!indexes.contains { $0.contains("ZCHECKINDATE") })
    }

    /// History from the Core Data build is kept, and saves go on adding to it: a Core Data build opens a store that
    /// holds history read-only unless it tracks history too, as the last one does.
    @Test func historyIsKeptAndRecorded() throws {
        let container = try ModelContainer.habitPanda(url: url, migratingIn: Self.calendar)
        let context = container.mainContext
        let before = try context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>()).count
        #expect(before > 0)

        let habit = try #require(try Habit.getAll(context: context).first)
        try habit.addCheckIn(on: Day(Self.calendar.day(2026, 3, 9), calendar: Self.calendar), context: context)

        #expect(try context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>()).count > before)
    }

    /// A write after the migration is there when the store is opened again, and the second open migrates nothing.
    @Test func writesLastAcrossAReopen() throws {
        do {
            let container = try ModelContainer.habitPanda(url: url, migratingIn: Self.calendar)
            let habit = try #require(try Habit.getAll(context: container.mainContext).first)
            try habit.addCheckIn(
                on: Day(Self.calendar.day(2026, 3, 9), calendar: Self.calendar), context: container.mainContext)
        }

        let container = try ModelContainer.habitPanda(url: url, migratingIn: Self.calendar)
        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        let checkIns = try container.mainContext.fetch(FetchDescriptor<CheckIn>()).filter { $0.habit == habit }
        #expect(checkIns.count == 6)
        #expect(checkIns.contains { $0.day == Day(2026, 3, 9) })
    }

    /// Every awkward row goes through a backup and back unchanged.
    @Test func aBackupOfEveryRowRestoresAsItWas() throws {
        let container = try ModelContainer.habitPanda(url: url, migratingIn: Self.calendar)
        let now = Self.calendar.day(2026, 3, 20)
        let backup = try Backup.make(context: container.mainContext, now: now)
        let data = try JSONEncoder().encode(backup)

        let empty = TestStore()
        try Backup.decode(data).restore(into: empty.context)

        #expect(try Backup.make(context: empty.context, now: now) == backup)
        #expect(backup.habits.count == 6 && backup.timeWindows.count == 3 && backup.checkInCount == 17)
        #expect(backup.habits.reduce(0) { $0 + $1.reminders.count } == 3)
    }

    /// The columns of each index on the check-in table, read from the file with SQLite.
    func checkInIndexColumns() throws -> Set<[String]> {
        var database: OpaquePointer?
        guard sqlite3_open_v2(url.path(percentEncoded: false), &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK
        else {
            throw SQLiteError(message: String(cString: sqlite3_errmsg(database)))
        }
        defer { sqlite3_close(database) }

        func rows(_ sql: String) throws -> [String] {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else {
                throw SQLiteError(message: String(cString: sqlite3_errmsg(database)))
            }
            defer { sqlite3_finalize(statement) }
            var values: [String] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                values.append(String(cString: sqlite3_column_text(statement, 0)))
            }
            return values
        }

        let names = try rows("SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'ZCHECKIN'")
        return Set(try names.map { try rows("SELECT name FROM pragma_index_info('\($0)') ORDER BY seqno") })
    }
}

private struct SQLiteError: Error {
    let message: String
}

/// Only to find the test bundle, where the fixture is.
private final class Marker {}
