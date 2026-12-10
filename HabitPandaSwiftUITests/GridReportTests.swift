import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What the All Habits grid draws for each habit and shown day, built from rows already loaded.
@Suite struct GridReportTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Sunday, so shown day 0 is a Sunday and day 6 a Saturday.
    let start = Calendar.newYork.day(2026, 3, 1)

    func day(_ offset: Int, from start: Date? = nil) -> Date {
        calendar.adding(days: offset, to: start ?? self.start)
    }

    func report(_ habits: [Habit], days: Int = 7, from start: Date? = nil) -> GridReport {
        let start = start ?? self.start
        // The grid's fetch: from the first shown day on, newest first.
        let checkIns = CheckIn.getAll(sortedBy: [("checkInDate", .desc)], fromStartDate: start, context: store.context)
        return GridReport(habits: habits, checkIns: checkIns, startDate: start, dayCount: days, calendar: calendar)
    }

    @Test func checkInsLandOnTheirDayByTypeAndValue() {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(3), type: .letterGrade, value: "B")
        store.makeCheckIn(for: habit, on: day(5), type: .successOrFailure, value: "❌")

        let row = report([habit]).row(for: habit)

        #expect(row.day(0).isEmpty)
        #expect(row.day(1) == [.success: [nil]])
        #expect(row.day(3) == [.letterGrade: ["B"]])
        #expect(row.day(5) == [.successOrFailure: ["❌"]])
    }

    @Test func stripesRunUntilTheFirstCheckIn() {
        let startsInside = store.makeHabit(name: "Starts inside")
        store.makeCheckIn(for: startsInside, on: day(2), type: .success, value: nil)
        let startsBefore = store.makeHabit(name: "Starts before")
        startsBefore.firstCheckInDate = day(-10)
        let neverCheckedIn = store.makeHabit(name: "Never checked in")

        let report = report([startsInside, startsBefore, neverCheckedIn])

        #expect(report.row(for: startsInside).isBeforeFirstCheckIn(1))
        #expect(!report.row(for: startsInside).isBeforeFirstCheckIn(2))
        #expect(!report.row(for: startsBefore).isBeforeFirstCheckIn(0))
        #expect((0..<7).allSatisfy(report.row(for: neverCheckedIn).isBeforeFirstCheckIn))
    }

    /// A habit added after the report was built is drawn as one with no check-ins until the next load.
    @Test func aHabitTheReportDoesNotKnowIsStriped() {
        let habit = store.makeHabit()
        let row = report([]).row(for: habit)
        #expect(row.day(0).isEmpty)
        #expect(row.isBeforeFirstCheckIn(6))
    }

    @Test func inactiveDaysAfterTheFirstCheckInAreDaysOff() {
        let weekdays = Array(1...5)
        let startsInside = store.makeHabit(name: "Starts Tuesday", activeDays: weekdays)
        store.makeCheckIn(for: startsInside, on: day(2), type: .success, value: nil)
        let startsBefore = store.makeHabit(name: "Starts before", activeDays: weekdays)
        startsBefore.firstCheckInDate = day(-10)

        let report = report([startsInside, startsBefore], days: 14)
        func daysOff(_ habit: Habit) -> [Int] {
            (0..<14).filter { report.row(for: habit).day($0)[.dayOff] != nil }
        }

        // Saturdays and Sundays, but not the Sunday before the first check-in.
        #expect(daysOff(startsInside) == [6, 7, 13])
        #expect(daysOff(startsBefore) == [0, 6, 7, 13])
    }

    @Test func cooldownDaysFollowTheLatestCheckInThatIsNotADayOff() {
        let habit = store.makeHabit()
        habit.checkInCooldownDays = 2
        store.makeCheckIn(for: habit, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(3), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(5), type: .dayOff, value: nil)

        let row = report([habit]).row(for: habit)

        #expect(row.day(2)[.dayOff] == nil)
        #expect(row.day(4)[.dayOff] == [nil])
        #expect(row.day(5)[.dayOff] == [nil, nil])
        #expect(row.day(6)[.dayOff] == nil)
    }

    @Test func cooldownStopsAtTheLastDayShown() {
        let habit = store.makeHabit()
        habit.checkInCooldownDays = 3
        store.makeCheckIn(for: habit, on: day(5), type: .success, value: nil)

        let row = report([habit]).row(for: habit)

        #expect(row.days.count == 7)
        #expect(row.day(6)[.dayOff] == [nil])
    }

    /// 2026-03-08 is 23 hours long in New York; days are counted by the calendar, not by 24 hours.
    @Test func daysAreCalendarDaysAcrossDaylightSaving() {
        let start = calendar.day(2026, 3, 5)
        let habit = store.makeHabit()
        let ninth = calendar.day(2026, 3, 9)
        store.makeCheckIn(
            for: habit, on: calendar.date(byAdding: .hour, value: 9, to: ninth)!, type: .success, value: nil)

        let row = report([habit], from: start).row(for: habit)

        #expect(row.day(4) == [.success: [nil]])
        #expect(row.isBeforeFirstCheckIn(3))
        #expect(!row.isBeforeFirstCheckIn(4))
    }
}
