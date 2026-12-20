import Foundation
import SwiftData

/// The app's data as it stands, for a feedback note (`FeedbackCapture`): enough to see what the grid and Current
/// Focus were showing and why, without the phone. Read at the moment of the capture.
enum FeedbackAppState {
    static func text(
        context: ModelContext, mostRecent: MostRecentTimeWindowStore.Entry?, now: Date, calendar: Calendar
    ) -> String {
        let today = calendar.startOfDay(for: now)
        let habits: [Habit]
        let timeWindows: [TimeWindow]
        let reminders: [Reminder]
        let checkInCount: Int
        let todays: [CheckIn]
        do {
            habits = try Habit.getAll(context: context)
            timeWindows = try TimeWindow.getAll(context: context)
            reminders = try Reminder.getAll(context: context)
            checkInCount = try context.checkedCount(FetchDescriptor<CheckIn>())
            todays = try CheckIn.onDay(today, calendar: calendar, context: context)
        } catch {
            // Its domain and code, without the row a store error can hold.
            let error = error as NSError
            return "## Data\nCouldn't read the store: \(error.domain) \(error.code)."
        }
        func day(_ date: Date) -> String {
            let weekday = DayOfWeek.Day(rawValue: calendar.component(.weekday, from: date) - 1)?.description ?? "?"
            return "\(weekday) "
                + date.formatted(Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day())
        }

        var lines = ["## Data"]
        lines.append(
            [
                count(habits.count, "habit"), count(checkInCount, "check-in"),
                count(reminders.count, "reminder") + " (\(reminders.count(where: \.isEnabled)) on)",
                count(timeWindows.count, "time window"),
            ].joined(separator: " · "))
        if let mostRecent {
            let window =
                timeWindows.first { $0.uuid == mostRecent.timeWindowID }?.displayName ?? "a window since removed"
            lines.append("Current Focus: \(window) finished, on \(day(mostRecent.date))")
        } else {
            lines.append("Current Focus: no window finished yet")
        }

        lines += ["", "## Habits, today \(day(today))"]
        for (index, habit) in habits.enumerated() {
            let checkedIn = todays.filter {
                $0.habit.persistentModelID == habit.persistentModelID
                    && calendar.isDate($0.checkInDate, inSameDayAs: today)
            }
            .map { [$0.typeRaw ?? "no type", $0.valueRaw ?? ""].filter { !$0.isEmpty }.joined(separator: " ") }
            let windows = habit.orderedTimeWindows.map(\.displayName)
            let cooldown = Int(habit.checkInCooldownDays ?? 0)
            lines.append(
                "\(index + 1). \(habit.name): "
                    + [
                        habit.checkInTypeRaw ?? "no type",
                        "\(habit.frequencyPerWeek) a week" + (habit.whatCounts.words.map { " (\($0))" } ?? ""),
                        days(habit.applicableDayIndexes),
                        windows.isEmpty ? "no window" : "windows " + windows.joined(separator: ", "),
                        "cooldown " + count(cooldown, "day"), "added \(day(habit.createdAt))",
                        "first check-in " + (habit.firstCheckInDate.map(day) ?? "none"),
                    ].joined(separator: ", ")
                    + ". Today: " + (habit.isPriority(on: today, calendar: calendar) ? "a priority, " : "")
                    + (checkedIn.isEmpty ? "none" : checkedIn.joined(separator: ", ")))
        }

        lines += ["", "## Time windows"]
        for (index, window) in timeWindows.enumerated() {
            lines.append("\(index + 1). \(window.displayName): \(days(window.applicableDayIndexes))")
        }
        return lines.joined(separator: "\n")
    }

    private static func days(_ indexes: [Int]) -> String {
        switch indexes.count {
        case 7: "every day"
        case 0: "no days"
        default: indexes.sorted().compactMap { DayOfWeek.Day(rawValue: $0)?.description }.joined(separator: " ")
        }
    }

    private static func count(_ number: Int, _ noun: String) -> String {
        "\(number) \(noun)\(number == 1 ? "" : "s")"
    }
}
