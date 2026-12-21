import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// A day as the store keeps it: its text, its counting, and how an instant from an older store or backup is read.
@Suite struct DayTests {
    let home = Calendar.newYork

    static func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    @Test func itIsKeptAsTextThatSortsByDate() {
        #expect(Day(2026, 3, 9).stored == "2026-03-09")
        #expect(Day(2026, 12, 21).stored == "2026-12-21")
        #expect(Day(stored: "2026-03-09") == Day(2026, 3, 9))
        #expect(Day(stored: "2026-3-9") == Day(2026, 3, 9))
        for text in ["", "2026-03", "2026-13-01", "2026-00-10", "2026-03-32", "March 9", "2026-03-09-01"] {
            #expect(Day(stored: text) == nil, "\(text)")
        }
        let days = [Day(2027, 1, 1), Day(2026, 12, 31), Day(2026, 3, 10), Day(2026, 3, 9), Day(2025, 12, 31)]
        #expect(days.sorted() == days.reversed())
        #expect(days.map(\.stored).sorted() == days.reversed().map(\.stored))
        #expect(days.allSatisfy { Day.beforeAll < $0.stored && $0.stored < Day.afterAll })
    }

    @Test func itCountsWithoutACalendar() {
        #expect(Day(2026, 2, 28).adding(days: 1) == Day(2026, 3, 1))
        #expect(Day(2028, 2, 28).adding(days: 1) == Day(2028, 2, 29))
        #expect(Day(2026, 12, 31).adding(days: 1) == Day(2027, 1, 1))
        #expect(Day(2026, 3, 1).adding(days: -1) == Day(2026, 2, 28))
        #expect(Day(2026, 3, 9).days(to: Day(2026, 3, 9)) == 0)
        #expect(Day(2026, 1, 1).days(to: Day(2027, 1, 1)) == 365)
        #expect(Day(2027, 1, 1).days(to: Day(2026, 1, 1)) == -365)
        #expect(Day(2001, 5, 5).days(to: Day(2026, 12, 21)) == 9361)
        #expect(Day(2026, 3, 15).firstOfMonth == Day(2026, 3, 1))
        // A Sunday, a Monday, and a Saturday, as a calendar numbers them.
        #expect(Day(2026, 3, 8).weekday == 1)
        #expect(Day(2026, 3, 9).weekday == 2)
        #expect(Day(1969, 12, 27).weekday == 7)
        // Every day a year on and back matches the calendar's count.
        let start = home.day(2026, 1, 1)
        for offset in 0..<366 {
            let date = home.adding(days: offset, to: start)
            #expect(Day(2026, 1, 1).adding(days: offset) == Day(date, calendar: home))
            #expect(Day(date, calendar: home).weekday == home.component(.weekday, from: date))
        }
    }

    @Test func aDateIsTheDayItFallsOnInTheCalendarsTimeZone() {
        // 11 PM in New York on the 9th is the 10th in London and Tokyo.
        let late = home.date(byAdding: .hour, value: 23, to: home.day(2026, 3, 9))!
        #expect(Day(late, calendar: home) == Day(2026, 3, 9))
        #expect(Day(late, calendar: Self.calendar("Europe/London")) == Day(2026, 3, 10))
        #expect(Day(late, calendar: Self.calendar("Asia/Tokyo")) == Day(2026, 3, 10))
        // Back to its start there, on a day a clock change makes 23 hours long.
        #expect(Day(2026, 3, 8).start(in: home) == home.day(2026, 3, 8))
        #expect(Day(2026, 3, 9).start(in: home) == home.day(2026, 3, 9))
    }

    /// The year 2026 is stored as 2026, whatever calendar the phone shows.
    @Test func itIsGregorianWhateverTheCalendar() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = home.timeZone
        var japanese = Calendar(identifier: .japanese)
        japanese.timeZone = home.timeZone
        let date = home.day(2026, 12, 21)

        #expect(Day(date, calendar: buddhist) == Day(2026, 12, 21))
        #expect(Day(date, calendar: japanese) == Day(2026, 12, 21))
        #expect(Day(2026, 12, 21).start(in: buddhist) == date)
    }

    // MARK: - An instant from before days were text

    /// A day's start recorded at home, or anywhere within 12 hours of it, west or east, is the day recorded.
    @Test(arguments: [
        "America/New_York", "America/Chicago", "America/Los_Angeles", "Pacific/Honolulu", "Europe/London",
        "Europe/Berlin", "Asia/Kolkata",
    ])
    func aDaysStartIsTheDayRecorded(_ zone: String) {
        let there = Self.calendar(zone)
        for day in [Day(2026, 3, 7), Day(2026, 3, 8), Day(2026, 3, 9), Day(2026, 11, 1), Day(2026, 12, 21)] {
            #expect(Day(recorded: day.start(in: there), calendar: home) == day, "\(day) in \(zone)")
        }
    }

    /// From farther away than 12 hours, the nearest day here: Tokyo's start of a day is 10 or 11 AM the day before in
    /// New York, nearer that day than the next.
    @Test func aDaysStartFromFartherAwayIsTheNearestDayHere() {
        let tokyo = Self.calendar("Asia/Tokyo")
        #expect(Day(recorded: Day(2026, 3, 10).start(in: tokyo), calendar: home) == Day(2026, 3, 9))
        #expect(Day(recorded: Day(2026, 3, 10).start(in: home), calendar: tokyo) == Day(2026, 3, 11))
    }

    /// Exactly halfway, the day it falls on.
    @Test func halfwayIsTheDayItFallsOn() {
        let noon = home.date(byAdding: .hour, value: 12, to: home.day(2026, 3, 10))!
        #expect(Day(recorded: noon, calendar: home) == Day(2026, 3, 10))
    }

    /// An instant at a time of day, as an older build could save, is the day it falls on, as the app showed it.
    @Test func aTimeOfDayIsTheDayItFallsOn() {
        let afternoon = home.date(
            byAdding: .second, value: 15 * 3600 + 17 * 60 + 42, to: home.day(2026, 3, 10))!
        #expect(Day(recorded: afternoon, calendar: home) == Day(2026, 3, 10))
        let lateEvening = home.date(byAdding: .second, value: 23 * 3600 + 59 * 60 + 59, to: home.day(2026, 3, 10))!
        #expect(Day(recorded: lateEvening, calendar: home) == Day(2026, 3, 10))
    }
}
