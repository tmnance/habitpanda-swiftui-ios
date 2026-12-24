import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A store from before habits had a picture, written by the version it was at and opened as the app opens it.
@Suite struct StoreMigrationTests {
    let url = FileManager.default.temporaryDirectory.appending(
        path: "StoreFiles/\(UUID().uuidString)/HabitPandaSwiftUI.sqlite")

    /// Each name in the store before, and what it's called after.
    static let names: [(before: String, picture: String?, after: String)] = [
        ("📖 Read", "📖", "Read"),
        ("🧘🏽‍♀️  Meditate", "🧘🏽‍♀️", "Meditate"),
        ("🇪🇸Spanish", "🇪🇸", "Spanish"),
        // Opening it again leaves the second one in the name.
        ("🎸🎶 Practice", "🎸", "🎶 Practice"),
        ("Stretch", nil, "Stretch"),
        ("Walk 🐕", nil, "Walk 🐕"),
        ("5 pushups", nil, "5 pushups"),
        ("# steps", nil, "# steps"),
        ("💧", nil, "💧"),
    ]

    @Test func aNamesLeadingEmojiBecomesItsPictureAndTheRestIsAsItWas() throws {
        try writeVersion7()
        let file = StoreFile(url: url)
        let before = try contents(of: file)
        // What was written is in the file, so the comparison isn't of nothing.
        #expect(before["ZHABIT"]?.count == Self.names.count)
        #expect(before["ZCHECKIN"]?.count == Self.names.count * 3)
        #expect(before["ZREMINDER"]?.count == Self.names.count && before["ZTIMEWINDOW"]?.count == 2)
        #expect(before["ZHABIT"]?.allSatisfy { $0["ZPICTURE"] == nil } == true)
        // A value with zero bytes in it is compared whole: the UUID, and the priority day's text, deep in its column.
        let priorityDay = "2026-03-09".utf8.map { String(format: "%02x", $0) }.joined()
        #expect(before["ZHABIT"]?.allSatisfy { $0["ZUUID"]?.count == 32 } == true)
        #expect(before["ZHABIT"]?.allSatisfy { $0["ZPRIORITYDAYSRAW"]?.contains(priorityDay) == true } == true)

        // The second time, the store is at version 8 already, so the stage doesn't run. That's what keeps it right: run
        // again, it would lift the second emoji of a name that had two.
        for _ in 0..<2 {
            try open { context in
                let habits = try Habit.getAll(context: context)
                #expect(habits.map(\.name) == Self.names.map(\.after))
                #expect(habits.map(\.picture) == Self.names.map(\.picture))
            }
        }

        // Every value of every row, but for the names, and how many times a row was saved. The picture is new.
        let after = try contents(of: file)
        #expect(Set(after.keys) == Set(before.keys))
        for (table, rows) in before {
            #expect(kept(after[table] ?? [], of: table) == kept(rows, of: table), "\(table)")
        }
        #expect(try file.checkInIndexColumns().isSuperset(of: [["ZHABIT", "ZDAYRAW"], ["ZDAYRAW"]]))
    }

    /// What the rows hold still means the same to the app.
    @Test func theMigratedStoreWorks() throws {
        try writeVersion7()
        try open { context in
            let habit = try #require(try Habit.getAll(context: context).first)
            #expect(habit.nameWithPicture == "📖 Read")
            #expect(habit.priorityDays == [Day(2026, 3, 9)])
            #expect(habit.valueMeanings == ["A": "A chapter"] && habit.quickAmountList == [10, 2.5])
            #expect(habit.orderedTimeWindows.map(\.name) == ["Morning", "☀️ Midday"])
            #expect(habit.reminders?.count == 1)
            _ = try habit.addCheckIn(on: Day(2026, 3, 12), context: context)
            let habitID = habit.persistentModelID
            let days = try context.fetch(
                FetchDescriptor<CheckIn>(
                    predicate: #Predicate { $0.habit.persistentModelID == habitID }, sortBy: [SortDescriptor(\.dayRaw)])
            ).map(\.day)
            #expect(days == [Day(2026, 3, 8), Day(2026, 3, 9), Day(2026, 3, 10), Day(2026, 3, 12)])
        }
    }

    // MARK: - The files

    /// Opens the store as the app does, and closes it.
    func open(_ body: (ModelContext) throws -> Void) throws {
        let container = try ModelContainer.habitPanda(url: url)
        try withExtendedLifetime(container) { try body(container.mainContext) }
    }

    /// A store as the build before this one left it, with every column set.
    func writeVersion7() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: SchemaV7.self)
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = container.mainContext
        context.autosaveEnabled = false
        let added = Date(timeIntervalSinceReferenceDate: 820_000_000.125)
        // A time window's emoji is its own, and its name isn't touched.
        let windows = [("Morning", "🌅"), ("☀️ Midday", "🌤️")].enumerated().map { order, window in
            let row = SchemaV7.TimeWindow(name: window.0, emoji: window.1)
            row.order = Int32(order)
            row.applicableDaysOfWeekBitmask = 62
            context.insert(row)
            return row
        }
        for (order, name) in Self.names.map(\.before).enumerated() {
            let habit = SchemaV7.Habit(name: name, createdAt: added + Double(order))
            context.insert(habit)
            habit.order = Int32(order)
            habit.applicableDaysOfWeekBitmask = 65
            habit.checkInCooldownDays = 2
            habit.checkInTypeRaw = "letterGrade"
            habit.firstCheckInDayRaw = "2026-03-08"
            habit.frequencyPerWeek = 3
            habit.lowestCounting = "B"
            habit.amount = 7.5
            habit.amountRule = "orFewer"
            habit.priorityDaysRaw = ["2026-03-09"]
            habit.quickAmounts = [10, 2.5]
            habit.unit = "pages"
            habit.valueMeanings = ["A": "A chapter"]
            habit.timeWindows = windows
            let reminder = SchemaV7.Reminder(habit: habit, createdAt: added)
            reminder.frequencyDaysRaw = 42
            reminder.hour = 7
            reminder.minute = 45
            reminder.isEnabled = order % 2 == 0
            context.insert(reminder)
            for (day, value) in [("2026-03-08", "B"), ("2026-03-09", "A"), ("2026-03-10", nil)] {
                context.insert(
                    SchemaV7.CheckIn(
                        day: try #require(Day(stored: day)), createdAt: added, habit: habit,
                        typeRaw: value == nil ? "dayOff" : "letterGrade", valueRaw: value))
            }
        }
        try context.save()
    }

    /// Every row of every table that holds the app's data, by table: the four, and which habits are in which time windows.
    func contents(of file: StoreFile) throws -> [String: [[String: String]]] {
        let tables = try file.values("name", "SELECT name FROM sqlite_master WHERE type = 'table'")
            .filter { $0.hasPrefix("Z") && !["Z_PRIMARYKEY", "Z_METADATA", "Z_MODELCACHE"].contains($0) }
        #expect(tables.count == 5, "\(tables)")
        return try Dictionary(
            uniqueKeysWithValues: tables.map { ($0, try file.rows("SELECT * FROM \($0) ORDER BY 1, 2")) })
    }

    /// What the migration leaves alone in a table's rows.
    func kept(_ rows: [[String: String]], of table: String) -> [[String: String]] {
        let changed = table == "ZHABIT" ? ["Z_OPT", "ZNAME", "ZPICTURE"] : ["Z_OPT"]
        return rows.map { row in row.filter { !changed.contains($0.key) } }
    }
}
