import Foundation
import SQLite3
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A store file as the app makes one, written by the test into a folder of its own: the indexes it gets and a write
/// that lasts across a reopen. The next schema change tests its migration the same way, from a file the version before
/// writes, so no store file is kept in the repo.
@Suite struct StoreFileTests {
    let url = FileManager.default.temporaryDirectory.appending(
        path: "StoreFiles/\(UUID().uuidString)/HabitPandaSwiftUI.sqlite")

    /// Both indexes the grid's and All Check-Ins' fetches use, as their columns in the file.
    @Test func checkInsHaveBothIndexes() throws {
        do {
            let container = try ModelContainer.habitPanda(url: url)
            let context = container.mainContext
            let habit = Habit(name: "Read", createdAt: Date(timeIntervalSinceReferenceDate: 0))
            context.insert(habit)
            try habit.addCheckIn(on: Day(2026, 3, 10), context: context)
        }

        let indexes = try checkInIndexColumns()

        #expect(indexes.contains(["ZHABIT", "ZDAYRAW"]))
        #expect(indexes.contains(["ZDAYRAW"]))
    }

    /// What's saved is there when the store opens again, with its day.
    @Test func writesLastAcrossAReopen() throws {
        do {
            let container = try ModelContainer.habitPanda(url: url)
            let context = container.mainContext
            let habit = Habit(name: "Read", createdAt: Date(timeIntervalSinceReferenceDate: 0))
            context.insert(habit)
            try habit.addCheckIn(on: Day(2026, 3, 10), context: context)
            try habit.setPriority(true, on: Day(2026, 3, 10), context: context)
        }

        let container = try ModelContainer.habitPanda(url: url)
        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        let checkIns = try container.mainContext.fetch(FetchDescriptor<CheckIn>())
        #expect(checkIns.map(\.day) == [Day(2026, 3, 10)])
        #expect(habit.firstCheckInDay == Day(2026, 3, 10))
        #expect(habit.priorityDays == [Day(2026, 3, 10)])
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
