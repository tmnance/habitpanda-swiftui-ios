import Foundation
import SwiftData

// The store's models. The app uses them through the type names at the end of this file.
//
// The store is at version 11, and one at any version from 7 on moves up to it as it opens (`HabitPandaMigrationPlan`).
// The versions before 7 are gone, so a store at one of them fails to open, and the app shows `StoreUnavailableView`. The
// next change to a model adds `SchemaV12` beside these and a stage from 11 to 12, and never changes a version a store
// on the phone has been at: the store is matched to it by its hashes.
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

/// The version before a habit's targets were kept. A store is at it only until it opens in this build. Never change it.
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

/// The version before a habit had a why. A store is at it only until it opens in this build. Never change it.
enum SchemaV9: VersionedSchema {
    static let versionIdentifier = Schema.Version(9, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self, TargetRecord.self]
    }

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
        @Relationship(deleteRule: .cascade, inverse: \SchemaV9.Reminder.habit) var reminders: [SchemaV9.Reminder]? = []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV9.TimeWindow.habits)
        var timeWindows: [SchemaV9.TimeWindow]? = []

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
        var habit: SchemaV9.Habit

        init(
            day: Day, createdAt: Date = Date(), habit: SchemaV9.Habit, typeRaw: String?, valueRaw: String?,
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
        var habit: SchemaV9.Habit

        init(habit: SchemaV9.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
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
        var habits: [SchemaV9.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }

    /// A habit's target from a day on, until its next record: one for each change, so a past week can be held against
    /// the target it had. The values are the habit's own as they were, in columns of the same names, which say what
    /// they hold: all that decides which check-ins count and how many are enough, and the days of the week it was for
    /// (`TargetValues`).
    @Model final class TargetRecord {
        var amount: Double?
        var amountRule: String?
        /// No count reads it, since a check-in on any day counts, but a week can't be looked back on without it.
        var applicableDaysOfWeekBitmask: Int32?
        var checkInTypeRaw: String?
        /// The day it starts from, as `Day.stored` writes it, or nil for as far back as the app knows: the first record
        /// of a habit from before targets were kept. Read as `day`.
        var dayRaw: String?
        var frequencyPerWeek: Int32 = 1
        var lowestCounting: String?
        /// What the amounts are in. No count reads it, but 100 pages isn't the target that 100 minutes is.
        var unit: String?
        /// One way, as a check-in's is, so deleting a habit deletes its records first (`Habit.delete`).
        var habit: SchemaV9.Habit

        /// The habit's target as it stands, from `day` on.
        init(of habit: SchemaV9.Habit, from day: Day?) {
            self.amount = habit.amount
            self.amountRule = habit.amountRule
            self.applicableDaysOfWeekBitmask = habit.applicableDaysOfWeekBitmask
            self.checkInTypeRaw = habit.checkInTypeRaw
            self.dayRaw = day?.stored
            self.frequencyPerWeek = habit.frequencyPerWeek
            self.lowestCounting = habit.lowestCounting
            self.unit = habit.unit
            self.habit = habit
        }
    }
}

/// The version whose reminders all said a habit's why. A store is at it only until it opens in this build. Never change it.
enum SchemaV10: VersionedSchema {
    static let versionIdentifier = Schema.Version(10, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self, TargetRecord.self]
    }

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
        /// Why the habit matters, a line in the owner's words, or nil without one. Its page shows it, and its reminders say
        /// it.
        var why: String?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV10.Reminder.habit) var reminders: [SchemaV10.Reminder]? =
            []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV10.TimeWindow.habits)
        var timeWindows: [SchemaV10.TimeWindow]? = []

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
        var habit: SchemaV10.Habit

        init(
            day: Day, createdAt: Date = Date(), habit: SchemaV10.Habit, typeRaw: String?, valueRaw: String?,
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
        var habit: SchemaV10.Habit

        init(habit: SchemaV10.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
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
        var habits: [SchemaV10.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }

    /// A habit's target from a day on, until its next record: one for each change, so a past week can be held against
    /// the target it had. The values are the habit's own as they were, in columns of the same names, which say what
    /// they hold: all that decides which check-ins count and how many are enough, and the days of the week it was for
    /// (`TargetValues`).
    @Model final class TargetRecord {
        var amount: Double?
        var amountRule: String?
        /// No count reads it, since a check-in on any day counts, but a week can't be looked back on without it.
        var applicableDaysOfWeekBitmask: Int32?
        var checkInTypeRaw: String?
        /// The day it starts from, as `Day.stored` writes it, or nil for as far back as the app knows: the first record
        /// of a habit from before targets were kept. Read as `day`.
        var dayRaw: String?
        var frequencyPerWeek: Int32 = 1
        var lowestCounting: String?
        /// What the amounts are in. No count reads it, but 100 pages isn't the target that 100 minutes is.
        var unit: String?
        /// One way, as a check-in's is, so deleting a habit deletes its records first (`Habit.delete`).
        var habit: SchemaV10.Habit

        /// The habit's target as it stands, from `day` on.
        init(of habit: SchemaV10.Habit, from day: Day?) {
            self.amount = habit.amount
            self.amountRule = habit.amountRule
            self.applicableDaysOfWeekBitmask = habit.applicableDaysOfWeekBitmask
            self.checkInTypeRaw = habit.checkInTypeRaw
            self.dayRaw = day?.stored
            self.frequencyPerWeek = habit.frequencyPerWeek
            self.lowestCounting = habit.lowestCounting
            self.unit = habit.unit
            self.habit = habit
        }
    }
}

enum SchemaV11: VersionedSchema {
    static let versionIdentifier = Schema.Version(11, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self, TargetRecord.self]
    }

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
        /// Whether the habit's reminders say its why, which a locked iPhone can show. Off until it's turned on, and read
        /// through `ReminderWords.why(of:showsWhys:)`, which has more to say about it.
        var showsWhyInReminders: Bool = false
        /// Why the habit matters, in the owner's words, on as many lines as they like, or nil without one. Its page shows
        /// it.
        var why: String?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV11.Reminder.habit) var reminders: [SchemaV11.Reminder]? =
            []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV11.TimeWindow.habits)
        var timeWindows: [SchemaV11.TimeWindow]? = []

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
        var habit: SchemaV11.Habit

        init(
            day: Day, createdAt: Date = Date(), habit: SchemaV11.Habit, typeRaw: String?, valueRaw: String?,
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
        var habit: SchemaV11.Habit

        init(habit: SchemaV11.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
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
        var habits: [SchemaV11.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }

    /// A habit's target from a day on, until its next record: one for each change, so a past week can be held against
    /// the target it had. The values are the habit's own as they were, in columns of the same names, which say what
    /// they hold: all that decides which check-ins count and how many are enough, and the days of the week it was for
    /// (`TargetValues`).
    @Model final class TargetRecord {
        var amount: Double?
        var amountRule: String?
        /// No count reads it, since a check-in on any day counts, but a week can't be looked back on without it.
        var applicableDaysOfWeekBitmask: Int32?
        var checkInTypeRaw: String?
        /// The day it starts from, as `Day.stored` writes it, or nil for as far back as the app knows: the first record
        /// of a habit from before targets were kept. Read as `day`.
        var dayRaw: String?
        var frequencyPerWeek: Int32 = 1
        var lowestCounting: String?
        /// What the amounts are in. No count reads it, but 100 pages isn't the target that 100 minutes is.
        var unit: String?
        /// One way, as a check-in's is, so deleting a habit deletes its records first (`Habit.delete`).
        var habit: SchemaV11.Habit

        /// The habit's target as it stands, from `day` on.
        init(of habit: SchemaV11.Habit, from day: Day?) {
            self.amount = habit.amount
            self.amountRule = habit.amountRule
            self.applicableDaysOfWeekBitmask = habit.applicableDaysOfWeekBitmask
            self.checkInTypeRaw = habit.checkInTypeRaw
            self.dayRaw = day?.stored
            self.frequencyPerWeek = habit.frequencyPerWeek
            self.lowestCounting = habit.lowestCounting
            self.unit = habit.unit
            self.habit = habit
        }
    }
}

enum SchemaV12: VersionedSchema {
    static let versionIdentifier = Schema.Version(12, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Habit.self, CheckIn.self, Reminder.self, TimeWindow.self, TargetRecord.self]
    }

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
        /// The days Apple Health is done with, as `Day.stored` writes them, oldest first, or nil with none: the ones it met
        /// the rule on, so a check-in taken back doesn't come again, and the ones from before there was a rule. Only the
        /// last few are kept, since no day before them is read. Read as `healthDays`.
        var healthDaysRaw: [String]?
        /// When the habit checks itself in from Apple Health, as `HealthRule.stored` writes it, or nil when it doesn't.
        /// Kept when the habit's type changes to one that can't, in case it changes back. Read as `healthRule`.
        var healthRuleRaw: String?
        /// A number habit's quick amounts, which the day's options show as tiles: up to four, in their order, or nil
        /// with none.
        var quickAmounts: [Double]?
        /// What a number habit counts in, such as "pages", as typed, or nil without one.
        var unit: String?
        var uuid: UUID
        /// What earns each grade or mood, in the owner's words, by the value as a check-in stores it. Only values that
        /// have a line are in it. One column, so a grade habit and a mood habit need no columns of their own.
        var valueMeanings: [String: String]?
        /// The day the habit was set aside, as `Day.stored` writes it, or nil for one that's on the grid. Read as
        /// `setAsideDay`.
        var setAsideDayRaw: String?
        /// Whether the habit's reminders say its why, which a locked iPhone can show. Off until it's turned on, and read
        /// through `ReminderWords.why(of:showsWhys:)`, which has more to say about it.
        var showsWhyInReminders: Bool = false
        /// Why the habit matters, in the owner's words, on as many lines as they like, or nil without one. Its page shows
        /// it.
        var why: String?
        @Relationship(deleteRule: .cascade, inverse: \SchemaV12.Reminder.habit) var reminders: [SchemaV12.Reminder]? =
            []
        @Relationship(deleteRule: .nullify, inverse: \SchemaV12.TimeWindow.habits)
        var timeWindows: [SchemaV12.TimeWindow]? = []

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
        /// Where it came from, as `CheckIn.Source` stores it: "health" for one Apple Health's data made, or nil for the
        /// owner's own.
        var sourceRaw: String?
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
        /// One way: a habit doesn't list its check-ins, so deleting a habit deletes them first (`Habit.delete`).
        var habit: SchemaV12.Habit

        init(
            day: Day, createdAt: Date = Date(), habit: SchemaV12.Habit, typeRaw: String?, valueRaw: String?,
            uuid: UUID? = UUID(), sourceRaw: String? = nil
        ) {
            self.dayRaw = day.stored
            self.createdAt = createdAt
            self.habit = habit
            self.typeRaw = typeRaw
            self.valueRaw = valueRaw
            self.uuid = uuid
            self.sourceRaw = sourceRaw
        }
    }

    @Model final class Reminder {
        var createdAt: Date
        var frequencyDaysRaw: Int32? = 0
        var hour: Int32 = 0
        var isEnabled: Bool = true
        var minute: Int32 = 0
        var uuid: UUID?
        var habit: SchemaV12.Habit

        init(habit: SchemaV12.Habit, createdAt: Date = Date(), uuid: UUID? = UUID()) {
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
        var habits: [SchemaV12.Habit]? = []

        init(name: String, emoji: String, uuid: UUID? = UUID()) {
            self.name = name
            self.emoji = emoji
            self.uuid = uuid
        }
    }

    /// A habit's target from a day on, until its next record: one for each change, so a past week can be held against
    /// the target it had. The values are the habit's own as they were, in columns of the same names, which say what
    /// they hold: all that decides which check-ins count and how many are enough, and the days of the week it was for
    /// (`TargetValues`).
    @Model final class TargetRecord {
        var amount: Double?
        var amountRule: String?
        /// No count reads it, since a check-in on any day counts, but a week can't be looked back on without it.
        var applicableDaysOfWeekBitmask: Int32?
        var checkInTypeRaw: String?
        /// The day it starts from, as `Day.stored` writes it, or nil for as far back as the app knows: the first record
        /// of a habit from before targets were kept. Read as `day`.
        var dayRaw: String?
        var frequencyPerWeek: Int32 = 1
        var lowestCounting: String?
        /// What the amounts are in. No count reads it, but 100 pages isn't the target that 100 minutes is.
        var unit: String?
        /// One way, as a check-in's is, so deleting a habit deletes its records first (`Habit.delete`).
        var habit: SchemaV12.Habit

        /// The habit's target as it stands, from `day` on.
        init(of habit: SchemaV12.Habit, from day: Day?) {
            self.amount = habit.amount
            self.amountRule = habit.amountRule
            self.applicableDaysOfWeekBitmask = habit.applicableDaysOfWeekBitmask
            self.checkInTypeRaw = habit.checkInTypeRaw
            self.dayRaw = day?.stored
            self.frequencyPerWeek = habit.frequencyPerWeek
            self.lowestCounting = habit.lowestCounting
            self.unit = habit.unit
            self.habit = habit
        }
    }
}

