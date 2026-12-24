import Combine
import Observation
import SwiftData
import SwiftUI

/// The count on Current Focus's tab: how many habits are left in the time of day it's on, yesterday's while that's being
/// wrapped up, and 0, which shows none, once every time of day is finished. It's the number the screen says. The screen
/// sets it while it's in front, and otherwise it's read from the store after each save, since a check-in anywhere can
/// change it. A class, so a new count draws only the tab bar again.
@Observable
final class FocusCount {
    private(set) var left = 0

    /// What the screen says.
    func show(_ left: Int) {
        guard left != self.left else { return }
        self.left = left
    }

    /// Reads the plan Current Focus would show now, whether or not it's been opened. A read that fails, which the read
    /// logs, keeps the last count.
    func refresh(
        today: Date = .today, calendar: Calendar = .autoupdatingCurrent, finished: MostRecentTimeWindowStore = .shared,
        context: ModelContext
    ) {
        do {
            let habits = try Habit.getAll(context: context)
            let start = CurrentFocusPlan.checkInsStart(habits: habits, today: today, calendar: calendar)
            let plan = CurrentFocusPlan(
                timeWindows: try TimeWindow.getAll(context: context), habits: habits,
                checkIns: try CheckIn.forGrid(from: Day(start, calendar: calendar), context: context),
                mostRecent: finished.getMostRecent(calendar: calendar), today: today, calendar: calendar)
            show(plan.habits.count)
        } catch {
            return
        }
    }
}

extension FocusCount {
    /// What can change the count.
    enum Moment: CaseIterable {
        /// The tabs came up.
        case appeared
        case newDay
        /// Something was saved, on any screen.
        case saved
    }

    /// Whether the count is read from the store then. Not after a save with Current Focus itself in front, with nothing
    /// open over it on its tab: a habit just checked in stays there a second, and the screen says how many are left. A
    /// habit's page opened there is in front of it.
    static func isRead(at moment: Moment, tab: AppTab, isFocusPathEmpty: Bool) -> Bool {
        switch moment {
        case .appeared, .newDay: true
        case .saved: tab != .currentFocus || !isFocusPathEmpty
        }
    }
}

extension View {
    /// Keeps the count right for as long as the tabs are up, reading it whenever Current Focus isn't the one to set it
    /// (`FocusCount.isRead`).
    func keepsFocusCount(_ count: FocusCount, router: Router) -> some View {
        modifier(FocusCountKeeper(count: count, router: router))
    }
}

private struct FocusCountKeeper: ViewModifier {
    @Environment(\.modelContext) private var modelContext

    let count: FocusCount
    let router: Router

    func body(content: Content) -> some View {
        content
            .onAppear { refresh(.appeared) }
            .onNewDay { refresh(.newDay) }
            // On the next turn of the main thread, so the action that saved is over.
            .onReceive(
                NotificationCenter.default.publisher(for: ModelContext.didSave, object: modelContext)
                    .receive(on: DispatchQueue.main)
            ) { _ in refresh(.saved) }
    }

    private func refresh(_ moment: FocusCount.Moment) {
        guard FocusCount.isRead(at: moment, tab: router.tab, isFocusPathEmpty: router.focusPath.isEmpty) else { return }
        count.refresh(context: modelContext)
    }
}
