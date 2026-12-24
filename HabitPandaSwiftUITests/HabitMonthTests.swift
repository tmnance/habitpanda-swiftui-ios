import Foundation
import SwiftData
import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// By Month on habit details: which weeks and days a month shows, what each week counts, and what it says.
@Suite struct HabitMonthTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let locale = Locale(identifier: "en_US")
    /// A Sunday. December 2026 starts on a Tuesday.
    let today = Calendar.newYork.day(2026, 12, 20)

    private var mondayFirst: Calendar {
        var calendar = calendar
        calendar.firstWeekday = 2
        return calendar
    }

    /// The habit's row from `start` through today.
    private func row(of habit: Habit, from start: Date) throws -> GridReport.Row {
        try store.save()
        let first = Day(start, calendar: calendar)
        let checkIns = try CheckIn.forGrid(from: first, of: habit.persistentModelID, context: store.context)
        let dayCount = try #require(calendar.dateComponents([.day], from: start, to: today).day) + 1
        return GridReport(habits: [habit], checkIns: checkIns, firstDay: first, dayCount: dayCount).row(for: habit)
    }

    private func weeks(_ month: HabitMonth, of habit: Habit, calendar: Calendar) throws -> [HabitMonth.Week] {
        let start = month.firstDay(calendar: calendar)
        return month.weeks(row: try row(of: habit, from: start), rowStart: start, calendar: calendar)
    }

    // MARK: - Its weeks

    @Test func itHasEveryWeekWithADayOfTheMonth() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: calendar.day(2026, 1, 5), type: .success, value: nil)
        let december = HabitMonth(containing: today, calendar: calendar)
        let weeks = try weeks(december, of: habit, calendar: calendar)

        #expect(december.start == calendar.day(2026, 12, 1))
        #expect(
            weeks.map(\.start) == [calendar.day(2026, 11, 29)] + [6, 13, 20, 27].map { calendar.day(2026, 12, $0) })
        #expect(weeks.allSatisfy { $0.days.count == 7 })
        #expect(weeks[0].days.map(\.number) == ["29", "30", "1", "2", "3", "4", "5"])
        #expect(weeks[0].days.map(\.isInMonth) == [false, false, true, true, true, true, true])
        #expect(weeks[4].days.map(\.number) == ["27", "28", "29", "30", "31", "1", "2"])
        #expect(weeks[4].days.map(\.isInMonth) == [true, true, true, true, true, false, false])
        // Today is the last day with a place in the row.
        #expect(weeks[3].days.map { $0.offset != nil } == [true, false, false, false, false, false, false])
        #expect(weeks[4].days.allSatisfy { $0.offset == nil })
    }

    /// February 2026 starts on a Sunday and has 28 days, and August 2026 takes six weeks.
    @Test func aMonthHasFourToSixWeeks() throws {
        let habit = store.makeHabit()
        #expect(
            try weeks(
                HabitMonth(containing: calendar.day(2026, 2, 10), calendar: calendar), of: habit, calendar: calendar
            )
            .count == 4)
        #expect(
            try weeks(
                HabitMonth(containing: calendar.day(2026, 8, 10), calendar: calendar), of: habit, calendar: calendar
            )
            .count == 6)
    }

    /// Weeks start where the iPhone's do.
    @Test func aWeekStartsOnTheCalendarsFirstWeekday() throws {
        let habit = store.makeHabit()
        let december = HabitMonth(containing: today, calendar: mondayFirst)
        #expect(december.firstDay(calendar: mondayFirst) == calendar.day(2026, 11, 30))
        let weeks = try weeks(december, of: habit, calendar: mondayFirst)
        #expect(weeks.map(\.start).first == calendar.day(2026, 11, 30))
        #expect(weeks[2].end == today)
        #expect(HabitMonth.weekdayLetters(calendar: calendar) == ["S", "M", "T", "W", "T", "F", "S"])
        #expect(HabitMonth.weekdayLetters(calendar: mondayFirst) == ["M", "T", "W", "T", "F", "S", "S"])
    }

    /// A row that starts before the month, as with the recent days in it, puts the same days in the same places.
    @Test func theRowCanStartEarlier() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: calendar.day(2026, 11, 30), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: calendar.day(2026, 12, 8), type: .success, value: nil)
        let december = HabitMonth(containing: today, calendar: calendar)
        let start = calendar.day(2026, 10, 14)
        let row = try row(of: habit, from: start)
        let weeks = december.weeks(row: row, rowStart: start, calendar: calendar)
        #expect(weeks.map(\.count) == [1, 1, 0, 0, nil])
        let eighth = try #require(weeks[1].days[2].offset)
        #expect(row.cell(eighth) == .done(1))
        // Across the end of daylight saving, on November 1.
        #expect(weeks[0].days[0].offset == 46)
    }

    // MARK: - What each week counts

    @Test func aWeekCountsAsTheTargetDoes() throws {
        let habit = store.makeHabit()
        habit.checkInTypeRaw = CheckInType.letterGrade.rawValue
        habit.lowestCounting = "B"
        for (day, grade) in [(1, "A"), (2, "C"), (4, "B"), (6, "B"), (7, "D"), (12, "A"), (13, "F")] {
            store.makeCheckIn(for: habit, on: calendar.day(2026, 12, day), type: .letterGrade, value: grade)
        }
        store.makeCheckIn(for: habit, on: calendar.day(2026, 12, 3), type: .dayOff, value: nil)
        let weeks = try weeks(HabitMonth(containing: today, calendar: calendar), of: habit, calendar: calendar)
        #expect(weeks.map(\.count) == [2, 2, 0, 0, nil])
    }

    /// A week over two months counts the same in both, the days beside the month included.
    @Test func aWeekOverTwoMonthsCountsWholeInBoth() throws {
        let habit = store.makeHabit()
        for (month, day) in [(11, 29), (11, 30), (12, 1), (12, 5)] {
            store.makeCheckIn(for: habit, on: calendar.day(2026, month, day), type: .success, value: nil)
        }
        let december = HabitMonth(containing: today, calendar: calendar)
        let november = december.earlier(calendar: calendar)
        #expect(try weeks(december, of: habit, calendar: calendar).first?.count == 4)
        #expect(try weeks(november, of: habit, calendar: calendar).last?.count == 4)
    }

    /// As on the grid, nothing shows before the first check-in, and a week with the first one in it counts.
    @Test func aWeekBeforeTheFirstCheckInHasNoCount() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: calendar.day(2026, 12, 12), type: .success, value: nil)
        let weeks = try weeks(HabitMonth(containing: today, calendar: calendar), of: habit, calendar: calendar)
        #expect(weeks.map(\.count) == [nil, 1, 0, 0, nil])
    }

    // MARK: - Going through the months

    @Test func itGoesFromTheFirstCheckInToToday() {
        let december = HabitMonth(containing: today, calendar: calendar)
        #expect(!december.canGoLater(today: today, calendar: calendar))
        #expect(!december.canGoEarlier(firstCheckIn: nil))
        #expect(!december.canGoEarlier(firstCheckIn: calendar.day(2026, 12, 1)))
        #expect(december.canGoEarlier(firstCheckIn: calendar.day(2026, 11, 30)))

        let november = december.earlier(calendar: calendar)
        #expect(november.start == calendar.day(2026, 11, 1))
        #expect(november.canGoLater(today: today, calendar: calendar))
        #expect(november.later(calendar: calendar) == december)
        #expect(december.later(calendar: calendar).start == calendar.day(2027, 1, 1))
    }

    // MARK: - Words

    @Test func itSaysTheMonthTheWeekAndTheTarget() throws {
        let habit = store.makeHabit()
        let december = HabitMonth(containing: today, calendar: calendar)
        #expect(december.title(calendar: calendar, locale: locale) == "December 2026")
        let weeks = try weeks(december, of: habit, calendar: calendar)
        let names = weeks.map { HabitMonth.name(of: $0, today: today, calendar: calendar, locale: locale) }
        #expect(names.prefix(4) == ["Nov 29 to Dec 5", "Dec 6 to 12", "Dec 13 to 19", "This week"])

        let any = WhatCounts(type: .success)
        #expect(HabitMonth.footer(target: HabitTarget(whatCounts: any, timesAWeek: 5)) == "The target is 5 a week.")
        let grades = WhatCounts(type: .letterGrade, lowest: "B")
        #expect(
            HabitMonth.footer(target: HabitTarget(whatCounts: grades, timesAWeek: 5))
                == "The target is 5 a week, B or better.")
        let sleep = WhatCounts(number: .init(amount: 7.5, rule: .orMore, unit: "hours"))
        #expect(
            HabitMonth.footer(target: HabitTarget(whatCounts: sleep, timesAWeek: 5))
                == "The target is 5 a week, 7.5 hours or more.")
        let reading = WhatCounts(number: .init(amount: 100, rule: .weeklyTotal, unit: "pages"))
        #expect(
            HabitMonth.footer(target: HabitTarget(whatCounts: reading, timesAWeek: 5))
                == "The target is 100 pages a week.")
    }

    // MARK: - The days it draws from

    /// Read back for an earlier month, the recent days still name their month on the first of them.
    @Test func theRecentDaysNameTheirMonth() {
        let recent = calendar.day(2026, 11, 21)
        let days = GridDay.days(
            from: calendar.day(2026, 10, 4), through: today, calendar: calendar, firstOfStrip: recent)
        #expect(
            days.filter(\.namesMonth).map(\.date) == [calendar.day(2026, 11, 1), recent, calendar.day(2026, 12, 1)])
        #expect(days.suffix(30).first?.date == recent)
        #expect(days.suffix(30).first?.heading == "Nov")
    }

    /// In a month a mark is smaller, and at every standard text size a priority's stars stay inside the day's column, a
    /// seventh of the card, and clear of the middle of today's ring.
    @Test(arguments: DynamicTypeSize.allCases.filter { !$0.isAccessibilitySize })
    func theMarksFitAMonth(size: DynamicTypeSize) {
        let metrics = GridMetrics(size).inMonth
        #expect(metrics.disc < GridMetrics(size).disc)
        for star in metrics.stars {
            let reach = (star.x * star.x + star.y * star.y).squareRoot()
            #expect(reach - star.radius >= metrics.disc * 0.33)
            #expect(abs(star.x) + star.radius <= 22.5)
        }
    }
}
