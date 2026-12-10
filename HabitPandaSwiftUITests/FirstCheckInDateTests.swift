import CoreData
import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// A habit stores the day of its earliest check-in, of any type, so the grid knows where the habit starts without a
/// query. Every write that adds or deletes check-ins keeps it right.
@Suite struct FirstCheckInDateTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let day = Calendar.newYork.day(2026, 3, 10)

    func day(_ offset: Int) -> Date {
        calendar.adding(days: offset, to: day)
    }

    func morning(of day: Date) -> Date {
        calendar.date(byAdding: .hour, value: 9, to: day)!
    }

    /// The earliest check-in in the store, for comparing with what the habit stores.
    func earliestCheckIn(of habit: Habit) -> Date? {
        CheckIn.getAll(forHabitUUIDs: [habit.uuid!], withLimit: 1, context: store.context).first?.checkInDate
    }

    @Test func checkingInEarlierMovesTheDateAndLaterDoesNot() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        try store.save()

        try habit.addCheckIn(forDate: morning(of: day(-1)), calendar: calendar, context: store.context)
        #expect(habit.firstCheckInDate == day(-1))

        try habit.addCheckIn(forDate: morning(of: day(1)), calendar: calendar, context: store.context)
        #expect(habit.firstCheckInDate == day(-1))
        #expect(habit.firstCheckInDate == earliestCheckIn(of: habit))
    }

    @Test func aDayOffCountsAsACheckIn() throws {
        let habit = store.makeHabit()
        try store.save()
        #expect(habit.firstCheckInDate == nil)

        try habit.addDayOffCheckIn(forDate: morning(of: day(0)), calendar: calendar, context: store.context)
        #expect(habit.firstCheckInDate == day(0))

        // Checking in that day removes the day off, and the habit still starts that day.
        try habit.addCheckIn(forDate: morning(of: day(0)), calendar: calendar, context: store.context)
        #expect(habit.firstCheckInDate == day(0))
        #expect(habit.firstCheckInDate == earliestCheckIn(of: habit))
    }

    @Test func deletingThroughADayMovesTheDateToTheNextCheckIn() throws {
        let habit = store.makeHabit()
        for offset in [-2, 0, 1, 3] {
            store.makeCheckIn(for: habit, on: day(offset), type: .success, value: nil)
        }
        try store.save()

        try habit.removeCheckIns(throughDate: morning(of: day(-3)), calendar: calendar, context: store.context)
        #expect(habit.firstCheckInDate == day(-2))

        try habit.removeCheckIns(throughDate: morning(of: day(0)), calendar: calendar, context: store.context)
        #expect(habit.firstCheckInDate == day(1))
        #expect(habit.firstCheckInDate == earliestCheckIn(of: habit))

        try habit.removeCheckIns(context: store.context)
        #expect(habit.firstCheckInDate == nil)
    }

    @Test func deletingTheEarliestCheckInMovesTheDate() throws {
        let habit = store.makeHabit()
        let first = store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        let sameDay = store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        let later = store.makeCheckIn(for: habit, on: day(2), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(5), type: .success, value: nil)
        try store.save()

        try habit.deleteCheckIns([first], context: store.context)
        #expect(habit.firstCheckInDate == day(0))

        try habit.deleteCheckIns([sameDay, later], context: store.context)
        #expect(habit.firstCheckInDate == day(5))
        #expect(habit.firstCheckInDate == earliestCheckIn(of: habit))
    }

    @Test func deletingTheLastCheckInClearsTheDate() throws {
        let habit = store.makeHabit()
        let only = store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        try store.save()

        let saves = try store.saveCount {
            try habit.deleteCheckIns([only], context: store.context)
        }

        #expect(saves == 1)
        #expect(habit.firstCheckInDate == nil)
    }

    /// A store from before the date was stored has none; launch fills them in from the check-ins.
    @Test func launchFillsInMissingDatesOnly() throws {
        let missing = store.makeHabit(name: "Missing")
        store.makeCheckIn(for: missing, on: day(3), type: .success, value: nil)
        store.makeCheckIn(for: missing, on: day(1), type: .dayOff, value: nil)
        missing.firstCheckInDate = nil
        let stored = store.makeHabit(name: "Stored")
        store.makeCheckIn(for: stored, on: day(2), type: .success, value: nil)
        let never = store.makeHabit(name: "Never checked in")
        try store.save()

        try Habit.fillMissingFirstCheckInDates(context: store.context)

        #expect(!store.context.hasChanges)
        #expect(missing.firstCheckInDate == day(1))
        #expect(stored.firstCheckInDate == day(2))
        #expect(never.firstCheckInDate == nil)
    }
}
