import Foundation
import SQLite3
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A store at version 2, as builds wrote it from the SwiftData port until a habit could say which values count, or at
/// version 3, from then until a habit could be a day's priority, or at version 4, from then until a habit could be
/// tracked with a number, or at version 5, from then until days were kept as text, opens at the current version with
/// everything it held, each day the one it was recorded on. `StoreFixtureTests` does the same from version 1.
@Suite struct SchemaMigrationTests {
    let url = FileManager.default.temporaryDirectory.appending(
        path: "TestStores/\(UUID().uuidString)/HabitPandaSwiftUI.sqlite")
    let day = Calendar.newYork.day(2026, 12, 14)

    func open() throws -> ModelContainer {
        try ModelContainer.habitPanda(url: url, migratingIn: .newYork)
    }

    /// A habit of each kind of row, written with version 2's own models, and closed.
    func writeVersion2() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: SchemaV2.self)
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = container.mainContext
        let window = SchemaV2.TimeWindow(name: "Morning", emoji: "🌅")
        context.insert(window)
        let habit = SchemaV2.Habit(name: "Deep work", createdAt: day)
        habit.checkInTypeRaw = "letterGrade"
        habit.frequencyPerWeek = 5
        habit.applicableDaysOfWeekBitmask = 62
        habit.checkInCooldownDays = 1
        habit.firstCheckInDate = day
        habit.order = 3
        context.insert(habit)
        habit.timeWindows = [window]
        for (value, offset) in [("B", 0), ("F", 1)] {
            context.insert(
                SchemaV2.CheckIn(
                    checkInDate: Calendar.newYork.adding(days: offset, to: day), habit: habit, typeRaw: "letterGrade",
                    valueRaw: value))
        }
        let reminder = SchemaV2.Reminder(habit: habit)
        reminder.hour = 7
        context.insert(reminder)
        try context.save()
    }

    @Test func aVersion2StoreKeepsEverythingAndCountsAsBefore() throws {
        try writeVersion2()
        let container = try open()
        let context = container.mainContext

        let habit = try #require(try Habit.getAll(context: context).first)
        #expect(habit.name == "Deep work")
        #expect(habit.checkInType == .letterGrade)
        #expect(habit.frequencyPerWeek == 5)
        #expect(habit.applicableDayIndexes == [1, 2, 3, 4, 5])
        #expect(habit.checkInCooldownDays == 1)
        #expect(habit.firstCheckInDay == Day(2026, 12, 14))
        #expect(habit.order == 3)
        #expect(habit.orderedTimeWindows.map(\.displayName) == ["Morning"])
        #expect(try Reminder.getAll(context: context).map(\.hour) == [7])
        #expect(try context.fetch(FetchDescriptor<CheckIn>()).compactMap(\.value).sorted() == ["B", "F"])
        // Any value counts, and none has a line, until the owner says otherwise.
        #expect(habit.whatCounts.words == nil)
        #expect(!habit.hasMeanings)
        #expect(
            try context.checkedCount(
                FetchDescriptor(
                    predicate: CheckIn.countingTowardTarget(
                        habitID: habit.persistentModelID, whatCounts: habit.whatCounts))) == 2)
    }

    /// What a habit's values mean is a dictionary in one column, so it's read back from the file here, not from memory.
    @Test func theNewColumnsLastAcrossAReopen() throws {
        try writeVersion2()
        let meanings = ["A": "Two hours, phone away", "B": "Two hours, with a \"break\""]
        do {
            let container = try open()
            let context = container.mainContext
            let habit = try #require(try Habit.getAll(context: context).first)
            habit.lowestCounting = "B"
            habit.valueMeanings = meanings
            try context.saveAction()
        }

        let container = try open()
        let context = container.mainContext
        let habit = try #require(try Habit.getAll(context: context).first)
        #expect(habit.lowestCounting == "B")
        #expect(habit.valueMeanings == meanings)
        #expect(habit.meaning(of: "B") == "Two hours, with a \"break\"")
        #expect(habit.meaning(of: "C") == nil)
    }

    /// The same for a store at version 3, with the columns that version added.
    @Test func aVersion3StoreKeepsEverythingAndItsHabitsCanBePriorities() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let meanings = ["A": "Two hours, phone away"]
        do {
            let schema = Schema(versionedSchema: SchemaV3.self)
            let container = try ModelContainer(
                for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let context = container.mainContext
            let habit = SchemaV3.Habit(name: "Deep work", createdAt: day)
            habit.checkInTypeRaw = "letterGrade"
            habit.firstCheckInDate = day
            habit.lowestCounting = "B"
            habit.valueMeanings = meanings
            context.insert(habit)
            context.insert(SchemaV3.CheckIn(checkInDate: day, habit: habit, typeRaw: "letterGrade", valueRaw: "C"))
            context.insert(SchemaV3.Reminder(habit: habit))
            context.insert(SchemaV3.TimeWindow(name: "Morning", emoji: "🌅"))
            try context.save()
        }

        let tomorrow = Calendar.newYork.adding(days: 1, to: day)
        do {
            let container = try open()
            let context = container.mainContext
            let habit = try #require(try Habit.getAll(context: context).first)
            #expect(habit.name == "Deep work")
            #expect(habit.lowestCounting == "B")
            #expect(habit.valueMeanings == meanings)
            #expect(habit.firstCheckInDay == Day(2026, 12, 14))
            #expect(try context.fetch(FetchDescriptor<CheckIn>()).map(\.value) == ["C"])
            #expect(try context.fetch(FetchDescriptor<CheckIn>()).map(\.day) == [Day(2026, 12, 14)])
            #expect(try Reminder.getAll(context: context).count == 1)
            #expect(try TimeWindow.getAll(context: context).map(\.displayName) == ["Morning"])
            #expect(habit.priorityDaysRaw == nil)
            for day in [tomorrow, day] {
                try habit.setPriority(true, on: Day(day, calendar: .newYork), context: context)
            }
        }

        let container = try open()
        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        #expect(habit.priorityDays == [Day(2026, 12, 14), Day(2026, 12, 15)])
    }

    /// The same for a store at version 4, whose habits can then be tracked with a number.
    @Test func aVersion4StoreKeepsEverythingAndItsHabitsCanCountANumber() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            let schema = Schema(versionedSchema: SchemaV4.self)
            let container = try ModelContainer(
                for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let context = container.mainContext
            let habit = SchemaV4.Habit(name: "Read", createdAt: day)
            habit.checkInTypeRaw = "success"
            habit.firstCheckInDate = day
            habit.priorityDays = [day]
            context.insert(habit)
            context.insert(SchemaV4.CheckIn(checkInDate: day, habit: habit, typeRaw: "success", valueRaw: nil))
            context.insert(SchemaV4.Reminder(habit: habit))
            context.insert(SchemaV4.TimeWindow(name: "Morning", emoji: "🌅"))
            try context.save()
        }

        do {
            let container = try open()
            let context = container.mainContext
            let habit = try #require(try Habit.getAll(context: context).first)
            #expect(habit.name == "Read")
            #expect(habit.priorityDays == [Day(2026, 12, 14)])
            #expect(habit.firstCheckInDay == Day(2026, 12, 14))
            #expect(try context.fetch(FetchDescriptor<CheckIn>()).map(\.type) == [.success])
            #expect(try Reminder.getAll(context: context).count == 1)
            #expect(try TimeWindow.getAll(context: context).map(\.displayName) == ["Morning"])
            #expect(habit.amount == nil)
            #expect(habit.amountRule == nil)
            #expect(habit.quickAmounts == nil)
            #expect(habit.unit == nil)
            habit.checkInTypeRaw = CheckInType.number.rawValue
            habit.amount = 100
            habit.amountRule = AmountRule.weeklyTotal.rawValue
            habit.quickAmounts = [10, 20]
            habit.unit = "pages"
            try context.save()
        }

        let container = try open()
        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        #expect(habit.checkInType == .number)
        #expect(habit.target.perWeek == "100 pages a week")
        #expect(habit.quickAmounts == [10, 20])
    }

    // MARK: - Version 5: days as instants, to days as text

    /// Where a day started, for a phone in `zone` on that day.
    func start(_ year: Int, _ month: Int, _ day: Int, in zone: String) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar.day(year, month, day)
    }

    /// A version 5 store whose check-ins were recorded at home in New York, on a trip west and one east, and one at
    /// another hour, as an older build could save, with the habit's first day and priority days as they were stored.
    func writeVersion5() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: SchemaV5.self)
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = container.mainContext
        let habit = SchemaV5.Habit(name: "Read", createdAt: day)
        habit.checkInTypeRaw = "letterGrade"
        habit.firstCheckInDate = start(2026, 3, 9, in: "Pacific/Honolulu")
        habit.priorityDays = [start(2026, 3, 10, in: "America/New_York"), start(2026, 3, 12, in: "Asia/Kolkata")]
        context.insert(habit)
        let recorded: [(Date, String)] = [
            (start(2026, 3, 9, in: "Pacific/Honolulu"), "A"),
            (start(2026, 3, 10, in: "America/New_York"), "B"),
            (start(2026, 3, 11, in: "America/Los_Angeles"), "C"),
            (start(2026, 3, 12, in: "Asia/Kolkata"), "D"),
            (start(2026, 3, 13, in: "Europe/London"), "F"),
            (Calendar.newYork.date(byAdding: .hour, value: 1, to: start(2026, 3, 14, in: "America/New_York"))!, "A"),
        ]
        for (instant, grade) in recorded {
            context.insert(
                SchemaV5.CheckIn(checkInDate: instant, habit: habit, typeRaw: "letterGrade", valueRaw: grade))
        }
        try context.save()
    }

    /// Read at home, each day is the one it was recorded on, wherever that was.
    @Test func aVersion5StoreKeepsEachDayAsItWasRecorded() throws {
        try writeVersion5()

        let container = try open()

        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        let checkIns = try container.mainContext.fetch(FetchDescriptor<CheckIn>(sortBy: [SortDescriptor(\.dayRaw)]))
        #expect(
            checkIns.map(\.dayRaw) == [
                "2026-03-09", "2026-03-10", "2026-03-11", "2026-03-12", "2026-03-13", "2026-03-14",
            ])
        #expect(checkIns.map(\.value) == ["A", "B", "C", "D", "F", "A"])
        #expect(habit.firstCheckInDayRaw == "2026-03-09")
        #expect(habit.priorityDaysRaw == ["2026-03-10", "2026-03-12"])
        // Each day is one on the grid.
        let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})
        let days = GridDay.days(
            from: Calendar.newYork.day(2026, 3, 9), through: Calendar.newYork.day(2026, 3, 14), calendar: .newYork)
        grid.load(habits: [habit], days: days, context: container.mainContext)
        let row = grid.report.row(for: habit)
        #expect((0..<6).map { row.cell($0) } == ["A", "B", "C", "D", "F", "A"].map { .grade($0) })
    }

    /// The migration reads each day where the phone is as it runs: a day's start from more than 12 hours away is the
    /// nearest day there.
    @Test func theMigrationReadsDaysWhereThePhoneIs() throws {
        try writeVersion5()
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))

        let container = try ModelContainer.habitPanda(url: url, migratingIn: tokyo)

        let checkIns = try container.mainContext.fetch(FetchDescriptor<CheckIn>(sortBy: [SortDescriptor(\.dayRaw)]))
        // Honolulu's start of the 9th is 7 PM that day in Tokyo, nearer the 10th, and New York's starts are 1 PM and
        // later there, nearer the next day too. Kolkata's start is 3:30 AM in Tokyo, and London's 9 AM, on their own.
        #expect(
            checkIns.map(\.dayRaw) == [
                "2026-03-10", "2026-03-11", "2026-03-12", "2026-03-12", "2026-03-13", "2026-03-15",
            ])
    }

    /// The days are text after the migration, and the instants and their indexes are gone.
    @Test func aVersion5StoreLosesItsInstants() throws {
        try writeVersion5()
        _ = try open()

        var database: OpaquePointer?
        try #require(
            sqlite3_open_v2(url.path(percentEncoded: false), &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK)
        defer { sqlite3_close(database) }
        func columns(_ table: String) -> Set<String> {
            var statement: OpaquePointer?
            sqlite3_prepare_v2(database, "SELECT name FROM pragma_table_info('\(table)')", -1, &statement, nil)
            defer { sqlite3_finalize(statement) }
            var names: Set<String> = []
            while sqlite3_step(statement) == SQLITE_ROW {
                names.insert(String(cString: sqlite3_column_text(statement, 0)))
            }
            return names
        }
        #expect(columns("ZCHECKIN").contains("ZDAYRAW"))
        #expect(!columns("ZCHECKIN").contains("ZCHECKINDATE"))
        #expect(columns("ZHABIT").isSuperset(of: ["ZFIRSTCHECKINDAYRAW", "ZPRIORITYDAYSRAW"]))
        #expect(columns("ZHABIT").isDisjoint(with: ["ZFIRSTCHECKINDATE", "ZPRIORITYDAYS"]))
    }
}
