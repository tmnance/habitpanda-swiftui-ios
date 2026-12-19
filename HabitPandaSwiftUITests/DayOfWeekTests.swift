import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// Day offsets count from Sunday (0) to Saturday (6), in habits, reminders and time windows alike. Two formulas
/// gave Saturday an offset of -1 before c545a3d, so these tests reach Saturday every time.
@Suite struct DayOfWeekTests {
    /// 2026-12-06 is a Sunday.
    static let sunday = Calendar.newYork.day(2026, 12, 6)

    @Test(arguments: zip(1...7, 0...6))
    func calendarWeekdayBecomesOffsetFromSunday(weekday: Int, offset: Int) {
        #expect(DayOfWeek.convertWeekdayToOffset(weekday) == offset)
    }

    @Test func eachDayOfARealWeekGetsItsOffset() {
        let calendar = Calendar.newYork
        for offset in 0...6 {
            let date = calendar.adding(days: offset, to: Self.sunday)
            #expect(DayOfWeek.convertWeekdayToOffset(calendar.component(.weekday, from: date)) == offset)
            #expect(TimeWindow.dayIndex(for: date, calendar: calendar) == offset)
        }
    }

    /// The grid shades a habit's inactive days by counting from the grid's first day.
    @Test(arguments: 0...6)
    func dayCountedFromAStartDayMatchesTheCalendar(startOffset: Int) {
        let calendar = Calendar.newYork
        let startDate = calendar.adding(days: startOffset, to: Self.sunday)
        for dayCount in -14...21 {
            let date = calendar.adding(days: dayCount, to: startDate)
            let expected = DayOfWeek.convertWeekdayToOffset(calendar.component(.weekday, from: date))
            #expect(DayOfWeek.offset(addingDays: dayCount, to: startOffset) == expected)
        }
    }

    @Test func aGridStartingOnSaturdayShowsSaturdayThenSunday() {
        #expect(DayOfWeek.offset(addingDays: 0, to: 6) == 6)
        #expect(DayOfWeek.offset(addingDays: 1, to: 6) == 0)
    }

    @Test func everySetOfDaysSurvivesTheBitmask() {
        for bitmask in 0..<128 {
            let offsets = DayOfWeek.convertBitmaskToOffsets(bitmask)
            #expect(offsets == offsets.sorted())
            #expect(DayOfWeek.convertOffsetsToBitmask(offsets) == bitmask)
        }
        #expect(DayOfWeek.convertOffsetsToBitmask(Array(0...6)) == 127)
        #expect(DayOfWeek.convertOffsetsToBitmask([6]) == 64)
    }

    @Test func offsetsOutsideTheWeekAreDropped() {
        #expect(DayOfWeek.convertOffsetsToBitmask([-1, 7, 2]) == 1 << 2)
    }

    /// A reminder's days in words: a whole week, weekdays, and weekends by name, and the rest from Sunday on.
    @Test func daysInWords() {
        #expect(DayOfWeek.words(forOffsets: Array(0...6)) == "Every day")
        #expect(DayOfWeek.words(forOffsets: [5, 1, 3, 2, 4]) == "Weekdays")
        #expect(DayOfWeek.words(forOffsets: [6, 0]) == "Weekends")
        #expect(DayOfWeek.words(forOffsets: [5, 1, 3]) == "Mon, Wed, Fri")
        #expect(DayOfWeek.words(forOffsets: [6, 0, 1]) == "Sun, Mon, Sat")
        #expect(DayOfWeek.words(forOffsets: [2, 2, 7]) == "Tue")
        #expect(DayOfWeek.words(forOffsets: []) == "No days")
    }

    @Test func aBitmaskNamesADayOnlyWhenOneBitIsSet() {
        for day in DayOfWeek.Day.allCases {
            #expect(DayOfWeek.Day.from(bitmask: day.bitmaskValue) == day)
        }
        #expect(DayOfWeek.Day.from(bitmask: 0) == nil)
        #expect(DayOfWeek.Day.from(bitmask: 0b11) == nil)
        #expect(DayOfWeek.Day.from(bitmask: 1 << 7) == nil)
    }

    @Test func aWeekdayHabitIsOffOnTheWeekend() {
        let store = TestStore()
        let habit = store.makeHabit(activeDays: [1, 2, 3, 4, 5])
        #expect(habit.hasInactiveDaysOfWeek)
        #expect(!habit.isActiveOnDay(0))
        #expect(habit.isActiveOnDay(1))
        #expect(habit.isActiveOnDay(5))
        #expect(!habit.isActiveOnDay(6))
        #expect(!habit.isActiveOnDay(-1))
        #expect(!habit.isActiveOnDay(7))
    }

    @Test func aHabitActiveEveryDayHasNoInactiveDays() {
        let store = TestStore()
        let habit = store.makeHabit(activeDays: Array(0...6))
        #expect(!habit.hasInactiveDaysOfWeek)
        #expect((0...6).allSatisfy { habit.isActiveOnDay($0) })
    }
}
