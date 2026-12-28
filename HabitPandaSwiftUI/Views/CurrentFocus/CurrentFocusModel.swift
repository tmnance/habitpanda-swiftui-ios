import Observation
import SwiftData
import SwiftUI

/// Current Focus's state, and what its rows, its stops, and Finish Up do. Its check-ins, its rings, and the day's options
/// are the grid's: it has a `HabitGridModel` of its own, over the days it needs, the last 7 for progress and yesterday
/// less the longest cooldown for the plan, and builds the plan from the check-ins that one reads. A class, so the rows
/// hold one reference and the taps can be tested.
@Observable
final class CurrentFocusModel {
    let grid: HabitGridModel
    /// What the screen shows. For a moment after a check-in it also shows the habits just done, with their marks, so
    /// a quick second tap can't land on the habit that moves up into a done one's place.
    private(set) var plan: CurrentFocusPlan?
    /// The habits shown that are done and about to leave. A tap on one does nothing.
    private(set) var leaving: Set<PersistentIdentifier> = []
    /// The days the grid's model holds, through today.
    private(set) var days: [GridDay] = []

    /// What's true now, which `plan` becomes once the habits just done have left.
    @ObservationIgnored private var latest: CurrentFocusPlan?
    @ObservationIgnored private var timeWindows: [TimeWindow] = []
    @ObservationIgnored private var habits: [Habit] = []
    @ObservationIgnored private var checkIns: [CheckIn] = []
    /// What a load brought, kept until its check-ins are read, so a read that fails leaves the plan, its check-ins,
    /// and its days as they were.
    @ObservationIgnored private var loaded: (timeWindows: [TimeWindow], habits: [Habit], days: [GridDay])?
    /// The time of day the last answer finished, until the message about it is made.
    @ObservationIgnored private var clearing: HabitGridModel.Clearing?
    @ObservationIgnored private var settling: Task<Void, Never>?
    @ObservationIgnored private let store: MostRecentTimeWindowStore
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let leaveAfter: Duration

    /// `calendar` follows the phone to another time zone, as the grid's does.
    init(
        calendar: Calendar = .autoupdatingCurrent,
        store: MostRecentTimeWindowStore = .shared,
        leaveAfter: Duration = .seconds(1),
        refreshReminders: @escaping () -> Void = { ReminderNotificationService.refreshNotificationsForAllReminders() }
    ) {
        grid = HabitGridModel(calendar: calendar, refreshReminders: refreshReminders)
        self.calendar = calendar
        self.store = store
        self.leaveAfter = leaveAfter
        grid.didRead = { [weak self] checkIns, afterAdding in
            self?.read(checkIns, afterAdding: afterAdding)
        }
        grid.didClear = { [weak self] in
            defer { self?.clearing = nil }
            return self?.clearing
        }
    }

    /// Reads the check-ins and builds the plan: on appear, on a new day, and when the habits or time windows change.
    /// When the check-ins can't be read, the screen keeps what it showed and says so.
    func load(timeWindows: [TimeWindow], habits: [Habit], today: Date = .today, context: ModelContext) {
        let today = calendar.startOfDay(for: today)
        let weekAgo = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let start = min(weekAgo, CurrentFocusPlan.checkInsStart(habits: habits, today: today, calendar: calendar))
        let days = GridDay.days(from: start, through: today, calendar: calendar)
        loaded = (timeWindows, habits, days)
        grid.load(habits: habits, days: days, context: context)
    }

    private func read(_ checkIns: [CheckIn], afterAdding: Bool) {
        if let loaded {
            timeWindows = loaded.timeWindows
            habits = loaded.habits
            if days != loaded.days {
                days = loaded.days
            }
            self.loaded = nil
        }
        self.checkIns = checkIns
        clearing = afterAdding ? clearStop() : nil
        rebuild(holdingWhatsDone: afterAdding)
    }

    /// Finishes the time of day the walk is at when the answer just given here was the last it was waiting for, as Finish
    /// Up would. One answered elsewhere doesn't: nobody would see it said, so it waits with nothing left and Finish Up.
    private func clearStop() -> HabitGridModel.Clearing? {
        guard let latest, let fresh = freshPlan(), fresh.clears(latest), let window = fresh.window, let id = window.uuid
        else { return nil }
        let before = store.getMostRecent(calendar: calendar)
        store.markCompleted(timeWindowID: id, on: fresh.day, calendar: calendar)
        let stop = ClearedStop(
            name: window.displayName, habits: fresh.due, report: grid.report, offset: days.last?.offset ?? 0)
        // The check-in's own undo reads the check-ins again, which builds the plan.
        return .init(stop: stop) { [weak self] in
            guard let self else { return }
            store.restore(before, calendar: calendar)
        }
    }

    // MARK: - What it shows

    /// The column of the day shown: today, or yesterday while wrapping it up.
    var day: GridDay? {
        guard let plan else { return nil }
        return plan.isForYesterday ? days.dropLast().last : days.last
    }

    /// What to celebrate in the habit's row: only what was done on the day shown. The last check-in of yesterday moves the
    /// list on to today, where the same habit may be waiting, and its message is still up.
    func celebration(of habit: Habit) -> Celebration? {
        guard let day else { return nil }
        return grid.celebration(of: habit)?.on(day.day, in: .main)
    }

