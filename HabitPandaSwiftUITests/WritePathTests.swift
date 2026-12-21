import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// One user action changes its rows and saves once, and a failed save leaves nothing behind (the SwiftData port
/// design's rule 7).
@Suite struct WritePathTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let day = Calendar.newYork.day(2026, 3, 10)

    struct Row: Equatable {
        let day: Day
        let type: String?

        init(day: Day, type: String?) {
            self.day = day
            self.type = type
        }

        /// On the day `date` falls on in New York.
        init(day date: Date, type: String?) {
            self.init(day: Day(date, calendar: .newYork), type: type)
        }
    }

    /// The habit's check-ins as the store holds them, by day.
    func rows(of habit: Habit) throws -> [Row] {
        try store.checkIns(of: habit, sortBy: [SortDescriptor(\.dayRaw), SortDescriptor(\.typeRaw)])
            .map { Row(day: $0.day, type: $0.typeRaw) }
    }

    /// The day `date` falls on, as the store keeps it.
    func on(_ date: Date) -> Day {
        Day(date, calendar: calendar)
    }

    func morning(of day: Date) -> Date {
        calendar.date(byAdding: .hour, value: 9, to: day)!
    }

    @Test func checkingInEndsThatDaysDayOffInTheSameSave() throws {
        let habit = store.makeHabit()
        let yesterday = calendar.adding(days: -1, to: day)
        store.makeCheckIn(for: habit, on: day, type: .dayOff, value: nil)
        store.makeCheckIn(for: habit, on: yesterday, type: .dayOff, value: nil)
        try store.save()

        let saves = try store.saveCount {
            try habit.addCheckIn(on: on(day), context: store.context)
        }

        #expect(saves == 1)
        #expect(!store.context.hasChanges)
        #expect(try rows(of: habit) == [Row(day: yesterday, type: "dayOff"), Row(day: day, type: "success")])
    }

    @Test func checkingInEndsADayOffSavedAtAnotherHourThatDay() throws {
        let habit = store.makeHabit()
        // A day off from a store that kept a day's start, saved at another hour that day, as one could be.
        store.makeCheckIn(for: habit, on: calendar.date(byAdding: .hour, value: 1, to: day)!, type: .dayOff, value: nil)
        try store.save()

        try habit.addCheckIn(on: on(day), context: store.context)

        #expect(try rows(of: habit) == [Row(day: day, type: "success")])
    }

    @Test func snoozingAddsADayOffBesideThatDaysCheckIns() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day, type: .success, value: nil)
        try store.save()

        let saves = try store.saveCount {
            try habit.addDayOffCheckIn(on: on(day), context: store.context)
        }

        #expect(saves == 1)
        #expect(try rows(of: habit) == [Row(day: day, type: "dayOff"), Row(day: day, type: "success")])
    }

    @Test func undoingACheckInBringsBackTheDayOffItEnded() throws {
        let habit = store.makeHabit()
        let snoozed = store.makeCheckIn(for: habit, on: day, type: .dayOff, value: nil)
        snoozed.createdAt = morning(of: day)
        let uuid = snoozed.uuid
        try store.save()
        let added = try habit.addCheckIn(on: on(day), context: store.context)

        let saves = try store.saveCount { try habit.undo(added, context: store.context) }

        #expect(saves == 1)
        #expect(try rows(of: habit) == [Row(day: day, type: "dayOff")])
        let restored = try #require(try store.checkIns(of: habit).first)
        #expect(restored.createdAt == morning(of: day))
        #expect(restored.uuid == uuid)
        #expect(habit.firstCheckInDay == on(day))
    }

    @Test func undoingMovesTheFirstDateBack() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day, type: .success, value: nil)
        try store.save()
        let earlier = calendar.adding(days: -3, to: day)
        let added = try habit.addDayOffCheckIn(on: on(earlier), context: store.context)
        #expect(habit.firstCheckInDay == on(earlier))

        try habit.undo(added, context: store.context)

        #expect(habit.firstCheckInDay == on(day))
        #expect(try rows(of: habit) == [Row(day: day, type: "success")])
    }

    // MARK: - Undo after a delete

    @Test func restoringBringsDeletedCheckInsBackAsTheyWere() throws {
        let habit = store.makeHabit()
        let earliest = calendar.adding(days: -2, to: day)
        let missed = store.makeCheckIn(for: habit, on: earliest, type: .successOrFailure, value: "❌")
        missed.createdAt = morning(of: day)
        let graded = store.makeCheckIn(for: habit, on: day, type: .letterGrade, value: "B")
        store.makeCheckIn(for: habit, on: calendar.adding(days: -1, to: day), type: .success, value: nil)
        try store.save()
        let before = try store.checkIns(of: habit).map { [$0.uuid?.uuidString, $0.typeRaw, $0.valueRaw] }
        let createdAt = [missed.createdAt, graded.createdAt]

        let deleted = try habit.deleteCheckIns([missed, graded], context: store.context)
        #expect(habit.firstCheckInDay == on(calendar.adding(days: -1, to: day)))
        let saves = try store.saveCount { try habit.restore(deleted, context: store.context) }

        #expect(saves == 1)
        let after = try store.checkIns(of: habit)
        #expect(after.map { [$0.uuid?.uuidString, $0.typeRaw, $0.valueRaw] } == before)
        #expect(Set(after.map(\.createdAt)).isSuperset(of: createdAt))
        #expect(habit.firstCheckInDay == on(earliest))
    }

    @Test func restoringCheckInsOfADeletedHabitDoesNothing() throws {
        let habit = store.makeHabit()
        let checkIn = store.makeCheckIn(for: habit, on: day, type: .success, value: nil)
        try store.save()
        let deleted = try habit.deleteCheckIns([checkIn], context: store.context)
        try Habit.delete(habit, context: store.context)

        let saves = try store.saveCount { try habit.restore(deleted, context: store.context) }

        #expect(saves == 0)
        #expect(try store.checkIns().isEmpty)
    }

    @Test func restoringAReminderBringsItBackWithItsUUID() throws {
        let habit = store.makeHabit()
        let reminder = Reminder(habit: habit)
        reminder.hour = 7
        reminder.minute = 45
        reminder.frequencyDays = [1, 3, 5]
        store.context.insert(reminder)
        try store.save()
        let uuid = reminder.uuid

        let removed = try Reminder.delete(reminder, context: store.context)
        #expect(try Reminder.getAll(context: store.context).isEmpty)
        let saves = try store.saveCount { try Reminder.restore(removed, context: store.context) }

        #expect(saves == 1)
        let restored = try #require(try Reminder.getAll(context: store.context).first)
        #expect(restored.uuid == uuid)
        #expect([restored.hour, restored.minute] == [7, 45])
        #expect(restored.frequencyDays == [1, 3, 5])
        #expect(restored.habit == habit)
    }

    @Test func restoringAReminderOfADeletedHabitDoesNothing() throws {
        let habit = store.makeHabit()
        let reminder = Reminder(habit: habit)
        store.context.insert(reminder)
        try store.save()
        let removed = try Reminder.delete(reminder, context: store.context)
        try Habit.delete(habit, context: store.context)

        let saves = try store.saveCount { try Reminder.restore(removed, context: store.context) }

        #expect(saves == 0)
        #expect(try Reminder.getAll(context: store.context).isEmpty)
    }

    /// The toast can outlive its check-in, or the whole habit, when either is deleted on the details screen.
    @Test(arguments: [true, false]) func undoingWhatIsGoneDoesNothing(habitToo: Bool) throws {
        let habit = store.makeHabit()
        try store.save()
        let added = try habit.addCheckIn(on: on(day), context: store.context)
        if habitToo {
            try Habit.delete(habit, context: store.context)
        } else {
            try habit.removeCheckIns(context: store.context)
        }

        let saves = try store.saveCount { try habit.undo(added, context: store.context) }

        #expect(saves == 0)
        #expect(try store.checkIns().isEmpty)
    }

    @Test func deletingCheckInsThroughADayKeepsLaterOnesAndOtherHabits() throws {
        let habit = store.makeHabit(name: "A")
        let other = store.makeHabit(name: "B")
        for offset in [-2, -1, 0, 1] {
            store.makeCheckIn(for: habit, on: calendar.adding(days: offset, to: day), type: .success, value: nil)
        }
        store.makeCheckIn(for: other, on: calendar.adding(days: -1, to: day), type: .success, value: nil)
        try store.save()

        let saves = try store.saveCount {
            try habit.removeCheckIns(through: on(day), context: store.context)
        }

        #expect(saves == 1)
        #expect(try rows(of: habit) == [Row(day: calendar.adding(days: 1, to: day), type: "success")])
        #expect(try rows(of: other).count == 1)
    }

    @Test func deletingAHabitClosesTheGapInTheOrder() throws {
        let habits = ["A", "B", "C"].map { store.makeHabit(name: $0) }
        for (order, habit) in habits.enumerated() {
            habit.order = Int32(order)
        }
        store.makeCheckIn(for: habits[1], on: day, type: .success, value: nil)
        try store.save()

        let saves = try store.saveCount {
            try Habit.delete(habits[1], context: store.context)
        }

        #expect(saves == 1)
        let remaining = try Habit.getAll(context: store.context)
        #expect(remaining.map(\.name) == ["A", "C"])
        #expect(remaining.map(\.order) == [0, 1])
        #expect(try store.checkIns().isEmpty)
    }

    @Test func deletingAHabitTakesItsRemindersAndLeavesItsTimeWindows() throws {
        let doomed = store.makeHabit(name: "Doomed")
        let kept = store.makeHabit(name: "Kept")
        let shared = store.makeTimeWindow(name: "Morning", order: 0)
        let own = store.makeTimeWindow(name: "Evening", order: 1)
        doomed.timeWindows = [shared, own]
        kept.timeWindows = [shared]
        for habit in [doomed, doomed, kept] {
            store.context.insert(Reminder(habit: habit))
        }
        store.makeCheckIn(for: doomed, on: day, type: .success, value: nil)
        store.makeCheckIn(for: kept, on: day, type: .success, value: nil)
        try store.save()

        try Habit.delete(doomed, context: store.context)

        #expect(try Reminder.getAll(context: store.context).map(\.habit.name) == ["Kept"])
        #expect(try TimeWindow.getAll(context: store.context).map(\.name) == ["Morning", "Evening"])
        #expect(shared.habits?.map(\.name) == ["Kept"])
        #expect(own.habits?.isEmpty ?? true)
        #expect(kept.orderedTimeWindows.map(\.name) == ["Morning"])
        #expect(try store.checkIns().map(\.habit.name) == ["Kept"])
    }

    /// A new check-in whose habit is deleted in the same save would point at nothing, so the whole save fails.
    @Test func aFailedSaveLeavesNothingBehind() throws {
        let habit = store.makeHabit()
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        habit.name = "Renamed"
        store.makeCheckIn(for: doomed, on: day, type: .success, value: nil)
        store.context.delete(doomed)

        #expect(throws: (any Error).self) {
            try store.context.saveAction()
        }

        #expect(!store.context.hasChanges)
        #expect(habit.name == "Habit")
        #expect(try Habit.getAll(context: store.context).map(\.name).sorted() == ["Doomed", "Habit"])
        #expect(try store.checkIns().isEmpty)
    }

    /// Makes the next save fail as above, so an action's own changes have to be rolled back with it.
    func makeTheNextSaveFail() throws {
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        store.makeCheckIn(for: doomed, on: day, type: .success, value: nil)
        store.context.delete(doomed)
    }

    @Test(arguments: [true, false]) func aFailedBulkDeleteKeepsTheCheckIns(throughADay: Bool) throws {
        let habit = store.makeHabit()
        let days = [-2, -1, 0].map { calendar.adding(days: $0, to: day) }
        for day in days {
            store.makeCheckIn(for: habit, on: day, type: .success, value: nil)
        }
        try makeTheNextSaveFail()
        let history = try CheckIn.history(of: habit, context: store.context)

        #expect(throws: (any Error).self) {
            try habit.removeCheckIns(through: throughADay ? on(days[1]) : nil, context: store.context)
        }

        #expect(!store.context.hasChanges)
        #expect(habit.firstCheckInDay == on(days[0]))
        try #require(try rows(of: habit).map(\.day) == days.map(on))
        // Nothing saved, so All Check-Ins keeps the history it has. Reading a row whose check-in is gone crashes.
        #expect(history.checkIns.map(\.day) == days.reversed().map(on))
    }

    @Test func aFailedHabitDeleteKeepsTheHabitAndItsCheckIns() throws {
        let habits = ["A", "B", "C"].map { store.makeHabit(name: $0) }
        for (order, habit) in habits.enumerated() {
            habit.order = Int32(order)
        }
        store.makeCheckIn(for: habits[0], on: day, type: .success, value: nil)
        store.context.insert(Reminder(habit: habits[0]))
        try makeTheNextSaveFail()

        #expect(throws: (any Error).self) {
            try Habit.delete(habits[0], context: store.context)
        }

        #expect(!store.context.hasChanges)
        #expect(try rows(of: habits[0]) == [Row(day: day, type: "success")])
        #expect(habits.map(\.order) == [0, 1, 2])
        #expect(Set(try Habit.getAll(context: store.context).map(\.name)) == ["A", "B", "C", "Doomed"])
        #expect(try Reminder.getAll(context: store.context).map(\.habit.name) == ["A"])
    }

    /// The store records history, as the rollback build expects: a Core Data build opens a store holding history
    /// read-only unless it tracks history too, as the last one does.
    @Test func theStoreRecordsHistory() throws {
        store.makeHabit()
        try store.save()

        #expect(!(try store.context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>())).isEmpty)
    }
}
