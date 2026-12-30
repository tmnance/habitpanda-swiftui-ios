import Foundation
import SwiftData
import Testing
import UserNotifications

@testable import HabitPandaSwiftUI

/// A habit tracked with a number: how an amount is stored, shown, and typed; what counts toward its target, an amount a
/// day or a weekly total; what the grid, details, the form, and a reminder do with one.
@Suite struct NumberHabitTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let english = Locale(identifier: "en_US")
    let german = Locale(identifier: "de_DE")
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 3, 4), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork)
    let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})

    var today: GridDay { days[6] }

    /// Sleep, 7 hours or more, 5 times a week; or Read, 100 pages a week.
    func makeHabit(
        _ rule: AmountRule = .orMore, amount: Double = 7, unit: String? = "hours", timesAWeek: Int = 5,
        quickAmounts: [Double]? = nil
    ) throws -> Habit {
        let habit = store.makeHabit(name: rule == .weeklyTotal ? "Read" : "Sleep")
        habit.checkInTypeRaw = CheckInType.number.rawValue
        habit.amount = amount
        habit.amountRule = rule.rawValue
        habit.unit = unit
        habit.frequencyPerWeek = Int32(timesAWeek)
        habit.quickAmounts = quickAmounts
        try store.save()
        grid.load(habits: [habit], days: days, context: store.context)
        return habit
    }

    /// The amounts recorded on the days shown, today last.
    func record(_ amounts: [Double?], for habit: Habit) throws {
        for (day, amount) in zip(days.suffix(amounts.count), amounts) {
            if let amount {
                store.makeCheckIn(for: habit, on: day.date, type: .number, value: Amount.stored(amount))
            }
        }
        try store.save()
        grid.load(habits: [habit], days: days, context: store.context)
    }

    // MARK: - An amount

    @Test func anAmountIsStoredWithAPeriodAndOnePlace() {
        #expect(Amount.stored(7.5) == "7.5")
        #expect(Amount.stored(20) == "20")
        #expect(Amount.stored(1234.56) == "1234.6")
        #expect(Amount.stored(0.04) == "0")
        #expect(Amount.read("7.5") == 7.5)
        #expect(Amount.read("") == nil)
        #expect(Amount.read("✅") == nil)
    }

    @Test func anAmountIsShownInTheIPhonesLanguage() {
        #expect(Amount.text(8412, locale: english) == "8,412")
        #expect(Amount.text(7.5, locale: english) == "7.5")
        #expect(Amount.text(7.5, locale: german) == "7,5")
        #expect(Amount.text(20, unit: "pages", locale: english) == "20 pages")
        #expect(Amount.text(20, unit: nil, locale: english) == "20")
        #expect(Amount.text(20, unit: "", locale: english) == "20")
    }

    /// A cell is 50 points wide.
    @Test func aCellShortensThousands() {
        #expect(Amount.short(999.9, locale: english) == "999.9")
        #expect(Amount.short(1000, locale: english) == "1k")
        #expect(Amount.short(8412, locale: english) == "8.4k")
        #expect(Amount.short(9999, locale: english) == "10k")
        #expect(Amount.short(12_345, locale: english) == "12k")
    }

    @Test func whatsTypedIsReadInTheIPhonesLanguage() {
        #expect(Amount.typed("7.5", locale: english) == 7.5)
        #expect(Amount.typed(" 7.5 hours", locale: english) == 7.5)
        #expect(Amount.typed("8,412", locale: english) == 8412)
        #expect(Amount.typed("7,5", locale: german) == 7.5)
        #expect(Amount.typed("7.25", locale: english) == 7.3)
        #expect(Amount.typed("0", locale: english) == 0)
        #expect(Amount.typed("lots", locale: english) == nil)
        #expect(Amount.typed("", locale: english) == nil)
        #expect(Amount.typed("-3", locale: english) == nil)
    }

    @Test func aFieldKeepsOnlyAnAmount() {
        #expect(Amount.cleaned("7.55", locale: english) == "7.5")
        #expect(Amount.cleaned("7.5.1", locale: english) == "7.5")
        #expect(Amount.cleaned("12a3", locale: english) == "123")
        #expect(Amount.cleaned(".5", locale: english) == "0.5")
        #expect(Amount.cleaned("007", locale: english) == "7")
        #expect(Amount.cleaned("12345678", locale: english) == "123456")
        #expect(Amount.cleaned("7,5", locale: german) == "7,5")
        #expect(Amount.field(7.5, locale: german) == "7,5")
        #expect(Amount.field(1234, locale: english) == "1234")
    }

    // MARK: - What counts

    @Test func anAmountADayCountsAtItOrMoreOrAtItOrFewer() {
        let more = WhatCounts(number: .init(amount: 7, rule: .orMore, unit: "hours"))
        #expect(more.counts(.number, value: "7"))
        #expect(!more.counts(.number, value: "6.5"))
        #expect(more.contribution(.number, value: "9") == 1)
        #expect(more.words == "7 hours or more")
        #expect(more.savedOnly == "Saved. 7 hours or more counts toward the target.")
        #expect(more.canBeTooLow)

        let fewer = WhatCounts(number: .init(amount: 2, rule: .orFewer, unit: "coffees"))
        #expect(fewer.counts(.number, value: "0"))
        #expect(fewer.counts(.number, value: "2"))
        #expect(!fewer.counts(.number, value: "3"))
        #expect(fewer.words == "2 coffees or fewer")
        #expect(!fewer.counts(.dayOff, value: nil))
    }

    /// Only amounts add up to a total: a check-in from before the habit was a number habit adds nothing.
    @Test func aWeeklyTotalAddsUpItsAmounts() {
        let total = WhatCounts(number: .init(amount: 100, rule: .weeklyTotal, unit: "pages"))
        #expect(total.contribution(.number, value: "12.5") == 12.5)
        #expect(total.contribution(.success, value: nil) == 0)
        #expect(total.contribution(.dayOff, value: nil) == 0)
        #expect(total.words == nil)
        #expect(!total.canBeTooLow)
    }

    @Test func theTargetSaysItsGoal() {
        let total = HabitTarget(
            whatCounts: WhatCounts(number: .init(amount: 100, rule: .weeklyTotal, unit: "pages")), timesAWeek: 3)
        #expect(total.goal == 100)
        #expect(total.progress(95) == "95 of 100 pages")
        #expect(total.timesAWeek == "100 pages a week")
        let sleep = HabitTarget(
            whatCounts: WhatCounts(number: .init(amount: 7, rule: .orMore, unit: "hours")), timesAWeek: 5)
        #expect(sleep.progress(4) == "4 of 5")
        #expect(sleep.timesAWeek == "5 times a week")
        #expect(sleep.perWeekWithWhatCounts == "5 a week, 7 hours or more")
        #expect(HabitTarget(whatCounts: WhatCounts(type: .success), timesAWeek: 1).timesAWeek == "1 time a week")
    }

    // MARK: - The grid

    /// Amounts with a decimal place can add up to a hair less than what the row shows: 10 of 0.1 is "1 of 1".
    @Test func aTargetIsMetAsItsShown() {
        let total = HabitTarget(
            whatCounts: WhatCounts(number: .init(amount: 1, rule: .weeklyTotal, unit: "hours")), timesAWeek: 5)
        let progress = Array(repeating: 0.1, count: 10).reduce(0, +)
        #expect(progress < 1)
        #expect(total.isMet(by: progress) && total.isMet(by: 1.5))
        #expect(!total.isMet(by: 0.9))
        let times = HabitTarget(whatCounts: WhatCounts(type: .success), timesAWeek: 5)
        #expect(!times.isMet(by: 4) && times.isMet(by: 5) && times.isMet(by: 6))
    }

    @Test func theGridShowsTheAmountAndCountsTheDaysThatReachIt() throws {
        let habit = try makeHabit()
        try record([6, 7.5, nil, 8, 6.5, 7, 7.5], for: habit)
        let row = grid.report.row(for: habit)
        #expect(row.cell(6) == .number(7.5, unit: "hours"))
        #expect(row.cell(6).spoken(isToday: true) == "7.5 hours")
        #expect(row.cell(2) == .empty)
        #expect(row.progress == 4)
        #expect(habit.target.progress(row.progress) == "4 of 5")
    }

    @Test func aWeeklyTotalsProgressIsItsAmountsAddedUp() throws {
        let habit = try makeHabit(.weeklyTotal, amount: 100, unit: "pages")
        try record([10, 20.5, nil, 30], for: habit)
        let row = grid.report.row(for: habit)
        #expect(row.progress == 60.5)
        #expect(habit.target.progress(row.progress) == "60.5 of 100 pages")
    }

    /// Picking or typing comes first, as for a grade.
    @Test func tappingTodayOpensItsOptions() throws {
        let habit = try makeHabit()
        let saves = store.saveCount { grid.tap(habit, on: today, context: store.context) }
        #expect(saves == 0)
        #expect(grid.openDay?.habit == habit)
        #expect(grid.openDay?.entersAmount == false)
        grid.open(habit, on: today, entersAmount: true)
        #expect(grid.openDay?.entersAmount == true)
    }

    /// A second amount on the same day replaces the first, and Undo brings it back.
    @Test func anAmountReplacesTheDaysAndUndoBringsItBack() throws {
        let habit = try makeHabit()
        grid.checkIn(habit, on: today, value: "6", context: store.context)
        grid.checkIn(habit, on: today, value: "7.5", context: store.context)
        #expect(try store.checkIns(of: habit).map(\.valueRaw) == ["7.5"])
        let toast = try #require(grid.toast)
        #expect(toast.title == "Checked In")
        #expect(toast.message.hasSuffix(": 7.5 hours"))
        let undo = try #require(toast.undo)
        undo()
        #expect(try store.checkIns(of: habit).map(\.valueRaw) == ["6"])
    }

    // MARK: - Details

    @Test func todaySaysTheAmountAndWhetherItCounts() throws {
        let habit = try makeHabit()
        try record([6.5], for: habit)
        let status = TodayStatus(
            habit: habit, row: grid.report.row(for: habit), today: today, calendar: calendar)
        #expect(status.words == "6.5 hours today")
        #expect(status.why == "Saved. 7 hours or more counts toward the target.")
        #expect(status.answer == "6.5")
        #expect(status.buttons == .amounts)

        grid.checkIn(habit, on: today, value: "7", context: store.context)
        let enough = TodayStatus(habit: habit, row: grid.report.row(for: habit), today: today, calendar: calendar)
        #expect(enough.why == nil)
    }

    @Test func eachQuickAmountShowsOnce() throws {
        let habit = try makeHabit(quickAmounts: [10, 20, 10, 30])
        #expect(habit.quickAmountList == [10, 20, 30])
        #expect(habit.name(of: .number, value: "7.5") == "7.5 hours")
        #expect(habit.name(of: .dayOff, value: nil) == "Day Off")
    }

    // MARK: - The form

    @Test func aNumberHabitNeedsAnAmount() {
        var form = HabitForm()
        form.values.name = "Read"
        form.type = .number
        #expect(form.missing == "Needs an amount")
        form.values.amount = "0"
        #expect(form.missing == nil, "0 or more only tracks")
        form.isWeeklyTotal = true
        #expect(form.missing == "Needs an amount", "a weekly total of 0 is no target")
        form.values.amount = "100"
        #expect(form.missing == nil)
        #expect(form.targetNotes.isEmpty)
        form.type = .success
        #expect(form.missing == nil)
    }

    /// Going to a weekly total and back keeps how a day's amount counted.
    @Test func aDaysRuleComesBackFromAWeeklyTotal() {
        var form = HabitForm()
        form.type = .number
        form.values.amountRule = .orFewer
        form.isWeeklyTotal = true
        #expect(form.values.amountRule == .weeklyTotal)
        form.isWeeklyTotal = false
        #expect(form.values.amountRule == .orFewer)
    }

    @Test func theFormSavesANumberHabitAndOpensItUnchanged() throws {
        var form = HabitForm()
        form.values.name = "Read"
        form.type = .number
        form.isWeeklyTotal = true
        form.values.amount = "100"
        form.values.unit = "  pages "
        form.values.quickAmounts = ["10", "", "20.5", "10"]
        #expect(form.amountWords == "pages a week")
        #expect(form.quickAmountsWords == "10, 20.5")

        let habit = try form.save(on: Day(2026, 3, 10), context: store.context)

        #expect(habit.checkInType == .number)
        #expect(habit.amount == 100)
        #expect(habit.amountRule == "weeklyTotal")
        #expect(habit.unit == "pages")
        #expect(habit.quickAmounts == [10, 20.5])
        #expect(habit.target.perWeek == "100 pages a week")
        #expect(!HabitForm(habit: habit).isChanged)
    }

    /// "Or more" is what a habit without the column has, so it's stored as nil.
    @Test func orMoreIsStoredAsNothing() throws {
        var form = HabitForm()
        form.values.name = "Sleep"
        form.type = .number
        form.values.amount = "7.5"
        let habit = try form.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.amountRule == nil)
        #expect(habit.whatCounts.words == "7.5 or more")
        #expect(habit.unit == nil)
        #expect(habit.quickAmounts == nil)
    }

    // MARK: - A reminder

    func remind(_ habit: Habit) throws -> ReminderNotificationID {
        let reminder = Reminder(habit: habit)
        reminder.hour = 21
        reminder.frequencyDays = Array(0...6)
        store.context.insert(reminder)
        try store.save()
        return ReminderNotificationID(
            reminderUUID: try #require(reminder.uuid), date: today.date, minutes: reminder.getTimeInMinutes(),
            calendar: calendar)
    }

    @Test func aReminderTakesATypedAmount() throws {
        let habit = try makeHabit()
        #expect(ReminderAnswer.offered(for: .number) == [.amount])
        #expect(ReminderAnswer.category(for: .number) == "habit.reminder.number")
        #expect(
            ReminderWords.body(for: habit, showsWhys: true)
                == "Time to check in. Your target is 5 times a week, 7 hours or more.")
        let id = try remind(habit)

        #expect(try ReminderAnswer.amount.record(for: id, typed: "7.5 hrs", calendar: calendar, context: store.context))

        let checkIn = try #require(try store.checkIns(of: habit).first)
        #expect(checkIn.type == .number)
        #expect(checkIn.valueRaw == "7.5")
        #expect(checkIn.day == today.day)
        // The day is settled: another answer records nothing.
        #expect(try !ReminderAnswer.amount.record(for: id, typed: "9", calendar: calendar, context: store.context))
    }

    /// Nothing is recorded, and the notification comes back saying why.
    @Test func aWordIsNotAnAmount() throws {
        let habit = try makeHabit(.weeklyTotal, amount: 100, unit: "pages")
        #expect(ReminderWords.body(for: habit, showsWhys: true) == "Time to check in. Your target is 100 pages a week.")
        let id = try remind(habit)
        #expect(throws: ReminderAnswer.NotAnAmount.self) {
            try ReminderAnswer.amount.record(for: id, typed: "lots", calendar: calendar, context: store.context)
        }
        #expect(try store.checkIns(of: habit).isEmpty)
        let request = UNNotificationRequest(identifier: id.identifier, content: UNNotificationContent(), trigger: nil)
        #expect(
            ReminderNotificationService.unsaved(request, isNotAnAmount: true).content.body
                == "That isn't a number, so it wasn't saved. Enter one, such as 7.5.")
    }
}
