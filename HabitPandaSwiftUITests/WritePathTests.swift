import CoreData
import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// One user action changes its rows and saves once, and a failed save leaves nothing behind (the SwiftData port
/// design's rule 7).
@Suite struct WritePathTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let day = Calendar.newYork.day(2026, 3, 10)

    struct Row: Equatable {
        let day: Date
        let type: String?
    }

    /// The habit's check-ins as the store holds them, by day.
    func rows(of habit: Habit) -> [Row] {
        CheckIn.getAll(
            sortedBy: [("checkInDate", .asc), ("typeRaw", .asc)],
            forHabitUUIDs: [habit.uuid!],
            context: store.context
        )
        .map { Row(day: $0.checkInDate!, type: $0.typeRaw) }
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
            try habit.addCheckIn(forDate: morning(of: day), calendar: calendar, context: store.context)
        }

        #expect(saves == 1)
        #expect(!store.context.hasChanges)
        #expect(rows(of: habit) == [Row(day: yesterday, type: "dayOff"), Row(day: day, type: "success")])
    }

    @Test func checkingInEndsADayOffSavedAtAnotherHourThatDay() throws {
        let habit = store.makeHabit()
        // A day off saved while in another time zone starts at that zone's midnight.
        store.makeCheckIn(for: habit, on: calendar.date(byAdding: .hour, value: 1, to: day)!, type: .dayOff, value: nil)
        try store.save()

        try habit.addCheckIn(forDate: morning(of: day), calendar: calendar, context: store.context)

        #expect(rows(of: habit) == [Row(day: day, type: "success")])
    }

    @Test func snoozingAddsADayOffBesideThatDaysCheckIns() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day, type: .success, value: nil)
        try store.save()

        let saves = try store.saveCount {
            try habit.addDayOffCheckIn(forDate: morning(of: day), calendar: calendar, context: store.context)
        }

        #expect(saves == 1)
        #expect(rows(of: habit) == [Row(day: day, type: "dayOff"), Row(day: day, type: "success")])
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
            try habit.removeCheckIns(throughDate: morning(of: day), calendar: calendar, context: store.context)
        }

        #expect(saves == 1)
        #expect(rows(of: habit) == [Row(day: calendar.adding(days: 1, to: day), type: "success")])
        #expect(rows(of: other).count == 1)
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
        let remaining = Habit.getAll(sortedBy: [("order", .asc)], context: store.context)
        #expect(remaining.map(\.name) == ["A", "C"])
        #expect(remaining.map(\.order) == [0, 1])
        #expect(CheckIn.getAll(context: store.context).isEmpty)
    }

    /// A check-in with no habit and no dates fails validation, so the whole save fails.
    @Test func aFailedSaveLeavesNothingBehind() throws {
        let habit = store.makeHabit()
        try store.save()
        habit.name = "Renamed"
        _ = CheckIn(context: store.context)

        #expect(throws: (any Error).self) {
            try PersistenceController.save(context: store.context)
        }

        #expect(!store.context.hasChanges)
        #expect(habit.name == "Habit")
        #expect(CheckIn.getAll(context: store.context).isEmpty)
    }

    /// History tracking stays on: once a store holds history, a build without it opens the store read-only.
    @Test func theStoreRecordsHistory() throws {
        store.makeHabit()
        try store.save()

        let result = try store.context.execute(NSPersistentHistoryChangeRequest.fetchHistory(after: .distantPast))
        let transactions = (result as? NSPersistentHistoryResult)?.result as? [NSPersistentHistoryTransaction] ?? []

        #expect(!transactions.isEmpty)
    }
}
