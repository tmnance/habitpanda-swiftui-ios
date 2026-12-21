import Foundation
import SwiftData

// The store's models, in seven versions. The app uses version 7 through the type names at the end of this file.
//
// Version 1 is the store as the last Core Data build left it (the model file it had, with the first check-in date),
// frozen: the same entities, property names, optionality, Integer 32 columns, relationships and delete rules, so its
// version hashes equal that model's and SwiftData knows the phone's store as version 1. Never change it.
//
// Version 2 drops `Habit.checkIns`, so a check-in's habit is a one-way relationship, and adds two indexes on check-ins.
// SwiftData loads every key of a to-many relationship whenever its owner is fetched or a row joins it, so with the
// relationship each check-in cost 21 to 26 ms at 10 years of data, and without it 0.5 to 2.5 ms (the SwiftData port
// design, trial 7). Nothing walks a habit's check-ins: they are always fetched by a query. Never change it either: the
// phone's store has been at it.
//
// Version 3 adds two optional columns to a habit: the lowest grade or mood that counts toward its target, and what each
// of its values means. Never change it either.
//
// Version 4 adds one more: the days the habit was one of that day's priorities. Never change it either.
//
// Version 5 adds what a habit tracked with a number needs: its unit, its amount and how that counts, and its quick
// amounts. A number check-in needs no column: its value is the amount, written "7.5" (`Amount.stored`). Never change it
// either.
//
// Versions 6 and 7 keep each day as text, "2026-12-21" (`Day`), instead of the instant its day started where the phone
// was, so a day stays the same day in every time zone: a check-in's day, a habit's first check-in, and its priority
// days. Version 6 adds the text beside each instant and the stage into it fills it in; version 7 drops the instants and
// moves both check-in indexes to the day. A custom stage can't read a column the stage it runs with drops, so it takes
// two.
//
// The column types (Int32, optional integers with defaults) are as the store has them. Tidying them is a later,
// versioned change with its own migration test.

enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self] }

    @Model final class Habit {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var checkInCooldownDays: Int32? = 0
        var checkInTypeRaw: String?
        var createdAt: Date
        var firstCheckInDate: Date?
        var frequencyPerWeek: Int32 = 1
        var name: String
        var order: Int32? = 0
        var uuid: UUID
        @Relationship(deleteRule: .cascade, inverse: \SchemaV1.CheckIn.habit) var checkIns: [SchemaV1.CheckIn]? = []
        @Relationship(deleteRule: .cascade, inverse: \SchemaV1.Reminder.habit) var reminders: [SchemaV1.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV1.TimeWindow.habits)
        var timeWindows: [SchemaV1.TimeWindow]? = []

        init(name: String, createdAt: Date, uuid: UUID) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        var checkInDate: Date
        var createdAt: Date
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        var habit: SchemaV1.Habit

        init(checkInDate: Date, createdAt: Date, habit: SchemaV1.Habit) {
            self.checkInDate = checkInDate
            self.createdAt = createdAt
            self.habit = habit
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV1.Habit

        init(createdAt: Date, habit: SchemaV1.Habit) {
            self.createdAt = createdAt
            self.habit = habit
        }
    }

    @Model final class TimeWindow {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var emoji: String
        var name: String
        var order: Int32? = 0
        var uuid: UUID?
        var habits: [SchemaV1.Habit]? = []

        init(emoji: String, name: String) {
            self.emoji = emoji
            self.name = name
        }
    }
}

enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self] }

    @Model final class Habit {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var checkInCooldownDays: Int32? = 0
        var checkInTypeRaw: String?
        var createdAt: Date
        /// The day of the habit's earliest check-in, of any type: where its days start on the grid. Kept by the
        /// check-in functions in `Habit.swift`.
        var firstCheckInDate: Date?
        var frequencyPerWeek: Int32 = 1
        var name: String
        var order: Int32? = 0
        var uuid: UUID
        @Relationship(deleteRule: .cascade, inverse: \SchemaV2.Reminder.habit) var reminders: [SchemaV2.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV2.TimeWindow.habits)
        var timeWindows: [SchemaV2.TimeWindow]? = []

        init(name: String, createdAt: Date = Date(), uuid: UUID = UUID()) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        // The grid's and Current Focus's date ranges, and a habit's single-row lookups, seek instead of scanning.
        // SwiftData adds an index to an existing store only as it migrates, so the stage from version 1 is what puts
        // them on the phone's store. Never put an #Index inside #if: @Model drops it without a word.
        #Index<CheckIn>([\.habit, \.checkInDate], [\.checkInDate])

        var checkInDate: Date
        var createdAt: Date
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        /// One way: a habit doesn't list its check-ins, so deleting a habit deletes them first (`Habit.delete`).
        var habit: SchemaV2.Habit

        init(
            checkInDate: Date, createdAt: Date = Date(), habit: SchemaV2.Habit, typeRaw: String?, valueRaw: String?,
            uuid: UUID? = UUID()
        ) {
            self.checkInDate = checkInDate
            self.createdAt = createdAt
            self.habit = habit
            self.typeRaw = typeRaw
            self.valueRaw = valueRaw
            self.uuid = uuid
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV2.Habit

        init(habit: SchemaV2.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
            self.habit = habit
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class TimeWindow {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var emoji: String
        var name: String
        var order: Int32? = 0
        var uuid: UUID?
        var habits: [SchemaV2.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }
}

enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] { [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self] }

    @Model final class Habit {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var checkInCooldownDays: Int32? = 0
        var checkInTypeRaw: String?
        var createdAt: Date
        /// The day of the habit's earliest check-in, of any type: where its days start on the grid. Kept by the
        /// check-in functions in `Habit.swift`.
        var firstCheckInDate: Date?
        var frequencyPerWeek: Int32 = 1
        /// The lowest grade or mood that counts toward the target, as a check-in stores it, or nil when any does
        /// (`WhatCounts`).
        var lowestCounting: String?
        var name: String
        var order: Int32? = 0
        var uuid: UUID
        /// What earns each grade or mood, in the owner's words, by the value as a check-in stores it. Only values that
        /// have a line are in it. One column, so a grade habit and a mood habit need no columns of their own.
        var valueMeanings: [String: String]?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV3.Reminder.habit) var reminders: [SchemaV3.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV3.TimeWindow.habits)
        var timeWindows: [SchemaV3.TimeWindow]? = []

        init(name: String, createdAt: Date = Date(), uuid: UUID = UUID()) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        // The grid's and Current Focus's date ranges, and a habit's single-row lookups, seek instead of scanning.
        // SwiftData adds an index to an existing store only as it migrates, so the stage from version 1 is what puts
        // them on the phone's store. Never put an #Index inside #if: @Model drops it without a word.
        #Index<CheckIn>([\.habit, \.checkInDate], [\.checkInDate])

        var checkInDate: Date
        var createdAt: Date
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        /// One way: a habit doesn't list its check-ins, so deleting a habit deletes them first (`Habit.delete`).
        var habit: SchemaV3.Habit

        init(
            checkInDate: Date, createdAt: Date = Date(), habit: SchemaV3.Habit, typeRaw: String?, valueRaw: String?,
            uuid: UUID? = UUID()
        ) {
            self.checkInDate = checkInDate
            self.createdAt = createdAt
            self.habit = habit
            self.typeRaw = typeRaw
            self.valueRaw = valueRaw
            self.uuid = uuid
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV3.Habit

        init(habit: SchemaV3.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
            self.habit = habit
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class TimeWindow {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var emoji: String
        var name: String
        var order: Int32? = 0
        var uuid: UUID?
        var habits: [SchemaV3.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }
}

enum SchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)
    static var models: [any PersistentModel.Type] { [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self] }

    @Model final class Habit {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var checkInCooldownDays: Int32? = 0
        var checkInTypeRaw: String?
        var createdAt: Date
        /// The day of the habit's earliest check-in, of any type: where its days start on the grid. Kept by the
        /// check-in functions in `Habit.swift`.
        var firstCheckInDate: Date?
        var frequencyPerWeek: Int32 = 1
        /// The lowest grade or mood that counts toward the target, as a check-in stores it, or nil when any does
        /// (`WhatCounts`).
        var lowestCounting: String?
        var name: String
        var order: Int32? = 0
        /// The days the habit was one of that day's priorities, each at its start, oldest first, or nil with none. Every
        /// one is kept, since a past day shows it too. One column, read with the habit: there are few habits, and at most
        /// one a day for each.
        var priorityDays: [Date]?
        var uuid: UUID
        /// What earns each grade or mood, in the owner's words, by the value as a check-in stores it. Only values that
        /// have a line are in it. One column, so a grade habit and a mood habit need no columns of their own.
        var valueMeanings: [String: String]?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV4.Reminder.habit) var reminders: [SchemaV4.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV4.TimeWindow.habits)
        var timeWindows: [SchemaV4.TimeWindow]? = []

        init(name: String, createdAt: Date = Date(), uuid: UUID = UUID()) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        // The grid's and Current Focus's date ranges, and a habit's single-row lookups, seek instead of scanning.
        // SwiftData adds an index to an existing store only as it migrates, so the stage from version 1 is what puts
        // them on the phone's store. Never put an #Index inside #if: @Model drops it without a word.
        #Index<CheckIn>([\.habit, \.checkInDate], [\.checkInDate])

        var checkInDate: Date
        var createdAt: Date
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        /// One way: a habit doesn't list its check-ins, so deleting a habit deletes them first (`Habit.delete`).
        var habit: SchemaV4.Habit

        init(
            checkInDate: Date, createdAt: Date = Date(), habit: SchemaV4.Habit, typeRaw: String?, valueRaw: String?,
            uuid: UUID? = UUID()
        ) {
            self.checkInDate = checkInDate
            self.createdAt = createdAt
            self.habit = habit
            self.typeRaw = typeRaw
            self.valueRaw = valueRaw
            self.uuid = uuid
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV4.Habit

        init(habit: SchemaV4.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
            self.habit = habit
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class TimeWindow {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var emoji: String
        var name: String
        var order: Int32? = 0
        var uuid: UUID?
        var habits: [SchemaV4.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }
}

enum SchemaV5: VersionedSchema {
    static let versionIdentifier = Schema.Version(5, 0, 0)
    static var models: [any PersistentModel.Type] { [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self] }

    @Model final class Habit {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var checkInCooldownDays: Int32? = 0
        var checkInTypeRaw: String?
        var createdAt: Date
        /// The day of the habit's earliest check-in, of any type: where its days start on the grid. Kept by the
        /// check-in functions in `Habit.swift`.
        var firstCheckInDate: Date?
        var frequencyPerWeek: Int32 = 1
        /// The lowest grade or mood that counts toward the target, as a check-in stores it, or nil when any does
        /// (`WhatCounts`).
        var lowestCounting: String?
        var name: String
        var order: Int32? = 0
        /// A number habit's amount: what a day counts at, or what the week adds up to, by `amountRule`. Kept when the
        /// habit's type changes, as `valueMeanings` is, in case it changes back.
        var amount: Double?
        /// How a number habit's amount counts, as `AmountRule` stores it: "orMore", "orFewer", or "weeklyTotal". Nil is
        /// "orMore".
        var amountRule: String?
        /// The days the habit was one of that day's priorities, each at its start, oldest first, or nil with none. Every
        /// one is kept, since a past day shows it too. One column, read with the habit: there are few habits, and at most
        /// one a day for each.
        var priorityDays: [Date]?
        /// A number habit's quick amounts, which the day's options show as tiles: up to four, in their order, or nil
        /// with none.
        var quickAmounts: [Double]?
        /// What a number habit counts in, such as "pages", as typed, or nil without one.
        var unit: String?
        var uuid: UUID
        /// What earns each grade or mood, in the owner's words, by the value as a check-in stores it. Only values that
        /// have a line are in it. One column, so a grade habit and a mood habit need no columns of their own.
        var valueMeanings: [String: String]?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV5.Reminder.habit) var reminders: [SchemaV5.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV5.TimeWindow.habits)
        var timeWindows: [SchemaV5.TimeWindow]? = []

        init(name: String, createdAt: Date = Date(), uuid: UUID = UUID()) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        // The grid's and Current Focus's date ranges, and a habit's single-row lookups, seek instead of scanning.
        // SwiftData adds an index to an existing store only as it migrates, so the stage from version 1 is what puts
        // them on the phone's store. Never put an #Index inside #if: @Model drops it without a word.
        #Index<CheckIn>([\.habit, \.checkInDate], [\.checkInDate])

        var checkInDate: Date
        var createdAt: Date
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        /// One way: a habit doesn't list its check-ins, so deleting a habit deletes them first (`Habit.delete`).
        var habit: SchemaV5.Habit

        init(
            checkInDate: Date, createdAt: Date = Date(), habit: SchemaV5.Habit, typeRaw: String?, valueRaw: String?,
            uuid: UUID? = UUID()
        ) {
            self.checkInDate = checkInDate
            self.createdAt = createdAt
            self.habit = habit
            self.typeRaw = typeRaw
            self.valueRaw = valueRaw
            self.uuid = uuid
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV5.Habit

        init(habit: SchemaV5.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
            self.habit = habit
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class TimeWindow {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var emoji: String
        var name: String
        var order: Int32? = 0
        var uuid: UUID?
        var habits: [SchemaV5.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }
}

/// Version 5 with each stored day as text besides its instant, for the stage from version 5 to fill in
/// (`HabitPandaMigrationPlan.fillInDays`). A store is at it only while it migrates: the stage after drops the instants.
/// Never change it either.
enum SchemaV6: VersionedSchema {
    static let versionIdentifier = Schema.Version(6, 0, 0)
    static var models: [any PersistentModel.Type] { [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self] }

    @Model final class Habit {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var checkInCooldownDays: Int32? = 0
        var checkInTypeRaw: String?
        var createdAt: Date
        var firstCheckInDate: Date?
        var firstCheckInDayRaw: String?
        var frequencyPerWeek: Int32 = 1
        var lowestCounting: String?
        var name: String
        var order: Int32? = 0
        var amount: Double?
        var amountRule: String?
        var priorityDays: [Date]?
        var priorityDaysRaw: [String]?
        var quickAmounts: [Double]?
        var unit: String?
        var uuid: UUID
        var valueMeanings: [String: String]?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV6.Reminder.habit) var reminders: [SchemaV6.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV6.TimeWindow.habits)
        var timeWindows: [SchemaV6.TimeWindow]? = []

        init(name: String, createdAt: Date = Date(), uuid: UUID = UUID()) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        #Index<CheckIn>([\.habit, \.checkInDate], [\.checkInDate])

        var checkInDate: Date
        var createdAt: Date
        var dayRaw: String = ""
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        var habit: SchemaV6.Habit

        init(
            checkInDate: Date, createdAt: Date = Date(), habit: SchemaV6.Habit, typeRaw: String?, valueRaw: String?,
            uuid: UUID? = UUID()
        ) {
            self.checkInDate = checkInDate
            self.createdAt = createdAt
            self.habit = habit
            self.typeRaw = typeRaw
            self.valueRaw = valueRaw
            self.uuid = uuid
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV6.Habit

        init(habit: SchemaV6.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
            self.habit = habit
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class TimeWindow {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var emoji: String
        var name: String
        var order: Int32? = 0
        var uuid: UUID?
        var habits: [SchemaV6.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }
}

enum SchemaV7: VersionedSchema {
    static let versionIdentifier = Schema.Version(7, 0, 0)
    static var models: [any PersistentModel.Type] { [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self] }

    @Model final class Habit {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var checkInCooldownDays: Int32? = 0
        var checkInTypeRaw: String?
        var createdAt: Date
        /// The day of the habit's earliest check-in, of any type, as `Day.stored` writes it: where its days start on
        /// the grid. Kept by the check-in functions in `Habit.swift`, and read as `firstCheckInDay`.
        var firstCheckInDayRaw: String?
        var frequencyPerWeek: Int32 = 1
        /// The lowest grade or mood that counts toward the target, as a check-in stores it, or nil when any does
        /// (`WhatCounts`).
        var lowestCounting: String?
        var name: String
        var order: Int32? = 0
        /// A number habit's amount: what a day counts at, or what the week adds up to, by `amountRule`. Kept when the
        /// habit's type changes, as `valueMeanings` is, in case it changes back.
        var amount: Double?
        /// How a number habit's amount counts, as `AmountRule` stores it: "orMore", "orFewer", or "weeklyTotal". Nil is
        /// "orMore".
        var amountRule: String?
        /// The days the habit was one of that day's priorities, as `Day.stored` writes them, oldest first, or nil with
        /// none. Every one is kept, since a past day shows it too. One column, read with the habit: there are few
        /// habits, and at most one a day for each. Read as `priorityDays`.
        var priorityDaysRaw: [String]?
        /// A number habit's quick amounts, which the day's options show as tiles: up to four, in their order, or nil
        /// with none.
        var quickAmounts: [Double]?
        /// What a number habit counts in, such as "pages", as typed, or nil without one.
        var unit: String?
        var uuid: UUID
        /// What earns each grade or mood, in the owner's words, by the value as a check-in stores it. Only values that
        /// have a line are in it. One column, so a grade habit and a mood habit need no columns of their own.
        var valueMeanings: [String: String]?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV7.Reminder.habit) var reminders: [SchemaV7.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV7.TimeWindow.habits)
        var timeWindows: [SchemaV7.TimeWindow]? = []

        init(name: String, createdAt: Date = Date(), uuid: UUID = UUID()) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        // The grid's and Current Focus's day ranges, and a habit's single-row lookups, seek instead of scanning.
        // SwiftData adds an index to an existing store only as it migrates, so the stage from version 6 is what puts
        // them on the day. Never put an #Index inside #if: @Model drops it without a word.
        #Index<CheckIn>([\.habit, \.dayRaw], [\.dayRaw])

        var createdAt: Date
        /// The check-in's day, as `Day.stored` writes it, "2026-12-21": the same day wherever the phone is. Text of
        /// one width, so it sorts and compares by date. Read as `day`.
        var dayRaw: String = ""
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        /// One way: a habit doesn't list its check-ins, so deleting a habit deletes them first (`Habit.delete`).
        var habit: SchemaV7.Habit

        init(
            day: Day, createdAt: Date = Date(), habit: SchemaV7.Habit, typeRaw: String?, valueRaw: String?,
            uuid: UUID? = UUID()
        ) {
            self.dayRaw = day.stored
            self.createdAt = createdAt
            self.habit = habit
            self.typeRaw = typeRaw
            self.valueRaw = valueRaw
            self.uuid = uuid
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV7.Habit

        init(habit: SchemaV7.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
            self.habit = habit
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class TimeWindow {
        var applicableDaysOfWeekBitmask: Int32? = 0
        var emoji: String
        var name: String
        var order: Int32? = 0
        var uuid: UUID?
        var habits: [SchemaV7.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }
}

enum HabitPandaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self, SchemaV7.self]
    }
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
            .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self),
            .lightweight(fromVersion: SchemaV3.self, toVersion: SchemaV4.self),
            .lightweight(fromVersion: SchemaV4.self, toVersion: SchemaV5.self),
            .custom(
                fromVersion: SchemaV5.self, toVersion: SchemaV6.self, willMigrate: nil,
                didMigrate: { context in try fillInDays(context: context, calendar: calendar) }),
            .lightweight(fromVersion: SchemaV6.self, toVersion: SchemaV7.self),
        ]
    }

    /// The calendar the stage from version 5 reads each stored instant's day with: the phone's, where it is as it
    /// migrates. A test sets another with `$calendar.withValue`.
    @TaskLocal nonisolated static var calendar: Calendar = .autoupdatingCurrent

    /// Writes each stored instant's day as text beside it, once, as `Day(recorded:calendar:)` reads it: the nearest
    /// start of a day, so a day recorded at home, or within 12 hours of it, stays the day it was. Saves once.
    nonisolated static func fillInDays(context: ModelContext, calendar: Calendar) throws {
        for checkIn in try context.fetch(FetchDescriptor<SchemaV6.CheckIn>()) {
            checkIn.dayRaw = Day(recorded: checkIn.checkInDate, calendar: calendar).stored
        }
        for habit in try context.fetch(FetchDescriptor<SchemaV6.Habit>()) {
            habit.firstCheckInDayRaw = habit.firstCheckInDate.map { Day(recorded: $0, calendar: calendar).stored }
            habit.priorityDaysRaw = habit.priorityDays.map { days in
                // Two instants a day apart can't round to one day, but sort and keep each once anyway.
                Set(days.map { Day(recorded: $0, calendar: calendar) }).sorted().map(\.stored)
            }
        }
        try context.save()
    }
}

typealias Habit = SchemaV7.Habit
typealias CheckIn = SchemaV7.CheckIn
typealias Reminder = SchemaV7.Reminder
typealias TimeWindow = SchemaV7.TimeWindow

extension ModelContainer {
    /// Where the store has always been: the Core Data container was named HabitPandaSwiftUI. SwiftData's default
    /// would be `default.store`, which would start the phone empty.
    static let storeURL = URL.applicationSupportDirectory.appending(path: "HabitPandaSwiftUI.sqlite")

    /// The one place the store opens. Autosave is off: each user action saves once, at its end
    /// (`ModelContext.saveAction`). `url` is for tests that open a store file; `isInMemory` for tests and previews.
    static func habitPanda(isInMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV7.self)
        let configuration: ModelConfiguration
        if isInMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            let url = url ?? storeURL
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        }
        let container = try ModelContainer(
            for: schema, migrationPlan: HabitPandaMigrationPlan.self, configurations: configuration)
        container.mainContext.autosaveEnabled = false
        return container
    }
}
