import Foundation
import SwiftData

// The store's models. The app uses them through the type names at the end of this file.
//
// The store is at version 8, and one at version 7, which the phone's was, moves up to it as it opens
// (`HabitPandaMigrationPlan`). The versions before 7 are gone, so a store at one of them fails to open, and the app
// shows `StoreUnavailableView`. The next change to a model adds `SchemaV9` beside these and a stage from 8 to 9, and
// never changes a version a store on the phone has been at: the store is matched to it by its hashes.
//
// Each stored day is text, "2026-12-21" (`Day`), so it's the same day in every time zone. The column types (Int32,
// optional integers with defaults) are as the store has them. Tidying them is a later, versioned change with its own
// migration test.

/// The version before a habit had a picture. A store is at it only until it opens in this build. Never change it.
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
        // SwiftData adds an index to an existing store only as it migrates, and to a new one as it's made. Never put
        // an #Index inside #if: @Model drops it without a word.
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

enum SchemaV8: VersionedSchema {
    static let versionIdentifier = Schema.Version(8, 0, 0)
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
        /// The habit's picture, one emoji as typed, or nil for none, whether it was suggested or chosen. The name never
        /// holds it: `nameWithPicture` puts the two together, for outside the app.
        var picture: String?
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
        @Relationship(deleteRule: .cascade, inverse: \SchemaV8.Reminder.habit) var reminders: [SchemaV8.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV8.TimeWindow.habits)
        var timeWindows: [SchemaV8.TimeWindow]? = []

        init(name: String, createdAt: Date = Date(), uuid: UUID = UUID()) {
            self.name = name
            self.createdAt = createdAt
            self.uuid = uuid
        }
    }

    @Model final class CheckIn {
        // The grid's and Current Focus's day ranges, and a habit's single-row lookups, seek instead of scanning.
        // SwiftData adds an index to an existing store only as it migrates, and to a new one as it's made. Never put
        // an #Index inside #if: @Model drops it without a word.
        #Index<CheckIn>([\.habit, \.dayRaw], [\.dayRaw])

        var createdAt: Date
        /// The check-in's day, as `Day.stored` writes it, "2026-12-21": the same day wherever the phone is. Text of
        /// one width, so it sorts and compares by date. Read as `day`.
        var dayRaw: String = ""
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        /// One way: a habit doesn't list its check-ins, so deleting a habit deletes them first (`Habit.delete`).
        var habit: SchemaV8.Habit

        init(
            day: Day, createdAt: Date = Date(), habit: SchemaV8.Habit, typeRaw: String?, valueRaw: String?,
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
        var habit: SchemaV8.Habit

        init(habit: SchemaV8.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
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
        var habits: [SchemaV8.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }
}

/// Version 7 to version 8, which gives a habit its picture. The next version is added here, with its stage from 8.
enum HabitPandaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV7.self, SchemaV8.self] }
    static var stages: [MigrationStage] {
        [
            .custom(
                fromVersion: SchemaV7.self, toVersion: SchemaV8.self, willMigrate: nil,
                didMigrate: { context in try liftPictures(context: context) })
        ]
    }

    /// Before a habit had a picture, an emoji went at the start of its name: it moves into the picture, by the rule a
    /// backup from then and the form go by (`HabitPicture.lifted(from:)`). Saves once.
    nonisolated static func liftPictures(context: ModelContext) throws {
        for habit in try context.fetch(FetchDescriptor<SchemaV8.Habit>()) {
            guard let lifted = HabitPicture.lifted(from: habit.name) else { continue }
            habit.picture = lifted.picture
            habit.name = lifted.name
        }
        try context.save()
    }
}

typealias Habit = SchemaV8.Habit
typealias CheckIn = SchemaV8.CheckIn
typealias Reminder = SchemaV8.Reminder
typealias TimeWindow = SchemaV8.TimeWindow

extension ModelContainer {
    /// Where the store has always been: the Core Data container was named HabitPandaSwiftUI. SwiftData's default
    /// would be `default.store`, which would start the phone empty.
    static let storeURL = URL.applicationSupportDirectory.appending(path: "HabitPandaSwiftUI.sqlite")

    /// The one place the store opens. Autosave is off: each user action saves once, at its end
    /// (`ModelContext.saveAction`). `url` is for tests that open a store file; `isInMemory` for tests and previews.
    static func habitPanda(isInMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV8.self)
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
