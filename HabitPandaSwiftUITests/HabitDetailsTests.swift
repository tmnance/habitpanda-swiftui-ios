import Foundation
import SwiftData
import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// What habit details says about today and offers for it, what it asks before a delete, and its grid of one habit.
@Suite struct HabitDetailsTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Sunday, so day 6, today, is a Saturday.
    let start = Calendar.newYork.day(2026, 3, 1)

    var days: [GridDay] {
        GridDay.days(from: start, through: calendar.adding(days: 6, to: start), calendar: calendar)
    }
    var today: GridDay { days[6] }

    func day(_ offset: Int) -> Date {
        calendar.adding(days: offset, to: start)
    }

    func makeHabit(_ type: CheckInType, activeDays: [Int] = Array(0...6)) -> Habit {
        let habit = store.makeHabit(name: type.rawValue, activeDays: activeDays)
        habit.checkInTypeRaw = type.rawValue
        return habit
    }

    /// Today as the page reads it: its own fetch of the habit's recent check-ins.
    func status(_ habit: Habit) throws -> TodayStatus {
        try store.save()
        let first = Day(start, calendar: calendar)
        let checkIns = try CheckIn.forGrid(from: first, of: habit.persistentModelID, context: store.context)
        let report = GridReport(habits: [habit], checkIns: checkIns, firstDay: first, dayCount: 7)
        return TodayStatus(habit: habit, row: report.row(for: habit), today: today, calendar: calendar)
    }

    // MARK: - Today

    /// A plain habit aiming above 7 a week can be done several times a day.
    @Test func aPlainHabitAimingHighAlwaysOffersCheckIn() throws {
        let habit = makeHabit(.success)
        habit.frequencyPerWeek = 14
        #expect(try status(habit).words == "Nothing yet today")
        #expect(try status(habit).buttons == .checkInAndDayOptions)

        store.makeCheckIn(for: habit, on: today.date, type: .success, value: nil)
        #expect(try status(habit).words == "Done today")

        store.makeCheckIn(for: habit, on: today.date, type: .success, value: nil)
        let twice = try status(habit)
        #expect(twice.words == "Done 2 times today")
        #expect(twice.buttons == .checkInAndDayOptions)
        #expect(twice.why == nil)
        #expect(twice.answer == nil)
    }

    /// One aiming at 7 a week or fewer is done or not, so once it's done, the page offers to take it back.
    @Test func aDoneOrNotHabitOffersRemoveOnceDone() throws {
        let habit = makeHabit(.success)
        habit.frequencyPerWeek = 7
        #expect(try status(habit).buttons == .checkInAndDayOptions)

        store.makeCheckIn(for: habit, on: today.date, type: .success, value: nil)
        #expect(try status(habit) == TodayStatus.expected("Done today", buttons: .removeAndDayOptions))
    }

    /// A pass or fail habit holds one answer a day, so once it has one, the page offers Change.
    @Test func aPassOrFailHabitOffersChangeOnceAnswered() throws {
        let habit = makeHabit(.successOrFailure)
        #expect(try status(habit).buttons == .checkInAndDayOptions)

        let passed = store.makeCheckIn(for: habit, on: today.date, type: .successOrFailure, value: "✅")
        #expect(try status(habit) == TodayStatus.expected("Done today", buttons: .change))

        store.context.delete(passed)
        store.makeCheckIn(for: habit, on: today.date, type: .successOrFailure, value: "❌")
        #expect(try status(habit) == TodayStatus.expected("Missed today", buttons: .change))
    }

    @Test func aGradeOrMoodHabitMarksTodaysAnswer() throws {
        let graded = makeHabit(.letterGrade)
        #expect(try status(graded) == TodayStatus.expected("Nothing yet today", buttons: .values))
        store.makeCheckIn(for: graded, on: today.date, type: .letterGrade, value: "B")
        #expect(try status(graded) == TodayStatus.expected("Graded B today", answer: "B", buttons: .values))

        let mood = makeHabit(.sentimentEmoji)
        store.makeCheckIn(for: mood, on: today.date, type: .sentimentEmoji, value: "🙂")
        #expect(try status(mood) == TodayStatus.expected("Good today", answer: "🙂", buttons: .values))
    }

    /// Today's value is saved, and says what counts when it doesn't (Q20). One that does needs no words under it.
    @Test func aValueTooLowToCountSaysWhatCounts() throws {
        let graded = makeHabit(.letterGrade)
        graded.lowestCounting = "B"
        let today = store.makeCheckIn(for: graded, on: today.date, type: .letterGrade, value: "C")
        #expect(
            try status(graded)
                == TodayStatus.expected(
                    "Graded C today", why: "Saved. B or better counts toward the target.", answer: "C", buttons: .values
                ))
        today.valueRaw = "B"
        #expect(try status(graded).why == nil)

        let mood = makeHabit(.sentimentEmoji)
        mood.lowestCounting = "😄"
        store.makeCheckIn(for: mood, on: self.today.date, type: .sentimentEmoji, value: "🙂")
        #expect(try status(mood).why == "Saved. Only Great counts toward the target.")
    }

    /// A grade or mood stored without its value, as an old check-in can be, is still a check-in, with nothing marked.
    @Test func anAnswerWithoutItsValueIsDone() throws {
        let graded = makeHabit(.letterGrade)
        store.makeCheckIn(for: graded, on: today.date, type: .letterGrade, value: "")
        #expect(try status(graded) == TodayStatus.expected("Done today", buttons: .values))
    }

    /// A day off says why under its words: taken, not one of the habit's days, or cooling down.
    @Test func aDayOffSaysWhy() throws {
        let taken = makeHabit(.success)
        store.makeCheckIn(for: taken, on: today.date, type: .dayOff, value: nil)
        #expect(
            try status(taken)
                == TodayStatus.expected("Day off today", why: "You took today off.", buttons: .checkInAndDayOptions))

        let weekdays = makeHabit(.success, activeDays: Array(1...5))
        store.makeCheckIn(for: weekdays, on: day(1), type: .success, value: nil)
        #expect(try status(weekdays).why == "Saturday isn't one of its days, so it's a day off.")

        let coolingDown = makeHabit(.success)
        coolingDown.checkInCooldownDays = 1
        store.makeCheckIn(for: coolingDown, on: day(5), type: .success, value: nil)
        #expect(try status(coolingDown).why == "Cooling down until tomorrow.")
    }

    /// Before the first check-in, today is open on a day the habit is active, and a day off on one it isn't, as on the
    /// grid. Today is a Saturday.
    @Test func todayBeforeTheFirstCheckIn() throws {
        let weekends = try status(makeHabit(.success, activeDays: [0, 6]))
        #expect(weekends.words == "Nothing yet today")
        #expect(weekends.why == nil)

        let weekdays = try status(makeHabit(.success, activeDays: Array(1...5)))
        #expect(weekdays.words == "Day off today")
        #expect(weekdays.why == "Saturday isn't one of its days, so it's a day off.")
        #expect(weekdays.buttons == .checkInAndDayOptions)
    }

    // MARK: - Delete

    @Test func theDeleteQuestionNamesWhatGoesWithTheHabit() {
        #expect(
            HabitDetailsWords.deleteMessage(checkIns: 284, reminders: 2)
                == "This also deletes its 284 check-ins and 2 reminders. It can't be undone.")
        #expect(
            HabitDetailsWords.deleteMessage(checkIns: 1, reminders: 1)
                == "This also deletes its 1 check-in and 1 reminder. It can't be undone.")
        #expect(
            HabitDetailsWords.deleteMessage(checkIns: 3, reminders: 0)
                == "This also deletes its 3 check-ins. It can't be undone.")
        #expect(
            HabitDetailsWords.deleteMessage(checkIns: 0, reminders: 2)
                == "This also deletes its 2 reminders. It can't be undone.")
        #expect(HabitDetailsWords.deleteMessage(checkIns: 0, reminders: 0) == "It can't be undone.")
    }

    /// The page counts the habit's own check-ins and reminders, for its All Check-Ins row and the delete question.
    @Test func theCountsAreTheHabitsOwn() throws {
        let habit = makeHabit(.success)
        let other = makeHabit(.success)
        store.makeCheckIn(for: habit, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(2), type: .dayOff, value: nil)
        store.makeCheckIn(for: other, on: day(2), type: .success, value: nil)
        store.context.insert(Reminder(habit: habit))
        store.context.insert(Reminder(habit: other))
        store.context.insert(Reminder(habit: other))
        try store.save()

        #expect(try store.context.checkedCount(CheckIn.all(of: habit)) == 2)
        #expect(try store.context.checkedCount(Reminder.all(of: habit)) == 1)
        #expect(try store.context.checkedCount(Reminder.all(of: other)) == 2)
    }

    // MARK: - The page's grid

    /// The page's grid reads its own habit's check-ins and no other's.
    @Test func thePagesGridReadsOneHabit() throws {
        let habit = makeHabit(.success)
        let other = makeHabit(.successOrFailure)
        store.makeCheckIn(for: habit, on: day(2), type: .success, value: nil)
        store.makeCheckIn(for: other, on: day(2), type: .successOrFailure, value: "✅")
        store.makeCheckIn(for: other, on: day(3), type: .successOrFailure, value: "✅")
        try store.save()

        let grid = HabitGridModel(calendar: calendar, only: habit, refreshReminders: {})
        var read: [CheckIn] = []
        grid.didRead = { checkIns, _ in read = checkIns }
        grid.load(habits: [habit], days: days, context: store.context)

        #expect(read.map(\.habit) == [habit])
        #expect(grid.report.row(for: habit).cell(2) == .done(1))
    }

    /// A plain weekday has no fill of its own, so the recent days show the card under them as the grid shows its own.
    @Test func aWeekdayShowsWhatIsUnderIt() {
        // Day 0 is a Sunday, and day 6, today, a Saturday.
        #expect(days.map(\.fill) == [.weekend, .plain, .shaded, .plain, .shaded, .plain, .today])
        #expect(GridDay.Fill.plain.color == .clear)
    }

    /// Checking in from the page counts at once, in the last 7 days and in its words.
    @Test func checkingInFromThePageCounts() throws {
        let habit = makeHabit(.success)
        try store.save()
        let grid = HabitGridModel(calendar: calendar, only: habit, refreshReminders: {})
        grid.load(habits: [habit], days: days, context: store.context)

        grid.checkIn(habit, on: today, value: CheckInType.success.doneValue, context: store.context)

        let row = grid.report.row(for: habit)
        #expect(row.progress == 1)
        #expect(
            TodayStatus(habit: habit, row: row, today: today, calendar: calendar).words == "Done today")
    }
}

extension TodayStatus {
    /// What the page should say, to hold against what it does.
    fileprivate static func expected(
        _ words: String, why: String? = nil, answer: String? = nil, buttons: Buttons
    ) -> TodayStatus {
        TodayStatus(words: words, why: why, answer: answer, buttons: buttons)
    }
}
