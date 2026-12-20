import Foundation
import SwiftData

/// What Current Focus shows, built from rows already loaded: the time windows and habits in order, the check-ins from
/// `checkInsStart` on, and the last window finished. It doesn't fetch.
struct CurrentFocusPlan {
    enum Focus {
        /// Today hasn't started (no window finished and no check-in or day off), and yesterday has windows left with
        /// habits still open in them. Finish completes the last of those windows, on yesterday.
        case wrapUpYesterday(finishing: TimeWindow, habits: [Habit])
        /// Today's current window: the first active one, or the next after the last finished today.
        case window(TimeWindow, habits: [Habit])
        /// No window is left today, or none is active today.
        case done
    }

    /// What Undo sets the last finished window to.
    enum Undo {
        case backTo(TimeWindow, on: Date)
        /// No window comes before the one being undone, today or the day before.
        case clear
    }

    private(set) var focus: Focus
    /// Undo Last Finish shows when a window was finished today and still exists.
    let canUndo: Bool
    /// Where Finish Up goes: the window after the one shown today, or today's first after yesterday's. Nil when
    /// finishing ends the day.
    let next: TimeWindow?
    let today: Date
    let yesterday: Date

    init(
        timeWindows: [TimeWindow],
        habits: [Habit],
        checkIns: [CheckIn],
        mostRecent: MostRecentTimeWindowStore.Entry?,
        today: Date,
        calendar: Calendar
    ) {
        let today = calendar.startOfDay(for: today)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        self.today = today
        self.yesterday = yesterday

        let lastFinished = mostRecent.flatMap { entry in
            timeWindows.first { $0.uuid == entry.timeWindowID }.map { (window: $0, day: entry.date) }
        }
        let finishedToday = lastFinished.flatMap { calendar.isDate($0.day, inSameDayAs: today) ? $0.window : nil }
        let anythingFinishedToday = mostRecent.map { calendar.isDate($0.date, inSameDayAs: today) } ?? false
        canUndo = finishedToday != nil

        // A check-in today, from the grid or a reminder, says yesterday is over as much as finishing a window does.
        let hasCheckInToday = checkIns.contains { calendar.isDate($0.checkInDate, inSameDayAs: today) }
        if !anythingFinishedToday, !hasCheckInToday {
            let finishedYesterday = lastFinished.flatMap {
                calendar.isDate($0.day, inSameDayAs: yesterday) ? $0.window : nil
            }
            let leftYesterday = Self.windows(timeWindows, on: yesterday, after: finishedYesterday, calendar: calendar)
            let openYesterday = Self.openHabits(
                habits, in: leftYesterday, on: yesterday, checkIns: checkIns, calendar: calendar)
            if let finishing = leftYesterday.last, !openYesterday.isEmpty {
                focus = .wrapUpYesterday(finishing: finishing, habits: openYesterday)
                next = Self.active(timeWindows, on: today, calendar: calendar).first
                return
            }
        }

        let leftToday = Self.windows(timeWindows, on: today, after: finishedToday, calendar: calendar)
        if let current = leftToday.first {
            focus = .window(
                current,
                habits: Self.openHabits(habits, in: [current], on: today, checkIns: checkIns, calendar: calendar))
            next = leftToday.dropFirst().first
        } else {
            focus = .done
            next = nil
        }
    }

    // MARK: - What it shows

    /// The habits left in the window shown, in the habits' order.
    var habits: [Habit] {
        switch focus {
        case .wrapUpYesterday(_, let habits), .window(_, let habits): habits
        case .done: []
        }
    }

    /// The window Finish Up finishes, nil when every window is.
    var window: TimeWindow? {
        switch focus {
        case .wrapUpYesterday(let window, _), .window(let window, _): window
        case .done: nil
        }
    }

    var isForYesterday: Bool {
        if case .wrapUpYesterday = focus { true } else { false }
    }

    /// The day the habits are checked in on.
    var day: Date { isForYesterday ? yesterday : today }

    /// Whether the other shows the same window on the same day, or is done too.
    func showsTheSameWindow(as other: CurrentFocusPlan) -> Bool {
        isForYesterday == other.isForYesterday && window?.persistentModelID == other.window?.persistentModelID
    }

    /// The same plan, listing `habits` in the window instead.
    func listing(_ habits: [Habit]) -> CurrentFocusPlan {
        var plan = self
        switch focus {
        case .wrapUpYesterday(let finishing, _): plan.focus = .wrapUpYesterday(finishing: finishing, habits: habits)
        case .window(let window, _): plan.focus = .window(window, habits: habits)
        case .done: break
        }
        return plan
    }

