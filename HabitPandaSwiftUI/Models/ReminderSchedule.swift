import Foundation
import SwiftData

/// The notifications to schedule: the reminders', soonest first, and the one for today's priorities. Built from rows
/// already loaded; it doesn't fetch.
struct ReminderSchedule {
    struct Entry: Equatable {
        let reminder: Reminder
        let date: Date
    }

    let entries: [Entry]
    /// The evening's notification for today's priorities still open, or nil with none to send. It isn't one of the
    /// entries, so it doesn't count toward their limit.
    let nudge: PriorityNudge?

    /// - Parameters:
    ///   - reminders: in order of time, as `Reminder.byTime` sorts them.
    ///   - priorities: the habits that are priorities on the day of `now`, in the owner's order.
    ///   - todaysCheckIns: every habit's check-ins for the day of `now`.
    ///   - limit: how many to schedule at most, so the soonest win.
    ///   - daysAhead: how many days to fill, today included. Nothing is scheduled past them until the next refresh,
    ///     so it's how long the reminders last without one.
    init(
        reminders: [Reminder],
        priorities: [Habit] = [],
        todaysCheckIns: [CheckIn],
        now: Date,
        calendar: Calendar,
        limit: Int = Constants.Reminder.maxReminderNotificationCount,
        daysAhead: Int = Constants.Reminder.daysAhead
    ) {
        nudge = PriorityNudge(priorities: priorities, todaysCheckIns: todaysCheckIns, now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let checkIns = Dictionary(grouping: todaysCheckIns, by: \.habit.persistentModelID)
        let reminders = reminders.filter { $0.uuid != nil }

        var entries: [Entry] = []
        for dayOffset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            let weekday = DayOfWeek.convertWeekdayToOffset(calendar.component(.weekday, from: day))
            for reminder in reminders where reminder.isActiveOnDay(weekday) {
                guard
                    let date = calendar.date(
                        bySettingHour: Int(reminder.hour), minute: Int(reminder.minute), second: 0, of: day),
                    date > now
                else { continue }
                let habit = reminder.habit
                if dayOffset == 0, Self.isSettled(habit, by: checkIns[habit.persistentModelID] ?? []) { continue }
                entries.append(Entry(reminder: reminder, date: date))
            }
            if entries.count >= limit { break }
        }
        self.entries = Array(entries.prefix(limit))
    }

    /// Whether a day's check-ins leave nothing to remind about until the next day: a day off, or the day's share of
    /// check-ins. A miss counts, since the day has its answer.
    static func isSettled(_ habit: Habit, by checkIns: [CheckIn]) -> Bool {
        checkIns.contains { $0.type == .dayOff } || checkIns.count >= dailyShare(of: habit)
    }

    /// The same for a day whose check-ins aren't loaded.
    static func isSettled(_ habit: Habit, on day: Date, calendar: Calendar, context: ModelContext) throws -> Bool {
        isSettled(habit, by: try context.fetch(CheckIn.onDay(Day(day, calendar: calendar), of: habit)))
    }

    /// How many check-ins a day the habit's target asks for: one, up to 7 a week, and always for a habit whose day
    /// holds one answer, even with a target set above 7 before that was the limit. Above 7, the target spread over
    /// the habit's active days, rounded up.
    static func dailyShare(of habit: Habit) -> Int {
        let target = Int(habit.frequencyPerWeek)
        guard target > 7, !habit.checkInType.holdsOneAnswerADay else { return 1 }
        let activeDays = max(habit.applicableDayIndexes.count, 1)
        return (target + activeDays - 1) / activeDays
    }
}
