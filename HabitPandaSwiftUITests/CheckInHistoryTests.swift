import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// All Check-Ins: the history's order and months, what it says, and Delete Check-Ins, whose counts are what
/// `Habit.removeCheckIns` deletes, by calendar day.
@Suite struct CheckInHistoryTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let locale = Locale(identifier: "en_US")
    /// A Saturday.
    let today = Calendar.newYork.day(2026, 12, 19)

    func at(_ hour: Int, _ minute: Int = 0, on day: Date) -> Date {
        calendar.date(byAdding: .minute, value: hour * 60 + minute, to: day)!
    }

    func day(_ month: Int, _ day: Int, _ year: Int = 2026) -> Date {
        calendar.day(year, month, day)
    }

    /// The day `date` falls on in New York, as the store keeps it.
    func on(_ date: Date) -> Day {
        Day(date, calendar: calendar)
    }

    /// The habit's history; it leaves out unsaved changes, so save first.
    func history(of habit: Habit) throws -> CheckInHistory {
        try store.save()
        let history = try CheckIn.history(of: habit, context: store.context)
        // The list tells its rows apart by these, so they must be the check-ins' own, in the same order.
        #expect(history.ids == history.checkIns.map(\.persistentModelID))
        #expect(try CheckIn.days(of: habit, context: store.context) == history.checkIns.map(\.day))
        // Each row is under its own month, and every row is under one.
        #expect(history.months.flatMap { Array($0.range) } == Array(history.ids.indices))
        for month in history.months {
            for checkIn in history.checkIns[month.range] {
                #expect(checkIn.day.firstOfMonth == month.first)
            }
        }
        return history
    }

    /// Times read with the narrow space the formatter puts before AM and PM, as a plain one.
    func plain(_ words: String) -> String {
        words.replacing("\u{202F}", with: " ")
    }

    // MARK: - The history

    @Test func historyIsTheHabitsOwnNewestFirst() throws {
        let habit = store.makeHabit()
        let older = store.makeCheckIn(for: habit, on: day(11, 30), type: .success, value: nil)
        let first = store.makeCheckIn(for: habit, on: day(12, 12), type: .success, value: nil)
        let second = store.makeCheckIn(for: habit, on: day(12, 12), type: .success, value: nil)
        second.createdAt = at(18, on: day(12, 12))
        let newest = store.makeCheckIn(for: habit, on: day(12, 18), type: .success, value: nil)
        store.makeCheckIn(for: store.makeHabit(name: "Other"), on: day(12, 15), type: .success, value: nil)

        let history = try history(of: habit)

        // Newest day first, and the one added later first within a day.
        #expect(Array(history.checkIns) == [newest, second, first, older])
        #expect(history.months.map(\.first) == [Day(2026, 12, 1), Day(2026, 11, 1)])
        #expect(history.rows(in: history.months[0]).map(\.index) == [0, 1, 2])
        #expect(history.rows(in: history.months[1]).map(\.id) == [older.persistentModelID])
    }

    @Test func aHabitWithNoCheckInsHasAnEmptyHistory() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: store.makeHabit(name: "Other"), on: day(12, 15), type: .success, value: nil)

        let history = try history(of: habit)

        #expect(history.isEmpty)
        #expect(history.months.isEmpty)
    }

    /// The months of a habit with a check-in at each of `dates`, on the day each falls on in `calendar`.
    func months(of dates: [Date], calendar: Calendar = .newYork) throws -> [CheckInHistory.Month] {
        let habit = store.makeHabit()
        for date in dates {
            store.makeCheckIn(for: habit, on: date, type: .success, value: nil, calendar: calendar)
        }
        return try history(of: habit).months
    }

    @Test func monthsSplitAtEachMonthAndYear() throws {
        // A year apart, two Decembers are two months.
        let months = try months(of: [
            day(1, 2, 2027), day(1, 1, 2027), at(23, on: day(12, 31)), day(12, 31), day(12, 1), day(12, 10, 2025),
            day(11, 30, 2025),
        ])

        #expect(months.map(\.first) == [Day(2027, 1, 1), Day(2026, 12, 1), Day(2025, 12, 1), Day(2025, 11, 1)])
        #expect(months.map(\.range) == [0..<2, 2..<5, 5..<6, 6..<7])
        #expect(months.map(\.count) == [2, 3, 1, 1])
    }

    @Test func monthsWithNoCheckInsAreLeftOut() throws {
        // A break of one month, and one of 25 years.
        let months = try months(of: [day(12, 19), day(10, 2), day(10, 1), day(9, 30), day(5, 5, 2001)])

        #expect(months.map(\.first) == [Day(2026, 12, 1), Day(2026, 10, 1), Day(2026, 9, 1), Day(2001, 5, 1)])
        #expect(months.map(\.count) == [1, 2, 1, 1])
    }

    @Test func monthsGoByTheDayRecorded() throws {
        // 11 PM on October 31 in New York is November 1 in UTC, and the check-in is October's.
        #expect(try months(of: [at(23, on: day(10, 31))]).map(\.first) == [Day(2026, 10, 1)])
    }

    @Test func aMonthThatStartsAtOneInTheMorningDoesntMoveTheOneBeforeIt() throws {
        // Paraguay's clocks went from midnight to 1 AM on October 1, 2017, so that month starts at 1 AM.
        var paraguay = Calendar(identifier: .gregorian)
        paraguay.timeZone = try #require(TimeZone(identifier: "America/Asuncion"))
        let october = paraguay.startOfDay(for: paraguay.day(2017, 10, 1))
        let september = paraguay.day(2017, 9, 1)
        try #require(paraguay.component(.hour, from: october) == 1)

        let months = try months(
            of: [october, paraguay.day(2017, 9, 10), september, paraguay.day(2017, 8, 31)], calendar: paraguay)

        #expect(months.map(\.first) == [Day(2017, 10, 1), Day(2017, 9, 1), Day(2017, 8, 1)])
        #expect(months.map(\.count) == [1, 2, 1])
    }

    @Test func theHistoryLeavesOutUnsavedCheckIns() throws {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day(12, 12), type: .success, value: nil)
        try store.save()
        store.makeCheckIn(for: habit, on: day(12, 13), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(11, 13), type: .success, value: nil)

        let history = try CheckIn.history(of: habit, context: store.context)

        #expect(history.ids.count == 1)
        #expect(history.months.map(\.count) == [1])
        #expect(try CheckIn.days(of: habit, context: store.context) == [Day(2026, 12, 12)])
    }

    // MARK: - What it says

    @Test func aMarkForEachCheckIn() {
        #expect(GridReport.Cell(.success, value: nil) == .done(1))
        #expect(GridReport.Cell(.successOrFailure, value: "✅") == .done(1))
        #expect(GridReport.Cell(.successOrFailure, value: "❌") == .missed(1))
        #expect(GridReport.Cell(.letterGrade, value: "B") == .grade("B"))
        #expect(GridReport.Cell(.sentimentEmoji, value: "🙂") == .mood("🙂"))
        #expect(GridReport.Cell(.dayOff, value: nil) == .dayOff)
        // From before values were required: drawn as a check.
        #expect(GridReport.Cell(.letterGrade, value: nil) == .grade(""))
    }

    @Test func daysAreNamedFromToday() {
        func words(_ date: Date) -> String {
            HistoryWords.day(on(date), today: today, calendar: calendar, locale: locale)
        }

        #expect(words(today) == "Today")
        #expect(words(at(23, on: today)) == "Today")
        #expect(words(at(23, on: day(12, 18))) == "Yesterday")
        #expect(words(day(12, 12)) == "Sat, Dec 12")
        #expect(HistoryWords.month(Day(2026, 12, 1), calendar: calendar, locale: locale) == "December 2026")
    }

    @Test func aCheckInSaysWhenItWasAdded() {
        func words(_ name: String, on day: Date, addedAt: Date) -> String {
            plain(HistoryWords.detail(name: name, day: on(day), addedAt: addedAt, calendar: calendar, locale: locale))
        }

        #expect(words("Done", on: day(12, 12), addedAt: at(7, 5, on: day(12, 12))) == "Done, 7:05 AM")
        #expect(
            words("Missed", on: day(12, 12), addedAt: at(21, 12, on: day(12, 14)))
                == "Missed, added 2 days later at 9:12 PM")
        #expect(
            words("Okay", on: day(12, 12), addedAt: at(0, 30, on: day(12, 13))) == "Okay, added 1 day later at 12:30 AM"
        )
        // March 8 is 23 hours long, and the next day is still 1 day later.
        #expect(words("B", on: day(3, 8), addedAt: at(1, on: day(3, 9))) == "B, added 1 day later at 1:00 AM")
    }

    @Test func theChosenDayHasItsYearWhenItIsntThisYears() {
        #expect(HistoryWords.date(day(11, 14), today: today, calendar: calendar, locale: locale) == "November 14")
        #expect(
            HistoryWords.date(day(11, 14, 2025), today: today, calendar: calendar, locale: locale)
                == "November 14, 2025")
    }

    // MARK: - Delete Check-Ins

    /// `deleting` check-ins on or before November 14, and `staying` after it.
    func deletion(_ deleting: Int, _ staying: Int, all: Bool = false) -> CheckInDeletion {
        let days =
            Array(repeating: Day(2026, 11, 20), count: staying) + Array(repeating: Day(2026, 11, 1), count: deleting)
        return CheckInDeletion(days: days, through: all ? nil : day(11, 14), calendar: calendar)
    }

    @Test func deleteSaysHowManyGoAndHowManyStay() {
        func note(_ deletion: CheckInDeletion) -> String {
            HistoryWords.deleteNote(deletion, today: today, calendar: calendar, locale: locale)
        }
        func message(_ deletion: CheckInDeletion) -> String {
            HistoryWords.deleteQuestionMessage(deletion, today: today, calendar: calendar, locale: locale)
        }

        let some = deletion(263, 21)
        #expect(note(some) == "Everything through November 14, that day included. The 21 after it stay.")
        #expect(HistoryWords.deleteButton(some) == "Delete 263 Check-Ins")
        #expect(HistoryWords.deleteQuestion(some) == "Delete 263 Check-Ins?")
        #expect(message(some) == "The 21 after November 14 stay. It can't be undone.")

        let oneStays = deletion(1, 1)
        #expect(note(oneStays) == "Everything through November 14, that day included. The 1 after it stays.")
        #expect(HistoryWords.deleteButton(oneStays) == "Delete 1 Check-In")
        #expect(HistoryWords.deleteQuestion(oneStays) == "Delete 1 Check-In?")
        #expect(message(oneStays) == "The 1 after November 14 stays. It can't be undone.")

        let throughTheLast = deletion(284, 0)
        #expect(note(throughTheLast) == "Everything through November 14, that day included, which is all of them.")
        #expect(HistoryWords.deleteQuestion(throughTheLast) == "Delete All 284 Check-Ins?")
        #expect(message(throughTheLast) == "None stay. It can't be undone.")

        let all = deletion(263, 21, all: true)
        #expect(all.deleting == 284)
        #expect(note(all) == "Every check-in, 284 in all. None stay.")
        #expect(HistoryWords.deleteButton(all) == "Delete 284 Check-Ins")
        #expect(HistoryWords.deleteQuestion(all) == "Delete All 284 Check-Ins?")
        #expect(message(all) == "None stay. It can't be undone.")

        #expect(HistoryWords.deleteQuestion(deletion(0, 1, all: true)) == "Delete 1 Check-In?")
        #expect(HistoryWords.deleteButton(deletion(0, 3)) == "Nothing to Delete")
    }

    @Test func deleteCountsByCalendarDay() {
        let theDay = day(3, 10)
        let dayBefore = calendar.adding(days: -1, to: theDay)
        let days = [calendar.adding(days: 1, to: theDay), at(1, on: theDay), theDay, at(1, on: dayBefore)].map(on)

        #expect(CheckInDeletion(days: days, through: dayBefore, calendar: calendar).deleting == 1)
        #expect(CheckInDeletion(days: days, through: theDay, calendar: calendar).deleting == 3)
        #expect(CheckInDeletion(days: days, through: at(15, on: theDay), calendar: calendar).deleting == 3)
        #expect(CheckInDeletion(days: days, through: theDay, calendar: calendar).staying == 1)
    }

    @Test func deleteCountsHoldAcrossDaylightSaving() {
        let springForward = day(3, 8)  // 23 hours long in New York
        let nextDay = calendar.adding(days: 1, to: springForward)
        // The next day's midnight is 23 hours on: 24 would take it in.
        let days = [nextDay, at(22, on: springForward)].map(on)

        #expect(CheckInDeletion(days: days, through: springForward, calendar: calendar).deleting == 1)
        #expect(CheckInDeletion(days: days, through: nextDay, calendar: calendar).deleting == 2)
        #expect(
            CheckInDeletion(days: days, through: calendar.adding(days: -1, to: springForward), calendar: calendar)
                .deleting == 0)
    }

    @Test func theCalendarOffersTheFirstDayThroughToday() {
        let days = [at(10, on: day(12, 18)), at(9, on: day(11, 2))].map(on)

        #expect(CheckInDeletion.choosableDays(days, today: today, calendar: calendar) == day(11, 2)...today)
        // A check-in dated after today, as from a clock set ahead, can still be chosen.
        #expect(
            CheckInDeletion.choosableDays([Day(2026, 12, 21)] + days, today: today, calendar: calendar)
                == day(11, 2)...day(12, 21))
        #expect(CheckInDeletion.choosableDays([], today: today, calendar: calendar) == today...today)
    }

    @Test func deletingThroughADayDeletesWhatItCounted() throws {
        let habit = store.makeHabit()
        let theDay = day(3, 10)
        let later = store.makeCheckIn(for: habit, on: calendar.adding(days: 1, to: theDay), type: .success, value: nil)
        for date in [calendar.adding(days: -1, to: theDay), theDay, at(1, on: theDay)] {
            store.makeCheckIn(for: habit, on: date, type: .success, value: nil)
        }
        try store.save()
        let counted = CheckInDeletion(
            days: try CheckIn.days(of: habit, context: store.context), through: theDay, calendar: calendar)

        let deleted = try habit.removeCheckIns(through: Day(theDay, calendar: calendar), context: store.context)

        #expect(counted.deleting == 3)
        #expect(counted.staying == 1)
        #expect(deleted == 3)
        #expect(Array(try history(of: habit).checkIns) == [later])
        #expect(habit.firstCheckInDay == on(calendar.adding(days: 1, to: theDay)))
    }
}
