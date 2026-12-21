import Foundation
import SwiftData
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

    /// The same day, as the store keeps it.
    func on(_ offset: Int) -> Day {
        Day(day(offset), calendar: calendar)
    }

    /// The earliest check-in in the store, for comparing with what the habit stores.
    func earliestCheckIn(of habit: Habit) throws -> Day? {
        try store.checkIns(of: habit).first?.day
    }

    @Test func checkingInEarlierMovesTheDayAndLaterDoesNot() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        try store.save()

        try habit.addCheckIn(on: on(-1), context: store.context)
        #expect(habit.firstCheckInDay == on(-1))

        try habit.addCheckIn(on: on(1), context: store.context)
        #expect(habit.firstCheckInDay == on(-1))
        #expect(try habit.firstCheckInDay == earliestCheckIn(of: habit))
    }

    @Test func aDayOffCountsAsACheckIn() throws {
        let habit = store.makeHabit()
        try store.save()
        #expect(habit.firstCheckInDay == nil)

        try habit.addDayOffCheckIn(on: on(0), context: store.context)
        #expect(habit.firstCheckInDay == on(0))

        // Checking in that day removes the day off, and the habit still starts that day.
        try habit.addCheckIn(on: on(0), context: store.context)
        #expect(habit.firstCheckInDay == on(0))
        #expect(try habit.firstCheckInDay == earliestCheckIn(of: habit))
    }

    @Test func deletingThroughADayMovesTheDayToTheNextCheckIn() throws {
        let habit = store.makeHabit()
        for offset in [-2, 0, 1, 3] {
            store.makeCheckIn(for: habit, on: day(offset), type: .success, value: nil)
        }
        try store.save()

        try habit.removeCheckIns(through: on(-3), context: store.context)
        #expect(habit.firstCheckInDay == on(-2))

        try habit.removeCheckIns(through: on(0), context: store.context)
        #expect(habit.firstCheckInDay == on(1))
        #expect(try habit.firstCheckInDay == earliestCheckIn(of: habit))

        try habit.removeCheckIns(context: store.context)
        #expect(habit.firstCheckInDay == nil)
    }

    @Test func deletingTheEarliestCheckInMovesTheDay() throws {
        let habit = store.makeHabit()
        let first = store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        let sameDay = store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        let later = store.makeCheckIn(for: habit, on: day(2), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(5), type: .success, value: nil)
        try store.save()

        try habit.deleteCheckIns([first], context: store.context)
        #expect(habit.firstCheckInDay == on(0))

        try habit.deleteCheckIns([sameDay, later], context: store.context)
        #expect(habit.firstCheckInDay == on(5))
        #expect(try habit.firstCheckInDay == earliestCheckIn(of: habit))
    }

    @Test func deletingTheLastCheckInClearsTheDay() throws {
        let habit = store.makeHabit()
        let only = store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        try store.save()

        let saves = try store.saveCount {
            try habit.deleteCheckIns([only], context: store.context)
        }

        #expect(saves == 1)
        #expect(habit.firstCheckInDay == nil)
    }

    /// A store from before the day was stored has none; launch fills them in from the check-ins.
    @Test func launchFillsInMissingDaysOnly() throws {
        let missing = store.makeHabit(name: "Missing")
        store.makeCheckIn(for: missing, on: day(3), type: .success, value: nil)
        store.makeCheckIn(for: missing, on: day(1), type: .dayOff, value: nil)
        missing.firstCheckInDay = nil
        let stored = store.makeHabit(name: "Stored")
        store.makeCheckIn(for: stored, on: day(2), type: .success, value: nil)
        let never = store.makeHabit(name: "Never checked in")
        try store.save()

        try Habit.fillMissingFirstCheckInDays(context: store.context)

        #expect(!store.context.hasChanges)
        #expect(missing.firstCheckInDay == on(1))
        #expect(stored.firstCheckInDay == on(2))
        #expect(never.firstCheckInDay == nil)
    }
}
