import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A store from before habits had a picture, one from before their targets were kept, one from before they had a why, one
/// from before a why was private, and one from before Apple Health, each written by the version it was at and opened as the app opens it.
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

        // The second time, the store is at the newest version already, so no stage runs. That's what keeps it right: run
        // again, the first would lift the second emoji of a name that had two.
        for _ in 0..<2 {
            try open { context in
                let habits = try Habit.getAll(context: context)
                #expect(habits.map(\.name) == Self.names.map(\.after))
                #expect(habits.map(\.picture) == Self.names.map(\.picture))
            }
        }

        // Every value of every row, but for the names, and how many times a row was saved. The picture is new.
        let after = try contents(of: file)
        #expect(Set(after.keys) == Set(before.keys).union([Self.targets]))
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
            // It went through every stage.
            #expect(try TargetRecord.all(of: habit, context: context).map(\.target) == [habit.target])
            _ = try habit.addCheckIn(on: Day(2026, 3, 12), context: context)
            let habitID = habit.persistentModelID
            let days = try context.fetch(
                FetchDescriptor<CheckIn>(
                    predicate: #Predicate { $0.habit.persistentModelID == habitID }, sortBy: [SortDescriptor(\.dayRaw)])
            ).map(\.day)
            #expect(days == [Day(2026, 3, 8), Day(2026, 3, 9), Day(2026, 3, 10), Day(2026, 3, 12)])
        }
    }

    // MARK: - From version 8, before targets were kept

    /// A target as version 8 kept it, only on the habit: a plain one, one of each kind a target can be, and leftovers of
    /// another type.
    struct Kept {
        var type: String?
        var perWeek: Int32
        var lowest: String?
        var amount: Double?
        var rule: String?
        var unit: String?
        var words: String
    }

    static let kept = [
        Kept(type: nil, perWeek: 14, words: "14 a week"),
        Kept(type: "successOrFailure", perWeek: 7, words: "7 a week"),
        Kept(type: "letterGrade", perWeek: 5, lowest: "B", words: "5 a week, B or better"),
        Kept(type: "sentimentEmoji", perWeek: 3, words: "3 a week"),
        Kept(type: "number", perWeek: 1, amount: 100, rule: "weeklyTotal", unit: "pages", words: "100 pages a week"),
        Kept(type: "number", perWeek: 5, amount: 7.5, unit: "hours", words: "5 a week, 7.5 hours or more"),
        Kept(type: "number", perWeek: 6, amount: 2, rule: "orFewer", words: "6 a week, 2 or fewer"),
        Kept(type: "success", perWeek: 2, amount: 20, rule: "weeklyTotal", unit: "min", words: "2 a week"),
    ]

    /// Every habit gets one record, of the target it has, from no day in particular. Nothing else in the store changes.
    @Test func eachHabitsTargetBecomesItsFirstRecord() throws {
        try writeVersion8()
        let file = StoreFile(url: url)
        let before = try contents(of: file)
        #expect(before["ZHABIT"]?.count == Self.kept.count && before["ZCHECKIN"]?.count == Self.kept.count - 1)
        #expect(before[Self.targets] == nil)

        // The second time no stage runs, or each would have two.
        for _ in 0..<2 {
            try open { context in
                let habits = try Habit.getAll(context: context)
                #expect(habits.map(\.target.perWeekWithWhatCounts) == Self.kept.map(\.words))
                for habit in habits {
                    let records = try TargetRecord.all(of: habit, context: context)
                    #expect(records.map(\.day) == [nil] && records.map(\.target) == [habit.target])
                    #expect(records.map(\.targetDays) == [[0, 6]])
                    // As far back as anyone asks.
                    #expect(try habit.target(on: Day(2020, 1, 1), context: context) == habit.target)
                }
            }
        }

        let after = try contents(of: file)
        #expect(Set(after.keys) == Set(before.keys).union([Self.targets]))
        for (table, rows) in before {
            #expect(unchanged(after[table] ?? [], but: Self.later) == unchanged(rows), "\(table)")
        }
        // Column by column, so a value the target doesn't read is kept as well.
        let columns = [
            "ZAMOUNT", "ZAMOUNTRULE", "ZAPPLICABLEDAYSOFWEEKBITMASK", "ZCHECKINTYPERAW", "ZFREQUENCYPERWEEK",
            "ZLOWESTCOUNTING", "ZUNIT",
        ]
        let records = (after[Self.targets] ?? []).map { ($0["ZHABIT"], $0.filter { columns.contains($0.key) }) }
        let habits = (before["ZHABIT"] ?? []).map { ($0["Z_PK"], $0.filter { columns.contains($0.key) }) }
        #expect(records.count == habits.count)
        for (id, values) in habits {
            #expect(records.filter { $0.0 == id }.map(\.1) == [values])
        }
    }

    // MARK: - From version 9, before habits had a why

    /// No habit has a why, and nothing else in the store changes: a habit's targets stay as they were, with none added.
    @Test func aHabitFromBeforeWhysHasNoneAndTheRestIsAsItWas() throws {
        try writeVersion9()
        let file = StoreFile(url: url)
        let before = try contents(of: file)
        #expect(before["ZHABIT"]?.count == 2 && before["ZCHECKIN"]?.count == 2 && before["ZREMINDER"]?.count == 2)
        #expect(before[Self.targets]?.count == 4)
        #expect(before["ZHABIT"]?.allSatisfy { $0["ZWHY"] == nil } == true)

        for _ in 0..<2 {
            try open { context in
                let habits = try Habit.getAll(context: context)
                #expect(habits.map(\.name) == ["Stretch", "Read"] && habits.allSatisfy { $0.why == nil })
                for habit in habits {
                    let days = try TargetRecord.all(of: habit, context: context).map(\.day)
                    #expect(days == [nil, Day(2026, 3, 9)])
                    #expect(try habit.target(on: Day(2026, 3, 8), context: context).perWeekWithWhatCounts == "2 a week")
                    #expect(try habit.target(on: Day(2026, 3, 9), context: context) == habit.target)
                }
            }
        }

        let after = try contents(of: file)
        #expect(Set(after.keys) == Set(before.keys))
        for (table, rows) in before {
            #expect(unchanged(after[table] ?? [], but: Self.later) == unchanged(rows), "\(table)")
        }

        // And one can be written.
        try open { context in
            try #require(try Habit.getAll(context: context).first).why = "So I'm not stiff."
            try context.saveAction()
        }
        try open { context in
            let whys = try Habit.getAll(context: context).map(\.why)
            #expect(whys == ["So I'm not stiff.", nil])
        }
    }

    // MARK: - From version 10, whose reminders said every why

    /// Nobody chose to have a why in a reminder then, so each is kept and out of them. Nothing else in the store changes.
    @Test func aWhyFromBeforeItsSwitchIsKeptAndPrivate() throws {
        try writeVersion10()
        let file = StoreFile(url: url)
        let before = try contents(of: file)
        #expect(before["ZHABIT"]?.count == 2 && before["ZCHECKIN"]?.count == 2 && before["ZREMINDER"]?.count == 2)
        #expect(before[Self.targets]?.count == 2)
        #expect(before["ZHABIT"]?.count { $0["ZWHY"] != nil } == 1)
        #expect(before["ZHABIT"]?.allSatisfy { $0["ZSHOWSWHYINREMINDERS"] == nil } == true)

        for _ in 0..<2 {
            try open { context in
                let habits = try Habit.getAll(context: context)
                let whys = habits.map(\.why)
                #expect(whys == ["So I'm not \"stiff\", or late", nil])
                #expect(habits.allSatisfy { !$0.showsWhyInReminders })
                for habit in habits {
                    #expect(
                        ReminderWords.body(for: habit, showsWhys: true)
                            == "Time to check in. Your target is 5 times a week, B or better.")
                }
            }
        }

        let after = try contents(of: file)
        #expect(Set(after.keys) == Set(before.keys))
        for (table, rows) in before {
            #expect(
                unchanged(after[table] ?? [], but: ["ZSHOWSWHYINREMINDERS"]) == unchanged(rows), "\(table)")
        }

        // And the switch can be turned on.
        try open { context in
            try #require(try Habit.getAll(context: context).first).showsWhyInReminders = true
            try context.saveAction()
        }
        try open { context in
            let shown = try Habit.getAll(context: context).map(\.showsWhyInReminders)
            #expect(shown == [true, false])
        }
    }

    // MARK: - From version 11, before Apple Health and setting a habit aside

    /// Every habit is on the grid with no rule, and every check-in is the owner's. Nothing else in the store changes.
    @Test func aHabitFromBeforeAppleHealthIsAsItWas() throws {
        try writeVersion11()
        let file = StoreFile(url: url)
        let before = try contents(of: file)
        #expect(before["ZHABIT"]?.count == 2 && before["ZCHECKIN"]?.count == 2 && before["ZREMINDER"]?.count == 2)
        #expect(before[Self.targets]?.count == 2)
        #expect(before["ZHABIT"]?.count { $0["ZWHY"] != nil } == 1)

        for _ in 0..<2 {
            try open { context in
                let habits = try Habit.getAll(context: context)
                #expect(habits.count == 2 && habits.allSatisfy { !$0.isSetAside && $0.healthRuleRaw == nil })
                let shown = habits.map(\.showsWhyInReminders)
                #expect(shown == [true, false])
                #expect(try context.fetch(FetchDescriptor<CheckIn>()).allSatisfy { !$0.isFromHealth })
            }
        }

        let after = try contents(of: file)
        #expect(Set(after.keys) == Set(before.keys))
        // The new columns are empty, so none of them is in a row.
        for (table, rows) in before {
            #expect(unchanged(after[table] ?? []) == unchanged(rows), "\(table)")
        }

        // And both can be used.
        try open { context in
            let habit = try #require(try Habit.getAll(context: context).first)
            habit.checkInTypeRaw = CheckInType.success.rawValue
            try habit.setHealthRule(.steps(8_000), today: Day(2026, 3, 10), context: context)
            try habit.setAside(on: Day(2026, 3, 10), context: context)
        }
        try open { context in
            let habit = try #require(try Habit.getAll(context: context).first)
            #expect(habit.healthRule == .steps(8_000) && habit.setAsideDay == Day(2026, 3, 10))
        }
    }

    // MARK: - The files

    /// The table of `TargetRecord`, new in version 9.
    static let targets = "ZTARGETRECORD"
    /// The columns a habit has gained since version 9.
    static let later = ["ZWHY", "ZSHOWSWHYINREMINDERS"]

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

    /// A store as the build before this one left it: a habit for each target, a check-in for all but the first, and what
    /// else a habit holds.
    func writeVersion8() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: SchemaV8.self)
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = container.mainContext
        context.autosaveEnabled = false
        let added = Date(timeIntervalSinceReferenceDate: 820_000_000.125)
        let window = SchemaV8.TimeWindow(name: "Morning", emoji: "🌅")
        window.applicableDaysOfWeekBitmask = 62
        context.insert(window)
        for (order, target) in Self.kept.enumerated() {
            // Its name starts with an emoji, which the stage to version 8 would take for its picture.
            let habit = SchemaV8.Habit(name: "🎶 Practice", createdAt: added + Double(order))
            context.insert(habit)
            habit.picture = "🎸"
            habit.order = Int32(order)
            habit.applicableDaysOfWeekBitmask = 65
            habit.checkInCooldownDays = 2
            habit.checkInTypeRaw = target.type
            habit.frequencyPerWeek = target.perWeek
            habit.lowestCounting = target.lowest
            habit.amount = target.amount
            habit.amountRule = target.rule
            habit.unit = target.unit
            habit.priorityDaysRaw = ["2026-03-09"]
            habit.quickAmounts = [10, 2.5]
            habit.valueMeanings = ["A": "A chapter"]
            habit.timeWindows = [window]
            let reminder = SchemaV8.Reminder(habit: habit, createdAt: added)
            reminder.frequencyDaysRaw = 42
            reminder.hour = 7
            context.insert(reminder)
            guard order > 0 else { continue }
            habit.firstCheckInDayRaw = "2026-03-08"
            context.insert(
                SchemaV8.CheckIn(
                    day: Day(2026, 3, 8), createdAt: added, habit: habit, typeRaw: target.type, valueRaw: "B"))
        }
        try context.save()
    }

    /// A store as the build before this one left it: two habits whose target changed once, with every column set.
    func writeVersion9() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: SchemaV9.self)
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = container.mainContext
        context.autosaveEnabled = false
        let added = Date(timeIntervalSinceReferenceDate: 820_000_000.125)
        let window = SchemaV9.TimeWindow(name: "Morning", emoji: "🌅")
        window.applicableDaysOfWeekBitmask = 62
        context.insert(window)
        for (order, name) in ["Stretch", "Read"].enumerated() {
            let habit = SchemaV9.Habit(name: name, createdAt: added + Double(order))
            context.insert(habit)
            habit.picture = "🎸"
            habit.order = Int32(order)
            habit.applicableDaysOfWeekBitmask = 65
            habit.checkInCooldownDays = 2
            habit.checkInTypeRaw = "letterGrade"
            habit.firstCheckInDayRaw = "2026-03-08"
            habit.frequencyPerWeek = 2
            habit.amount = 7.5
            habit.amountRule = "orFewer"
            habit.unit = "pages"
            habit.priorityDaysRaw = ["2026-03-09"]
            habit.quickAmounts = [10, 2.5]
            habit.valueMeanings = ["A": "A chapter"]
            habit.timeWindows = [window]
            context.insert(SchemaV9.TargetRecord(of: habit, from: nil))
            habit.frequencyPerWeek = 5
            habit.lowestCounting = "B"
            context.insert(SchemaV9.TargetRecord(of: habit, from: Day(2026, 3, 9)))
            let reminder = SchemaV9.Reminder(habit: habit, createdAt: added)
            reminder.frequencyDaysRaw = 42
            reminder.hour = 7
            context.insert(reminder)
            context.insert(
                SchemaV9.CheckIn(
                    day: Day(2026, 3, 8), createdAt: added, habit: habit, typeRaw: "letterGrade", valueRaw: "B"))
        }
        try context.save()
    }

    /// A store as the build before this one left it: two habits, one with a why, with every column set.
    func writeVersion10() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: SchemaV10.self)
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = container.mainContext
        context.autosaveEnabled = false
        let added = Date(timeIntervalSinceReferenceDate: 820_000_000.125)
        let window = SchemaV10.TimeWindow(name: "Morning", emoji: "🌅")
        window.applicableDaysOfWeekBitmask = 62
        context.insert(window)
        for (order, name) in ["Stretch", "Read"].enumerated() {
            let habit = SchemaV10.Habit(name: name, createdAt: added + Double(order))
            context.insert(habit)
            habit.picture = "🎸"
            habit.order = Int32(order)
            habit.applicableDaysOfWeekBitmask = 65
            habit.checkInCooldownDays = 2
            habit.checkInTypeRaw = "letterGrade"
            habit.firstCheckInDayRaw = "2026-03-08"
            habit.frequencyPerWeek = 5
            habit.lowestCounting = "B"
            habit.amount = 7.5
            habit.amountRule = "orFewer"
            habit.unit = "pages"
            habit.priorityDaysRaw = ["2026-03-09"]
            habit.quickAmounts = [10, 2.5]
            habit.valueMeanings = ["A": "A chapter"]
            habit.why = order == 0 ? "So I'm not \"stiff\", or late" : nil
            habit.timeWindows = [window]
            context.insert(SchemaV10.TargetRecord(of: habit, from: nil))
            let reminder = SchemaV10.Reminder(habit: habit, createdAt: added)
            reminder.frequencyDaysRaw = 42
            reminder.hour = 7
            context.insert(reminder)
            context.insert(
                SchemaV10.CheckIn(
                    day: Day(2026, 3, 8), createdAt: added, habit: habit, typeRaw: "letterGrade", valueRaw: "B"))
        }
        try context.save()
    }

    /// A store as the build before this one left it: two habits, one with a why its reminders say, with every column set.
    func writeVersion11() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: SchemaV11.self)
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = container.mainContext
        context.autosaveEnabled = false
        let added = Date(timeIntervalSinceReferenceDate: 820_000_000.125)
        let window = SchemaV11.TimeWindow(name: "Morning", emoji: "🌅")
        window.applicableDaysOfWeekBitmask = 62
        context.insert(window)
        for (order, name) in ["Stretch", "Read"].enumerated() {
            let habit = SchemaV11.Habit(name: name, createdAt: added + Double(order))
            context.insert(habit)
            habit.picture = "🎸"
            habit.order = Int32(order)
            habit.applicableDaysOfWeekBitmask = 65
            habit.checkInCooldownDays = 2
            habit.checkInTypeRaw = "letterGrade"
            habit.firstCheckInDayRaw = "2026-03-08"
            habit.frequencyPerWeek = 5
            habit.lowestCounting = "B"
            habit.amount = 7.5
            habit.amountRule = "orFewer"
            habit.unit = "pages"
            habit.priorityDaysRaw = ["2026-03-09"]
            habit.quickAmounts = [10, 2.5]
            habit.valueMeanings = ["A": "A chapter"]
            habit.why = order == 0 ? "So I'm not \"stiff\", or late" : nil
            habit.showsWhyInReminders = order == 0
            habit.timeWindows = [window]
            context.insert(SchemaV11.TargetRecord(of: habit, from: nil))
            let reminder = SchemaV11.Reminder(habit: habit, createdAt: added)
            reminder.frequencyDaysRaw = 42
            reminder.hour = 7
            context.insert(reminder)
            context.insert(
                SchemaV11.CheckIn(
                    day: Day(2026, 3, 8), createdAt: added, habit: habit, typeRaw: "letterGrade", valueRaw: "B"))
        }
        try context.save()
    }

    /// Every row of every table that holds the app's data, by table: one for each model, and which habits are in which
    /// time windows.
    func contents(of file: StoreFile) throws -> [String: [[String: String]]] {
        let tables = try file.values("name", "SELECT name FROM sqlite_master WHERE type = 'table'")
            .filter { $0.hasPrefix("Z") && !["Z_PRIMARYKEY", "Z_METADATA", "Z_MODELCACHE"].contains($0) }
        #expect(tables.count == (tables.contains(Self.targets) ? 6 : 5), "\(tables)")
        return try Dictionary(
            uniqueKeysWithValues: tables.map { ($0, try file.rows("SELECT * FROM \($0) ORDER BY 1, 2")) })
    }

    /// What the migration leaves alone in a table's rows.
    func kept(_ rows: [[String: String]], of table: String) -> [[String: String]] {
        unchanged(rows, but: table == "ZHABIT" ? ["ZNAME", "ZPICTURE"] + Self.later : [])
    }

    /// The rows without some columns, and without what's Core Data's own: how many times each was saved, and its number
    /// for the table, which a new table moves. The table of habits in time windows has that number in its columns' names.
    func unchanged(_ rows: [[String: String]], but changed: [String] = []) -> [[String: String]] {
        rows.map { row in
            let kept = row.filter { !["Z_OPT", "Z_ENT"].contains($0.key) && !changed.contains($0.key) }
            return Dictionary(uniqueKeysWithValues: kept.map { ($0.key.replacing(/^Z_\d+/, with: "Z_"), $0.value) })
        }
    }
}
