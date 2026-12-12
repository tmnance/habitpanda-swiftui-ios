import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// The Check-ins tab's list, and its bulk delete: what the date sheet counts is what `Habit.removeCheckIns` deletes,
/// by calendar day.
@Suite struct CheckInsTabTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let day = Calendar.newYork.day(2026, 3, 10)

    func at(_ hour: Int, on day: Date) -> Date {
        calendar.date(byAdding: .hour, value: hour, to: day)!
    }

    /// The habit's check-ins, as the tab's batched fetch lists them; it leaves out unsaved changes, so save first.
    func listed(_ habit: Habit) throws -> [CheckIn] {
        try store.save()
        let list = try CheckIn.forCheckInsTab(habit: habit, context: store.context)
        // The list tells its rows apart by these IDs, so they must be the check-ins', in order.
        #expect(list.ids == list.checkIns.map(\.persistentModelID))
        return Array(list.checkIns)
    }

    @Test func countsGoByCalendarDay() throws {
        let habit = store.makeHabit()
        let dayBefore = calendar.adding(days: -1, to: day)
        // Saved at another hour, as when checking in from another time zone: still on its day.
        for date in [at(1, on: dayBefore), day, at(1, on: day), calendar.adding(days: 1, to: day)] {
            store.makeCheckIn(for: habit, on: date, type: .success, value: nil)
        }

        store.makeCheckIn(for: store.makeHabit(name: "Other"), on: day, type: .success, value: nil)
        try store.save()

        let days = try CheckIn.days(of: habit, context: store.context)

        #expect(days.count(onDay: day, calendar: calendar) == 2)
        #expect(days.count(onDay: at(15, on: day), calendar: calendar) == 2)
        #expect(days.count(throughDay: dayBefore, calendar: calendar) == 1)
        #expect(days.count(throughDay: day, calendar: calendar) == 3)
    }

    @Test func countsHoldAcrossDaylightSaving() throws {
        let habit = store.makeHabit()
        let springForward = calendar.day(2026, 3, 8)  // 23 hours long in New York
        store.makeCheckIn(for: habit, on: at(22, on: springForward), type: .success, value: nil)

        try store.save()

        let days = try CheckIn.days(of: habit, context: store.context)

        #expect(days.count(onDay: springForward, calendar: calendar) == 1)
        #expect(days.count(onDay: calendar.adding(days: 1, to: springForward), calendar: calendar) == 0)
    }

    @Test func deletingThroughADayDeletesWhatTheTabCounted() throws {
        let habit = store.makeHabit()
        let later = store.makeCheckIn(for: habit, on: calendar.adding(days: 1, to: day), type: .success, value: nil)
        for date in [calendar.adding(days: -1, to: day), day, at(1, on: day)] {
            store.makeCheckIn(for: habit, on: date, type: .success, value: nil)
        }
        try store.save()
        let counted = try CheckIn.days(of: habit, context: store.context).count(throughDay: day, calendar: calendar)

        let deleted = try habit.removeCheckIns(throughDate: day, calendar: calendar, context: store.context)

        #expect(counted == 3)
        #expect(deleted == 3)
        #expect(try listed(habit) == [later])
        #expect(habit.firstCheckInDate == calendar.adding(days: 1, to: day))
    }
}