/// Version 7 to version 8, which gives a habit its picture, 8 to 9, which keeps its targets, 9 to 10, which only adds the
/// column for a habit's why, empty, 10 to 11, which only adds whether its reminders say it, off, and 11 to 12, which only
/// adds the columns for a habit set aside and for check-ins from Apple Health, empty. The next version is added here, with
/// its stage from 12.
enum HabitPandaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV7.self, SchemaV8.self, SchemaV9.self, SchemaV10.self, SchemaV11.self, SchemaV12.self]
    }
    static var stages: [MigrationStage] {
        [
            .custom(
                fromVersion: SchemaV7.self, toVersion: SchemaV8.self, willMigrate: nil,
                didMigrate: { context in try liftPictures(context: context) }),
            .custom(
                fromVersion: SchemaV8.self, toVersion: SchemaV9.self, willMigrate: nil,
                didMigrate: { context in try startTargetHistories(context: context) }),
            .lightweight(fromVersion: SchemaV9.self, toVersion: SchemaV10.self),
            .lightweight(fromVersion: SchemaV10.self, toVersion: SchemaV11.self),
            .lightweight(fromVersion: SchemaV11.self, toVersion: SchemaV12.self),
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

    /// Before targets were kept, a habit held only its latest: that becomes its first record, for as far back as the app
    /// knows. Saves once.
    nonisolated static func startTargetHistories(context: ModelContext) throws {
        for habit in try context.fetch(FetchDescriptor<SchemaV9.Habit>()) {
            context.insert(SchemaV9.TargetRecord(of: habit, from: nil))
        }
        try context.save()
    }
}

typealias Habit = SchemaV12.Habit
typealias CheckIn = SchemaV12.CheckIn
typealias Reminder = SchemaV12.Reminder
typealias TimeWindow = SchemaV12.TimeWindow
typealias TargetRecord = SchemaV12.TargetRecord

extension ModelContainer {
    /// Where the store has always been: the Core Data container was named HabitPandaSwiftUI. SwiftData's default
    /// would be `default.store`, which would start the phone empty.
    static let storeURL = URL.applicationSupportDirectory.appending(path: "HabitPandaSwiftUI.sqlite")

    /// The one place the store opens. Autosave is off: each user action saves once, at its end
    /// (`ModelContext.saveAction`). `url` is for tests that open a store file; `isInMemory` for tests and previews.
    static func habitPanda(isInMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV12.self)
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
