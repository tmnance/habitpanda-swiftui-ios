import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A day is the same day wherever the phone is: what was recorded at home reads the same on a trip, and what was
/// recorded on a trip reads the same at home. Today is still where the phone is.
@Suite struct DaysOnATripTests {
    let store = TestStore()
    let home = Calendar.newYork

    /// West of home a day starts later, so a day stored as the start of home's day once read as the day before.
    nonisolated static let away = [
        "America/Los_Angeles", "Pacific/Honolulu", "Europe/London", "Asia/Tokyo", "Pacific/Kiritimati",
    ]

    static func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    /// The grid from March 9 through 11 in `calendar`, with March 10 in the middle.
    func report(of habit: Habit, in calendar: Calendar) -> GridReport.Row {
        let grid = HabitGridModel(calendar: calendar, refreshReminders: {})
        let days = GridDay.days(from: calendar.day(2026, 3, 9), through: calendar.day(2026, 3, 11), calendar: calendar)
        grid.load(habits: [habit], days: days, context: store.context)
        return grid.report.row(for: habit)
    }

    @Test(arguments: away) func aDayRecordedAtHomeIsTheSameDayAway(_ zone: String) throws {
        let habit = store.makeHabit()
        try habit.addCheckIn(on: Day(home.day(2026, 3, 10), calendar: home), context: store.context)
        try habit.setPriority(true, on: Day(home.day(2026, 3, 10), calendar: home), context: store.context)

        let away = Self.calendar(zone)
        let row = report(of: habit, in: away)
        #expect(row.cell(1) == .done(1))
        #expect(row.cell(0) != .done(1) && row.cell(2) != .done(1))
        #expect(row.priority(1) != nil)
        #expect(habit.isPriority(on: Day(away.day(2026, 3, 10), calendar: away)))
        #expect(!habit.isPriority(on: Day(away.day(2026, 3, 9), calendar: away)))
    }

    @Test(arguments: away) func aDayRecordedAwayIsTheSameDayAtHome(_ zone: String) throws {
        let habit = store.makeHabit()
        let away = Self.calendar(zone)
        try habit.addCheckIn(on: Day(away.day(2026, 3, 10), calendar: away), context: store.context)
        try habit.setPriority(true, on: Day(away.day(2026, 3, 10), calendar: away), context: store.context)

        let row = report(of: habit, in: home)
        #expect(row.cell(1) == .done(1))
        #expect(row.priority(1) != nil)
        #expect(habit.isPriority(on: Day(home.day(2026, 3, 10), calendar: home)))
    }

    /// A grade holds one answer a day, so a new one away replaces the one recorded at home that day.
    @Test(arguments: away) func aGradeRecordedAwayReplacesThatDaysGradeFromHome(_ zone: String) throws {
        let habit = store.makeHabit()
        habit.checkInTypeRaw = CheckInType.letterGrade.rawValue
        try habit.addCheckIn(on: Day(home.day(2026, 3, 10), calendar: home), value: "B", context: store.context)

        let away = Self.calendar(zone)
        try habit.addCheckIn(on: Day(away.day(2026, 3, 10), calendar: away), value: "A", context: store.context)

        #expect(try store.checkIns(of: habit).map(\.value) == ["A"])
        #expect(report(of: habit, in: home).cell(1) == .grade("A"))
    }
}
