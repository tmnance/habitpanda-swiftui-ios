import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A store at version 2, as builds wrote it from the SwiftData port until a habit could say which values count, or at
/// version 3, from then until a habit could be a day's priority, or at version 4, from then until a habit could be
/// tracked with a number, opens at the current version with everything it held.
/// `StoreFixtureTests` does the same from version 1.
@Suite struct SchemaMigrationTests {
    let url = FileManager.default.temporaryDirectory.appending(
        path: "TestStores/\(UUID().uuidString)/HabitPandaSwiftUI.sqlite")
    let day = Calendar.newYork.day(2026, 12, 14)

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
        let container = try ModelContainer.habitPanda(url: url)
        let context = container.mainContext

        let habit = try #require(try Habit.getAll(context: context).first)
        #expect(habit.name == "Deep work")
        #expect(habit.checkInType == .letterGrade)
        #expect(habit.frequencyPerWeek == 5)
        #expect(habit.applicableDayIndexes == [1, 2, 3, 4, 5])
        #expect(habit.checkInCooldownDays == 1)
        #expect(habit.firstCheckInDate == day)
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
            let container = try ModelContainer.habitPanda(url: url)
            let context = container.mainContext
            let habit = try #require(try Habit.getAll(context: context).first)
            habit.lowestCounting = "B"
            habit.valueMeanings = meanings
            try context.saveAction()
        }

        let container = try ModelContainer.habitPanda(url: url)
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
            let container = try ModelContainer.habitPanda(url: url)
            let context = container.mainContext
            let habit = try #require(try Habit.getAll(context: context).first)
            #expect(habit.name == "Deep work")
            #expect(habit.lowestCounting == "B")
            #expect(habit.valueMeanings == meanings)
            #expect(habit.firstCheckInDate == day)
            #expect(try context.fetch(FetchDescriptor<CheckIn>()).map(\.value) == ["C"])
            #expect(try Reminder.getAll(context: context).count == 1)
            #expect(try TimeWindow.getAll(context: context).map(\.displayName) == ["Morning"])
            #expect(habit.priorityDays == nil)
            for day in [tomorrow, day] {
                try habit.setPriority(true, on: day, calendar: .newYork, context: context)
            }
        }

        let container = try ModelContainer.habitPanda(url: url)
        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        #expect(habit.priorityDays == [day, tomorrow])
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
            let container = try ModelContainer.habitPanda(url: url)
            let context = container.mainContext
            let habit = try #require(try Habit.getAll(context: context).first)
            #expect(habit.name == "Read")
            #expect(habit.priorityDays == [day])
            #expect(habit.firstCheckInDate == day)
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

        let container = try ModelContainer.habitPanda(url: url)
        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        #expect(habit.checkInType == .number)
        #expect(habit.target.perWeek == "100 pages a week")
        #expect(habit.quickAmounts == [10, 20])
    }
}
