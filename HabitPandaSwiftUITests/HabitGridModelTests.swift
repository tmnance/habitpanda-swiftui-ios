import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// What the grid's taps do: today checks in at once, a past day, a graded habit, or an answered pass or fail habit opens
/// the day's options, and each action can be undone from its toast.
@Suite struct HabitGridModelTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 3, 4), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork)
    let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})

    var today: GridDay { days[6] }
    var yesterday: GridDay { days[5] }

    func makeHabit(_ type: CheckInType) throws -> Habit {
        let habit = store.makeHabit()
        habit.checkInTypeRaw = type.rawValue
        try store.save()
        load()
        return habit
    }

    func load() {
        grid.load(habits: try! Habit.getAll(context: store.context), days: days, context: store.context)
    }

    func cell(_ habit: Habit, _ day: GridDay) -> GridReport.Cell {
        grid.report.row(for: habit).cell(day.offset)
    }

    @Test func theDaysRunThroughTodayAcrossDaylightSaving() {
        // 2026-03-08 is 23 hours long in New York.
        #expect(days.map(\.offset) == Array(0...6))
        #expect(days.map(\.date) == (4...10).map { calendar.day(2026, 3, $0) })
        #expect(days.filter(\.isToday).map(\.offset) == [6])
    }

    @Test(arguments: [(CheckInType.success, nil), (.successOrFailure, "✅")] as [(CheckInType, String?)])
    func tappingTodayChecksIn(type: CheckInType, value: String?) throws {
        let habit = try makeHabit(type)

        let saves = store.saveCount { grid.tap(habit, on: today, context: store.context) }

        #expect(saves == 1)
        #expect(grid.openDay == nil)
        #expect(cell(habit, today) == .done(1))
        let checkIn = try #require(try store.checkIns(of: habit).first)
        #expect(checkIn.day == today.day)
        #expect(checkIn.typeRaw == type.rawValue)
        #expect(checkIn.valueRaw == value)
    }

    /// A plain habit aiming above 7 a week can be done more than once a day, so a second tap is a second check-in.
    @Test(arguments: [8, 14]) func tappingTodayAgainAddsAnother(timesAWeek: Int) throws {
        let habit = try makeHabit(.success)
        habit.frequencyPerWeek = Int32(timesAWeek)
        grid.tap(habit, on: today, context: store.context)
        grid.tap(habit, on: today, context: store.context)
        #expect(cell(habit, today) == .done(2))
    }

    /// One aiming at 7 a week or fewer is done or not, so a second tap takes the check-in back, in one save, and its
    /// toast's Undo brings it back.
    @Test(arguments: [1, 7]) func tappingADoneTodayTakesItBack(timesAWeek: Int) throws {
        let habit = try makeHabit(.success)
        habit.frequencyPerWeek = Int32(timesAWeek)
        grid.tap(habit, on: today, context: store.context)
        let checkIn = try #require(try store.checkIns(of: habit).first)
        let added = checkIn.createdAt

        let saves = store.saveCount { grid.tap(habit, on: today, context: store.context) }

        #expect(saves == 1)
        #expect(grid.openDay == nil)
        // Its only check-in gone, the habit hasn't started: today is a ring again.
        #expect(cell(habit, today) == .beforeStart)
        #expect(try store.checkIns(of: habit).isEmpty)
        let toast = try #require(grid.toast)
        #expect(toast.title == "Removed")
        let undo = try #require(toast.undo)
        undo()
        #expect(cell(habit, today) == .done(1))
        #expect(try store.checkIns(of: habit).map(\.createdAt) == [added])
    }

    /// A day checked in twice before a second tap took one back is done, so the tap takes both back.
    @Test func tappingADayCheckedInTwiceTakesBothBack() throws {
        let habit = try makeHabit(.success)
        store.makeCheckIn(for: habit, on: today.date, type: .success, value: nil)
        store.makeCheckIn(for: habit, on: today.date, type: .success, value: nil)
        try store.save()
        load()

        grid.tap(habit, on: today, context: store.context)

        #expect(cell(habit, today) == .beforeStart)
        #expect(try store.checkIns(of: habit).isEmpty)
        let undo = try #require(grid.toast?.undo)
        undo()
        #expect(cell(habit, today) == .done(2))
    }

    /// Taking one back is today's tap, and Current Focus's: a past day still opens its options.
    @Test func tappingADonePastDayOpensIt() throws {
        let habit = try makeHabit(.success)
        store.makeCheckIn(for: habit, on: yesterday.date, type: .success, value: nil)
        try store.save()
        load()

        let saves = store.saveCount { grid.tap(habit, on: yesterday, context: store.context) }

        #expect(saves == 0)
        #expect(grid.openDay?.day == yesterday)
        #expect(cell(habit, yesterday) == .done(1))
    }

    /// A pass or fail habit's day holds one answer, so a second pass would change nothing: the tap opens the day, to
    /// change it.
    @Test(arguments: ["✅", "❌"]) func tappingAnAnsweredTodayOpensIt(answer: String) throws {
        let habit = try makeHabit(.successOrFailure)
        store.makeCheckIn(for: habit, on: today.date, type: .successOrFailure, value: answer)
        try store.save()
        load()

        let saves = store.saveCount { grid.tap(habit, on: today, context: store.context) }

        #expect(saves == 0)
        #expect(grid.openDay?.day == today)
        #expect(try store.checkIns(of: habit).map(\.value) == [answer])
    }

    /// A day off isn't an answer: the tap checks in, and ends it.
    @Test func tappingAPassOrFailHabitsDayOffChecksIn() throws {
        let habit = try makeHabit(.successOrFailure)
        store.makeCheckIn(for: habit, on: today.date, type: .dayOff, value: nil)
        try store.save()
        load()

        grid.tap(habit, on: today, context: store.context)

        #expect(grid.openDay == nil)
        #expect(cell(habit, today) == .done(1))
    }

    @Test func aPassReplacesTheDaysMissAndUndoBringsItBack() throws {
        let habit = try makeHabit(.successOrFailure)
        grid.checkIn(habit, on: today, value: "❌", context: store.context)
        grid.open(habit, on: today)

        grid.checkIn(habit, on: today, value: "✅", context: store.context)

        #expect(cell(habit, today) == .done(1))
        #expect(try store.checkIns(of: habit).map(\.value) == ["✅"])
        #expect(grid.toast?.title == "Checked In")
        #expect(grid.toast?.tone == .done)
        let undo = try #require(grid.toast?.undo)
        undo()
        #expect(cell(habit, today) == .missed(1))
        #expect(try store.checkIns(of: habit).map(\.value) == ["❌"])
    }

    @Test func aNewGradeReplacesTheDaysGrade() throws {
        let habit = try makeHabit(.letterGrade)
        grid.checkIn(habit, on: yesterday, value: "C", context: store.context)

        grid.checkIn(habit, on: yesterday, value: "B", context: store.context)

        #expect(cell(habit, yesterday) == .grade("B"))
        #expect(try store.checkIns(of: habit).map(\.value) == ["B"])
    }

    @Test(arguments: [CheckInType.success, .successOrFailure]) func tappingAPastDayOpensIt(type: CheckInType) throws {
        let habit = try makeHabit(type)
        grid.tap(habit, on: yesterday, context: store.context)
        #expect(grid.openDay?.day == yesterday)
        #expect(grid.openDay?.habit == habit)
        #expect(try store.checkIns().isEmpty)
    }

    @Test(arguments: [(CheckInType.letterGrade, "B"), (.sentimentEmoji, "🙂")])
    func aGradedHabitAsksForItsValueToday(type: CheckInType, value: String) throws {
        let habit = try makeHabit(type)
        grid.tap(habit, on: today, context: store.context)
        #expect(grid.openDay?.day == today)
        #expect(try store.checkIns().isEmpty)

        grid.checkIn(habit, on: today, value: value, context: store.context)

        #expect(grid.openDay == nil)
        #expect(cell(habit, today) == (type == .letterGrade ? .grade(value) : .mood(value)))
        #expect(grid.toast?.title == (type == .letterGrade ? value : "Good"))
        #expect(grid.toast?.mark == (type == .letterGrade ? .value(value) : .mood(.good, counts: true)))
    }

    @Test func undoInTheToastTakesTheCheckInBack() throws {
        let habit = try makeHabit(.success)
        grid.tap(habit, on: today, context: store.context)
        let undo = try #require(grid.toast?.undo)

        undo()

        #expect(try store.checkIns().isEmpty)
        #expect(habit.firstCheckInDay == nil)
        #expect(cell(habit, today) == .beforeStart)
    }

    /// Remove closes the day's options, as every action there does, so its Undo is on the grid.
    @Test func removingACheckInClosesTheDay() throws {
        let habit = try makeHabit(.success)
        grid.tap(habit, on: today, context: store.context)
        grid.open(habit, on: today)
        let checkIn = try #require(try store.checkIns(of: habit).first)

        grid.remove(checkIn, from: habit, context: store.context)

        #expect(grid.openDay == nil)
        #expect(grid.toast?.title == "Removed")
        #expect(grid.toast?.tone == .missed)
        // The grid's last day is today, whatever the clock says.
        #expect(grid.toast?.message == "\(habit.name), today")
        #expect(try store.checkIns().isEmpty)
        #expect(cell(habit, today) == .beforeStart)
    }

    /// Midnight with the app open: yesterday's column moves back one, and tapping the last one checks in today.
    @Test func aNewDayMovesTheColumnsAndKeepsTheOpenDate() throws {
        let habit = try makeHabit(.success)
        grid.tap(habit, on: today, context: store.context)
        grid.open(habit, on: today)
        let opened = try #require(grid.openDay)
        let tomorrow = calendar.day(2026, 3, 11)
        let nextDays = GridDay.days(from: calendar.day(2026, 3, 5), through: tomorrow, calendar: calendar)

        grid.load(habits: [habit], days: nextDays, context: store.context)

        #expect(grid.openDay?.id == opened.id)
        #expect(grid.openDay?.day == nextDays[5])
        #expect(grid.openDay?.day.date == today.date)
        #expect(cell(habit, nextDays[5]) == .done(1))
        grid.tap(habit, on: nextDays[6], context: store.context)
        #expect(try store.checkIns(of: habit).map(\.day) == [today.day, Day(tomorrow, calendar: calendar)])
    }

    @Test func aDateNoLongerShownCloses() throws {
        let habit = try makeHabit(.success)
        grid.open(habit, on: days[0])
        let nextDays = GridDay.days(
            from: calendar.day(2026, 3, 5), through: calendar.day(2026, 3, 11), calendar: calendar)

        grid.load(habits: [habit], days: nextDays, context: store.context)

        #expect(grid.openDay == nil)
    }

    @Test func removingFromTheDayCanBeUndone() throws {
        let habit = try makeHabit(.success)
        let checkIn = store.makeCheckIn(for: habit, on: yesterday.date, type: .success, value: nil)
        try store.save()
        load()
        grid.open(habit, on: yesterday)

        grid.remove(checkIn, from: habit, context: store.context)

        #expect(grid.openDay == nil)
        #expect(cell(habit, yesterday) != .done(1))
        let undo = try #require(grid.toast?.undo)
        undo()
        #expect(cell(habit, yesterday) == .done(1))
        #expect(try store.checkIns(of: habit).count == 1)
    }

    /// The options would cover the error.
    @Test func aFailedActionClosesTheDayAndSaysSo() throws {
        let habit = try makeHabit(.success)
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        // A new check-in whose habit is deleted in the same save, which fails it.
        store.makeCheckIn(for: doomed, on: today.date, type: .success, value: nil)
        store.context.delete(doomed)
        grid.open(habit, on: yesterday)

        grid.checkIn(habit, on: yesterday, value: nil, context: store.context)

        #expect(grid.openDay == nil)
        #expect(grid.toast?.title == "Couldn't Save")
        #expect(grid.toast?.tone == .error)
        #expect(grid.toast?.undo == nil)
        #expect(try store.checkIns().isEmpty)
    }

    @Test func aDayListsOnlyItsOwnCheckInsInTheOrderAdded() throws {
        let habit = try makeHabit(.success)
        let noon = calendar.date(byAdding: .hour, value: 12, to: yesterday.date)!
        let second = store.makeCheckIn(for: habit, on: yesterday.date, type: .success, value: nil)
        second.createdAt = calendar.adding(days: 2, to: noon)
        let first = store.makeCheckIn(for: habit, on: noon, type: .success, value: nil)
        store.makeCheckIn(for: habit, on: today.date, type: .success, value: nil)
        store.makeCheckIn(for: store.makeHabit(name: "Other"), on: yesterday.date, type: .success, value: nil)
        try store.save()

        let listed = try store.context.fetch(CheckIn.onDay(yesterday.day, of: habit))

        #expect(listed == [first, second])
    }

    /// The top of a day's options, in full and shortened for the accessibility sizes.
    @Test func aDayIsTitledFromToday() {
        #expect(today.title == "Today, Tuesday, March 10")
        #expect(yesterday.title == "Yesterday, Monday, March 9")
        #expect(days[0].title == "Wednesday, March 4")
        #expect(today.shortTitle == "Today, Tue, Mar 10")
        #expect(days[0].shortTitle == "Wed, Mar 4")
    }

    /// How the day's options list what was recorded, and the word under each mood, which VoiceOver reads.
    @Test func aCheckInIsNamedInWords() {
        #expect(CheckInType.success.name(of: nil) == "Done")
        #expect(CheckInType.successOrFailure.name(of: "✅") == "Done")
        #expect(CheckInType.successOrFailure.name(of: nil) == "Done")
        #expect(CheckInType.successOrFailure.name(of: "❌") == "Missed")
        #expect(CheckInType.dayOff.name(of: nil) == "Day Off")
        #expect(CheckInType.letterGrade.name(of: "B") == "B")
        #expect(CheckInType.letterGrade.name(of: nil) == "Done")
        #expect(
            CheckInType.sentimentEmoji.options.map { CheckInType.sentimentEmoji.name(of: $0) } == [
                "Great", "Good", "Okay", "Bad", "Awful",
            ])
        #expect(CheckInType.sentimentEmoji.name(of: nil) == "Done")
    }
}
