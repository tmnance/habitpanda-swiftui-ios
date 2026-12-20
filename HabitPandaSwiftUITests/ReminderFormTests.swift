import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// What the reminder form starts with, and what it saves.
@Suite struct ReminderFormTests {
    let store = TestStore()
    let noon = TimeOfDay(hour: 12, minute: 0)

    @Test func aNewReminderHasItsHabitsDaysSoItCanBeSavedAtOnce() throws {
        let habit = store.makeHabit(activeDays: [1, 3, 5])
        try store.save()
        let form = ReminderForm(addingTo: habit, at: noon)
        #expect(form.title == "Add Reminder")
        #expect(form.daysWords == "Mon, Wed, Fri")
        #expect(form.missing == nil)
        #expect(!form.isChanged)

        let saves = try store.saveCount { try form.save(context: store.context) }

        #expect(saves == 1)
        let reminder = try #require(try Reminder.getAll(context: store.context).first)
        #expect(reminder.habit == habit)
        #expect(reminder.hour == 12)
        #expect(reminder.minute == 0)
        #expect(reminder.frequencyDays == [1, 3, 5])
        #expect(reminder.uuid != nil)
    }

    @Test func itNeedsADay() {
        var form = ReminderForm(addingTo: store.makeHabit(), at: noon)
        form.values.days = []
        #expect(form.missing == "Needs a day")
        #expect(form.daysWords == "None")
    }

    @Test func editingKeepsTheReminderAndItsUUID() throws {
        let reminder = Reminder(habit: store.makeHabit())
        reminder.hour = 21
        // From before the wheel had steps of 5 minutes: it stays until the wheel turns.
        reminder.minute = 32
        reminder.frequencyDays = [0, 6]
        store.context.insert(reminder)
        try store.save()
        let uuid = reminder.uuid

        var form = ReminderForm(editing: reminder)
        #expect(form.title == "Edit Reminder")
        #expect(form.values.time == TimeOfDay(hour: 21, minute: 32))
        #expect(form.daysWords == "Weekends")
        #expect(!form.isChanged)

        form.values.time = TimeOfDay(hour: 7, minute: 5)
        form.values.days = DayOfWeek.WeekSubset.weekdays.days
        #expect(form.isChanged)
        #expect(reminder.hour == 21)

        try form.save(context: store.context)

        let saved = try Reminder.getAll(context: store.context)
        #expect(saved.map(\.uuid) == [uuid])
        #expect(saved.map(\.hour) == [7])
        #expect(saved.map(\.minute) == [5])
        #expect(saved.map(\.frequencyDays) == [[1, 2, 3, 4, 5]])
    }
}
