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

    /// A time of day at the top of the screen, on the line through the day.
    struct Stop: Equatable, Identifiable {
        nonisolated enum Standing: Equatable {
            /// Finished, by its last open habit's answer or by Finish Up. The clock has no part in it.
            case finished
            /// The one the walk through the day is at.
            case here
            case ahead
        }

        let id: PersistentIdentifier
        let name: String
        let emoji: String
        let standing: Standing
    }

    /// The time of day after this one, which is said above Finish Up.
    struct WhatsNext: Equatable {
        let emoji: String
        let title: String
        /// The habits due then, under the title. Nil with none.
        var habits: String?
    }

    private(set) var focus: Focus
    /// Every habit due in today's current window, in the habits' order, those with an answer among them. None while
    /// wrapping up yesterday, and once every window is finished.
    let due: [Habit]
    /// Where Finish Up goes: the window after the one shown today, or today's first after yesterday's. Nil when
    /// finishing ends the day.
    let next: TimeWindow?
    /// The names of the habits due in `next` that aren't in the list already, in the habits' order.
    private let dueNext: [String]
    /// Today's times of day, in order, as the top of the screen shows them. None while wrapping up yesterday, since
    /// today hasn't started, none on a day that has no times of day, and none with no habits. At most three.
    let stops: [Stop]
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

        /// The habits due in the window after the one shown, but for those shown already.
        func dueNext(in next: TimeWindow?, besides shown: [Habit]) -> [String] {
            guard let next else { return [] }
            let shown = Set(shown.map(\.persistentModelID))
            return Self.dueHabits(habits, in: [next], on: today, checkIns: checkIns, calendar: calendar).open
                .filter { !shown.contains($0.persistentModelID) }.map(\.name)
        }

        // A check-in today, from the grid or a reminder, says yesterday is over as much as finishing a window does.
        let todayDay = Day(today, calendar: calendar)
        let hasCheckInToday = checkIns.contains { $0.day == todayDay }
        if !anythingFinishedToday, !hasCheckInToday {
            let finishedYesterday = lastFinished.flatMap {
                calendar.isDate($0.day, inSameDayAs: yesterday) ? $0.window : nil
            }
            let leftYesterday = Self.windows(timeWindows, on: yesterday, after: finishedYesterday, calendar: calendar)
            let openYesterday = Self.dueHabits(
                habits, in: leftYesterday, on: yesterday, checkIns: checkIns, calendar: calendar
            ).open
            if let finishing = leftYesterday.last, !openYesterday.isEmpty {
                focus = .wrapUpYesterday(finishing: finishing, habits: openYesterday)
                due = []
                next = Self.active(timeWindows, on: today, calendar: calendar).first
                self.dueNext = dueNext(in: next, besides: openYesterday)
                stops = []
                return
            }
        }

        let leftToday = Self.windows(timeWindows, on: today, after: finishedToday, calendar: calendar)
        if let current = leftToday.first {
            let habits = Self.dueHabits(habits, in: [current], on: today, checkIns: checkIns, calendar: calendar)
            focus = .window(current, habits: habits.open)
            due = habits.all
            next = leftToday.dropFirst().first
            self.dueNext = dueNext(in: next, besides: habits.open)
        } else {
            focus = .done
            due = []
            next = nil
            self.dueNext = []
        }
        stops =
            habits.isEmpty
            ? []
            : Self.stops(Self.active(timeWindows, on: today, calendar: calendar), left: leftToday.count)
    }

    // MARK: - What it says

    /// The screen's name, for the top bar and VoiceOver: the time of day it's on, or yesterday.
    var title: String {
        switch focus {
        case .wrapUpYesterday: "Yesterday"
        case .window(let window, _): window.displayName
        case .done: "Today"
        }
    }

    /// The next time of day and what's due then. Nil when none is left after this one.
    var whatsNext: WhatsNext? {
        guard let next else { return nil }
        let isWithHabits = !dueNext.isEmpty
        return WhatsNext(
            emoji: next.displayEmoji, title: "\(next.displayName) is next\(isWithHabits ? ":" : ".")",
            habits: isWithHabits ? Self.namingTwo(dueNext) : nil)
    }

    /// The button's words: "Finish Up Afternoon", or on the day's last time of day, "End the Day". At the accessibility
    /// text sizes (`isShort`) the first leaves out which one, which is right above it. Nil once every one is finished.
    func finishWords(isShort: Bool = false) -> String? {
        guard let window else { return nil }
        if next == nil, !isForYesterday { return "End the Day" }
        return isShort ? "Finish Up" : "Finish Up \(isForYesterday ? "Yesterday" : window.displayName)"
    }

    /// "Read and Journal", or with more than two, "Read, Journal, and 2 more".
    static func namingTwo(_ names: [String]) -> String {
        let more = names.count - 2
        return (names.prefix(2) + (more > 0 ? ["\(more) more"] : [])).formatted(.list(type: .and))
    }

    /// "5 left", or "None left", under the screen's name.
    static func count(_ left: Int) -> String {
        left == 0 ? "None left" : "\(left) left"
    }

    /// The same under the stop the walk is at: "Now, 5 left".
    static func countNow(_ left: Int) -> String {
        "Now, \(left == 0 ? "none" : "\(left)") left"
    }

    /// The stops as VoiceOver reads them, one heading: "Afternoon, now, 5 left. Morning is finished. Evening is next."
    func spokenStops(left: Int) -> String {
        func names(_ standing: Stop.Standing) -> [String] {
            stops.filter { $0.standing == standing }.map(\.name)
        }
        let finished = names(.finished)
        let ahead = names(.ahead)
        var sentences = names(.here).map { "\($0), now, \(left == 0 ? "none" : "\(left)") left." }
        if !finished.isEmpty {
            sentences.append("\(finished.formatted(.list(type: .and))) \(finished.count == 1 ? "is" : "are") finished.")
        }
        if let next = ahead.first {
            sentences.append("\(next) is next.")
        }
        sentences += ahead.dropFirst().map { "\($0) comes after." }
        return sentences.joined(separator: " ")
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

    /// Whether the answer between `before` and this plan was the last its time of day was waiting for, so that one is
    /// finished. Yesterday goes on to today by itself once nothing is left in it.
    func clears(_ before: CurrentFocusPlan) -> Bool {
        window != nil && !isForYesterday && habits.isEmpty && !before.habits.isEmpty && today == before.today
            && showsTheSameWindow(as: before)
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

    /// What was finished last when `window` is the one the walk is at on `day`: the window before it that day, or else the
    /// last of the day before. Nil when none comes before it, and nothing counts as finished.
    static func lastFinish(
        before window: TimeWindow, on day: Date, timeWindows: [TimeWindow], calendar: Calendar
    ) -> MostRecentTimeWindowStore.Entry? {
        let day = calendar.startOfDay(for: day)
        if let previous = active(timeWindows, on: day, calendar: calendar).last(where: {
            ($0.order ?? 0) < (window.order ?? 0)
        }) {
            return previous.uuid.map { .init(date: day, timeWindowID: $0) }
        }
        guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: day),
            let last = active(timeWindows, on: dayBefore, calendar: calendar).last
        else { return nil }
        return last.uuid.map { .init(date: dayBefore, timeWindowID: $0) }
    }

    // MARK: - Building blocks

    /// The stops for the windows active today, the last `left` of them unfinished, and the first of those the one the
    /// walk is at. With more than three, the ones beside that one, and once all are finished the last three.
    private static func stops(_ active: [TimeWindow], left: Int) -> [Stop] {
        let now = active.count - left
        let first = max(0, min(now - 1, active.count - 3))
        return active.indices.dropFirst(first).prefix(3).map { index in
            let window = active[index]
            return Stop(
                id: window.persistentModelID, name: window.displayName, emoji: window.displayEmoji,
                standing: index < now ? .finished : index == now ? .here : .ahead)
        }
    }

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

    /// The habits due on `day` in these windows, in the habits' order: active that weekday, created by then, out of
    /// cooldown, and in one of the windows or in none. The open ones are those still to do, with no check-in that day (a
    /// day off counts).
    private static func dueHabits(
        _ habits: [Habit], in windows: [TimeWindow], on day: Date, checkIns: [CheckIn], calendar: Calendar
    ) -> (all: [Habit], open: [Habit]) {
        guard !windows.isEmpty else { return ([], []) }
        let thisDay = Day(day, calendar: calendar)
        var checkedInOnDay: Set<PersistentIdentifier> = []
        var lastBeforeDay: [PersistentIdentifier: Day] = [:]
        for checkIn in checkIns {
            let habitID = checkIn.habit.persistentModelID
            let checkInDay = checkIn.day
            if checkInDay == thisDay {
                checkedInOnDay.insert(habitID)
            } else if checkInDay < thisDay, checkIn.type != .dayOff {
                // A cooldown runs from the latest check-in that isn't a day off, as on the grid.
                lastBeforeDay[habitID] = max(checkInDay, lastBeforeDay[habitID] ?? checkInDay)
            }
        }

        let dayIndex = TimeWindow.dayIndex(for: day, calendar: calendar)
        let windowIDs = Set(windows.map(\.persistentModelID))
        let due = habits.filter { habit in
            if calendar.startOfDay(for: habit.createdAt) > day { return false }
            guard habit.isActiveOnDay(dayIndex) else { return false }
            let cooldownDays = Int(habit.checkInCooldownDays ?? 0)
            if cooldownDays > 0, let last = lastBeforeDay[habit.persistentModelID],
                last.days(to: thisDay) <= cooldownDays
            {
                return false
            }
            guard let habitWindows = habit.timeWindows, !habitWindows.isEmpty else {
                return true  // a habit with no window is due all day
            }
            return habitWindows.contains { windowIDs.contains($0.persistentModelID) }
        }
        return (due, due.filter { !checkedInOnDay.contains($0.persistentModelID) })
    }
}