    /// How many habits are left in the window shown, not counting those just done.
    var left: Int {
        (plan?.habits.count ?? 0) - leaving.count
    }

    // MARK: - Taps

    /// A tap on a habit's ring checks it in on the day shown, yesterday's too; a grade or mood habit, or one already
    /// answered, opens the day's options.
    func tap(_ habit: Habit, context: ModelContext) {
        guard let day, !leaving.contains(habit.persistentModelID) else { return }
        grid.tap(habit, on: day, checksInAtOnce: true, context: context)
    }

    /// A hold on a habit's row opens the day's options.
    func open(_ habit: Habit) {
        guard let day, !leaving.contains(habit.persistentModelID) else { return }
        grid.open(habit, on: day)
    }

    /// Finishes the window shown and moves on, without asking, with Undo in its toast. The Undo puts back what was
    /// finished before, which isn't always one window back: wrapping up yesterday finishes all of yesterday at once.
    func finishUp() {
        guard let plan, let window = plan.window, let id = window.uuid else { return }
        let before = store.getMostRecent(calendar: calendar)
        // Its last habit's answer finished it already, and it's only still here for a moment: its message stays.
        guard before != .init(date: plan.day, timeWindowID: id) else {
            settle()
            return
        }
        store.markCompleted(timeWindowID: id, on: plan.day, calendar: calendar)
        rebuild(holdingWhatsDone: false)
        grid.toast = .done(
            "Finished Up", plan.isForYesterday ? "Yesterday" : window.displayName, undo: goingBack(to: before))
    }

    /// Makes a finished time of day the one the walk is at again, from its stop, at any time later that day. Only what's
    /// left in it shows, and it's finished again by an answer or by Finish Up, as before. The Undo puts back where the
    /// walk was.
    func goBack(to stop: CurrentFocusPlan.Stop) {
        guard stop.standing == .finished, let today = plan?.today,
            let window = timeWindows.first(where: { $0.persistentModelID == stop.id })
        else { return }
        let before = store.getMostRecent(calendar: calendar)
        let last = CurrentFocusPlan.lastFinish(before: window, on: today, timeWindows: timeWindows, calendar: calendar)
        store.restore(last, calendar: calendar)
        rebuild(holdingWhatsDone: false)
        grid.toast = .wentBack(to: window.displayName, left: left, undo: goingBack(to: before))
    }

    /// What a toast's Undo does: `before` is the last finish again.
    private func goingBack(to before: MostRecentTimeWindowStore.Entry?) -> () -> Void {
        { [weak self] in
            guard let self else { return }
            store.restore(before, calendar: calendar)
            rebuild(holdingWhatsDone: false)
        }
    }

    // MARK: - Building the plan

    /// The plan for the check-ins and the last finish as they are now. Nil before the first load.
    private func freshPlan() -> CurrentFocusPlan? {
        guard let today = days.last?.date else { return nil }
        return CurrentFocusPlan(
            timeWindows: timeWindows, habits: habits, checkIns: checkIns,
            mostRecent: store.getMostRecent(calendar: calendar), today: today, calendar: calendar)
    }

    /// After a check-in or a day off, the habits it took off the list stay shown for a moment, where they were. When
    /// it moved Current Focus on to another window, the whole window stays for that moment, every habit in it done.
    private func rebuild(holdingWhatsDone holds: Bool) {
        guard let fresh = freshPlan() else { return }
        latest = fresh
        guard holds, let shown = plan, !shown.habits.isEmpty else {
            show(fresh)
            return
        }
        if fresh.showsTheSameWindow(as: shown) {
            let freshIDs = Set(fresh.habits.map(\.persistentModelID))
            let done = Set(shown.habits.map(\.persistentModelID)).subtracting(freshIDs)
            guard !done.isEmpty else {
                show(fresh)
                return
            }
            leaving = done
            plan = fresh.listing(Self.inOrder(habits, keeping: freshIDs.union(done)))
        } else {
            leaving = Set(shown.habits.map(\.persistentModelID))
        }
        settling?.cancel()
        settling = Task { [weak self, leaveAfter] in
            try? await Task.sleep(for: leaveAfter)
            guard !Task.isCancelled else { return }
            self?.settle()
        }
    }

    /// The habits just done leave the list.
    func settle() {
        guard let latest else { return }
        show(latest)
    }

    private func show(_ plan: CurrentFocusPlan) {
        settling?.cancel()
        settling = nil
        self.plan = plan
        leaving = []
    }

    /// The habits whose IDs are `kept`, in the habits' order.
    static func inOrder(_ habits: [Habit], keeping kept: Set<PersistentIdentifier>) -> [Habit] {
        habits.filter { kept.contains($0.persistentModelID) }
    }

    /// Where VoiceOver goes when the habit it's on leaves the list: the habit that takes its place, or else the one
    /// before it. Nil when none is left.
    static func neighbor(
        of habit: PersistentIdentifier, in shown: [PersistentIdentifier], keeping kept: [PersistentIdentifier]
    ) -> PersistentIdentifier? {
        guard let index = shown.firstIndex(of: habit) else { return nil }
        let kept = Set(kept)
        return shown[(index + 1)...].first(where: kept.contains) ?? shown[..<index].last(where: kept.contains)
    }
}
