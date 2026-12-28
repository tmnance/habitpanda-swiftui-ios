import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What the grid says above each day's column.
@Suite struct GridDayTests {
    let calendar = Calendar.newYork

    func days(from start: Date, through today: Date) -> [GridDay] {
        GridDay.days(from: start, through: today, calendar: calendar)
    }

    /// The month takes the weekday's place on the 1st and on the first day shown, so it's there to scroll to even when
    /// the days shown have no 1st.
    @Test func aDateIsItsWeekdayAndNumberWithTheMonthWhereItStarts() {
        let days = days(from: calendar.day(2026, 2, 26), through: calendar.day(2026, 3, 3))
        #expect(days.map(\.heading) == ["Feb", "Fri", "Sat", "Mar", "Mon", "Today"])
        #expect(days.map(\.number) == ["26", "27", "28", "1", "2", "3"])
        #expect(days.map(\.namesMonth) == [true, false, false, true, false, false])
    }

    @Test func todayIsTodayOnTheFirst() {
        let days = days(from: calendar.day(2026, 2, 28), through: calendar.day(2026, 3, 1))
        #expect(days.map(\.heading) == ["Feb", "Today"])
        #expect(days.last?.namesMonth == false)
    }

    /// The weekend's columns have its fill and Tuesday's and Thursday's are shaded, so a cell lines up with its date with
    /// no lines between them. Today's fill is today's, on any weekday.
    @Test func eachColumnIsFilledByItsWeekday() {
        // Sunday, March 1, through Sunday, March 8.
        let days = days(from: calendar.day(2026, 3, 1), through: calendar.day(2026, 3, 8))
        #expect(days.map(\.fill) == [.weekend, .plain, .shaded, .plain, .shaded, .plain, .weekend, .today])
        let onATuesday = self.days(from: calendar.day(2026, 3, 1), through: calendar.day(2026, 3, 3))
        #expect(onATuesday.map(\.fill) == [.weekend, .plain, .today])
    }

    /// The shaded days are the same whichever day the week starts on.
    @Test func theShadedDaysDoNotMoveWithTheFirstWeekday() {
        var mondayFirst = calendar
        mondayFirst.firstWeekday = 2
        let days = GridDay.days(
            from: mondayFirst.day(2026, 3, 1), through: mondayFirst.day(2026, 3, 8), calendar: mondayFirst)
        #expect(days.map(\.fill) == [.weekend, .plain, .shaded, .plain, .shaded, .plain, .weekend, .today])
    }

    /// The heading, the number, and what VoiceOver says are the given calendar's day, whatever the time zone the tests run
    /// in.
    @Test func aDateIsTheCalendarsOwnDay() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let days = GridDay.days(from: tokyo.day(2026, 3, 1), through: tokyo.day(2026, 3, 3), calendar: tokyo)
        #expect(days.map(\.heading) == ["Mar", "Mon", "Today"])
        #expect(days.map(\.number) == ["1", "2", "3"])
        #expect(days.map(\.spoken) == ["Sunday, March 1", "Monday, March 2", "today"])
    }
}