    /// The first day whose check-ins the plan reads: yesterday, less the longest cooldown, so a cooldown that started
    /// before yesterday still counts.
    static func checkInsStart(habits: [Habit], today: Date, calendar: Calendar) -> Date {
        let longestCooldown = habits.map { Int($0.checkInCooldownDays ?? 0) }.max() ?? 0
        let today = calendar.startOfDay(for: today)
        return calendar.date(byAdding: .day, value: -1 - longestCooldown, to: today) ?? today
    }

    /// Undo moves the last finished window back one: to the window before it that day, or else to the last window of
    /// the day before. Nil when that window no longer exists.
    static func undo(
        _ entry: MostRecentTimeWindowStore.Entry, timeWindows: [TimeWindow], calendar: Calendar
    ) -> Undo? {
        guard let finished = timeWindows.first(where: { $0.uuid == entry.timeWindowID }) else { return nil }
        let day = calendar.startOfDay(for: entry.date)
        if let previous = active(timeWindows, on: day, calendar: calendar).last(where: {
            ($0.order ?? 0) < (finished.order ?? 0)
        }) {
            return .backTo(previous, on: day)
        }
        if let dayBefore = calendar.date(byAdding: .day, value: -1, to: day),
            let last = active(timeWindows, on: dayBefore, calendar: calendar).last
        {
            return .backTo(last, on: dayBefore)
        }
        return .clear
    }

    // MARK: - Building blocks

    /// The windows active on `day`, in order.
    private static func active(_ timeWindows: [TimeWindow], on day: Date, calendar: Calendar) -> [TimeWindow] {
        timeWindows.filter { $0.isActive(on: day, calendar: calendar) }.sorted { ($0.order ?? 0) < ($1.order ?? 0) }
    }

    /// The windows active on `day` that come after `finished`, or all of them when nothing active that day was
    /// finished.
    private static func windows(
        _ timeWindows: [TimeWindow], on day: Date, after finished: TimeWindow?, calendar: Calendar
    ) -> [TimeWindow] {
        let active = active(timeWindows, on: day, calendar: calendar)
        guard let finished, active.contains(where: { $0.persistentModelID == finished.persistentModelID }) else {
            return active
        }
        return active.filter { ($0.order ?? 0) > (finished.order ?? 0) }
    }

    /// The habits still to do on `day` in these windows, in the habits' order: active that weekday, created by then,
    /// with no check-in that day (a day off counts), out of cooldown, and in one of the windows or in none.
    private static func openHabits(
        _ habits: [Habit], in windows: [TimeWindow], on day: Date, checkIns: [CheckIn], calendar: Calendar
    ) -> [Habit] {
        guard !windows.isEmpty else { return [] }
        var checkedInOnDay: Set<PersistentIdentifier> = []
        var lastBeforeDay: [PersistentIdentifier: Date] = [:]
        for checkIn in checkIns {
            let habitID = checkIn.habit.persistentModelID
            let checkInDay = calendar.startOfDay(for: checkIn.checkInDate)
            if checkInDay == day {
                checkedInOnDay.insert(habitID)
            } else if checkInDay < day, checkIn.type != .dayOff {
                // A cooldown runs from the latest check-in that isn't a day off, as on the grid.
                lastBeforeDay[habitID] = max(checkInDay, lastBeforeDay[habitID] ?? checkInDay)
            }
        }

        let dayIndex = TimeWindow.dayIndex(for: day, calendar: calendar)
        let windowIDs = Set(windows.map(\.persistentModelID))
        return habits.filter { habit in
            if calendar.startOfDay(for: habit.createdAt) > day { return false }
            guard habit.isActiveOnDay(dayIndex), !checkedInOnDay.contains(habit.persistentModelID) else { return false }
            let cooldownDays = Int(habit.checkInCooldownDays ?? 0)
            if cooldownDays > 0, let last = lastBeforeDay[habit.persistentModelID],
                let daysSince = calendar.dateComponents([.day], from: last, to: day).day,
                daysSince <= cooldownDays
            {
                return false
            }
            guard let habitWindows = habit.timeWindows, !habitWindows.isEmpty else {
                return true  // a habit with no window is due all day
            }
            return habitWindows.contains { windowIDs.contains($0.persistentModelID) }
        }
    }
}
