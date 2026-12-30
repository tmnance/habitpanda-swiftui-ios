import Foundation
import SwiftData
import Testing
import UserNotifications

@testable import HabitPandaSwiftUI

/// Which notifications the reminders get: today's only until the day's check-ins are in, and enough days ahead to
/// keep firing while the app isn't opened.
@Suite struct ReminderScheduleTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Tuesday.
    let today = Calendar.newYork.day(2026, 3, 10)

    func time(_ hour: Int, _ minute: Int = 0, on day: Date? = nil) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day ?? today)!
    }

    func makeHabit(_ name: String = "Habit", target: Int = 7, activeDays: [Int] = Array(0...6)) -> Habit {
        let habit = store.makeHabit(name: name, activeDays: activeDays)
        habit.frequencyPerWeek = Int32(target)
        return habit
    }

    @discardableResult
    func remind(_ habit: Habit, at hour: Int, _ minute: Int = 0, on days: [Int] = Array(0...6)) -> Reminder {
        let reminder = Reminder(habit: habit)
        reminder.hour = Int32(hour)
        reminder.minute = Int32(minute)
        reminder.frequencyDays = days
        store.context.insert(reminder)
        return reminder
    }

    /// Builds the schedule as the service does, from its own fetches.
    func schedule(
        now: Date, limit: Int = Constants.Reminder.maxReminderNotificationCount,
        daysAhead: Int = Constants.Reminder.daysAhead
    ) throws -> [ReminderSchedule.Entry] {
        try store.save()
        return ReminderSchedule(
            reminders: try Reminder.getAll(context: store.context),
            todaysCheckIns: try CheckIn.onDay(Day(now, calendar: calendar), context: store.context),
            now: now, calendar: calendar, limit: limit, daysAhead: daysAhead
        ).entries
    }

    /// Today's entries in words: "8:00 Habit".
    func shownToday(now: Date) throws -> [String] {
        try schedule(now: now, daysAhead: 1).map { entry in
            let time = calendar.dateComponents([.hour, .minute], from: entry.date)
            return String(format: "%d:%02d %@", time.hour!, time.minute!, entry.reminder.habit.name)
        }
    }

    // MARK: - Days and times

    @Test func todayHasOnlyTheTimesStillToCome() throws {
        let habit = makeHabit()
        remind(habit, at: 20)
        remind(habit, at: 8)
        remind(habit, at: 12)
        #expect(try shownToday(now: time(12)) == ["20:00 Habit"])
        #expect(try shownToday(now: time(7, 59)) == ["8:00 Habit", "12:00 Habit", "20:00 Habit"])
    }

    /// They used to stop after a week.
    @Test func remindersReachFourWeeksAhead() throws {
        remind(makeHabit(), at: 9)
        let dates = try schedule(now: time(10)).map(\.date)
        #expect(dates == (1...27).map { time(9, on: calendar.adding(days: $0, to: today)) })
    }

    @Test func aReminderKeepsToItsDays() throws {
        // Mondays and Wednesdays.
        remind(makeHabit(), at: 9, on: [1, 3])
        let dates = try schedule(now: time(7), daysAhead: 9).map(\.date)
        #expect(dates == [11, 16, 18].map { time(9, on: calendar.day(2026, 3, $0)) })
    }

    @Test func theSoonestWinWhenThereAreTooMany() throws {
        let habit = makeHabit()
        for hour in 8...19 { remind(habit, at: hour) }
        let dates = try schedule(now: time(7), limit: 30).map(\.date)
        #expect(dates.count == 30)
        #expect(dates == dates.sorted())
        #expect(dates.last == time(13, on: calendar.day(2026, 3, 12)))
    }

    /// 2:30 doesn't exist in New York on 2026-03-08.
    @Test func aTimeSkippedByDaylightSavingStillFires() throws {
        remind(makeHabit(), at: 2, 30)
        let dates = try schedule(now: time(12, on: calendar.day(2026, 3, 7)), daysAhead: 3).map(\.date)
        #expect(dates == [time(3, on: calendar.day(2026, 3, 8)), time(2, 30, on: calendar.day(2026, 3, 9))])
    }

    // MARK: - Silenced by check-ins

    @Test(
        arguments: [(CheckInType.success, nil), (.successOrFailure, "✅"), (.successOrFailure, "❌"), (.dayOff, nil)]
            as [(CheckInType, String?)])
    func aCheckInSilencesTheRestOfItsDay(type: CheckInType, value: String?) throws {
        let habit = makeHabit("Done")
        let other = makeHabit("Other")
        for reminded in [habit, other] {
            remind(reminded, at: 9)
            remind(reminded, at: 20)
        }
        store.makeCheckIn(for: habit, on: today, type: type, value: value)

        #expect(try shownToday(now: time(7)) == ["9:00 Other", "20:00 Other"])
        // Tomorrow's are as they were.
        let tomorrow = try schedule(now: time(7), daysAhead: 2).filter { $0.date > time(23) }
        #expect(tomorrow.count == 4)
    }

    @Test func anotherDaysCheckInSilencesNothing() throws {
        let habit = makeHabit()
        remind(habit, at: 9)
        store.makeCheckIn(for: habit, on: calendar.adding(days: -1, to: today), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: calendar.adding(days: 1, to: today), type: .success, value: nil)
        #expect(try shownToday(now: time(7)) == ["9:00 Habit"])
    }

    @Test func aHabitAimedAboveSevenAWeekIsSilencedOnceTheDaysShareIsDone() throws {
        let habit = makeHabit(target: 14)
        remind(habit, at: 20)
        store.makeCheckIn(for: habit, on: today, type: .success, value: nil)
        #expect(try shownToday(now: time(7)) == ["20:00 Habit"])
        store.makeCheckIn(for: habit, on: today, type: .success, value: nil)
        #expect(try shownToday(now: time(7)) == [])
    }

    /// Its day holds one answer, so a target set above 7 before that was the limit still asks for one a day: two
    /// would never come, and the reminders would never stop.
    @Test(
        arguments: [
            (CheckInType.successOrFailure, "❌"), (.letterGrade, "C"), (.sentimentEmoji, "😐"),
        ] as [(CheckInType, String)])
    func aHabitWhoseDayHoldsOneAnswerIsSilencedByIt(type: CheckInType, value: String) throws {
        let habit = makeHabit(target: 14)
        habit.checkInTypeRaw = type.rawValue
        remind(habit, at: 20)
        #expect(ReminderSchedule.dailyShare(of: habit) == 1)
        store.makeCheckIn(for: habit, on: today, type: type, value: value)
        #expect(try shownToday(now: time(7)) == [])
    }

    @Test func aDayOffSilencesAnyTarget() throws {
        let habit = makeHabit(target: 21)
        remind(habit, at: 20)
        store.makeCheckIn(for: habit, on: today, type: .dayOff, value: nil)
        #expect(try shownToday(now: time(7)) == [])
    }

    @Test(arguments: [
        (1, 7, 1), (7, 7, 1), (7, 3, 1), (8, 7, 2), (14, 7, 2), (15, 7, 3), (10, 5, 2), (14, 0, 14),
    ])
    func theDaysShareIsTheTargetOverTheActiveDaysRoundedUp(target: Int, activeDays: Int, share: Int) {
        let habit = makeHabit(target: target, activeDays: Array(0..<activeDays))
        #expect(ReminderSchedule.dailyShare(of: habit) == share)
    }

    // MARK: - The request

    @Test func aRequestIsForOneDateAndFindsItsReminder() throws {
        let reminder = remind(makeHabit(), at: 9, 5)
        let entries = try schedule(now: time(7), daysAhead: 14)
        let requests = entries.compactMap {
            ReminderNotificationService.request(for: $0, showsWhys: false, calendar: calendar)
        }
        let uuid = try #require(reminder.uuid).uuidString

        let first = try #require(requests.first)
        #expect(first.identifier == "\(uuid).2026-03-10.545")
        #expect(first.content.userInfo["reminderUUID"] as? String == uuid)
        let trigger = try #require(first.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.repeats == false)
        let date = trigger.dateComponents
        #expect([date.year, date.month, date.day, date.hour, date.minute] == [2026, 3, 10, 9, 5])
        // Adding a request replaces the one with its identifier, so each day needs its own.
        #expect(Set(requests.map(\.identifier)).count == 14)
    }

    /// The system refuses a background refresh whose ID the app's Info.plist doesn't list.
    @Test func theBackgroundRefreshIsAllowed() {
        let allowed = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String]
        #expect(allowed == [ReminderNotificationService.backgroundRefreshID])
    }
}
