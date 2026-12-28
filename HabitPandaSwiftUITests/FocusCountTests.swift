import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// The count on Current Focus's tab: what's left in the time of day the walk is at, read from the store, so it's right
/// before the screen is ever opened and after a check-in anywhere else.
@Suite final class FocusCountTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Wednesday, so yesterday is a Tuesday.
    let today = Calendar.newYork.day(2026, 3, 11)
    let suite = "FocusCountTests.\(UUID())"
    let finished: MostRecentTimeWindowStore
    let morning: TimeWindow
    let evening: TimeWindow
    let count = FocusCount()

    init() throws {
        finished = MostRecentTimeWindowStore(defaults: try #require(UserDefaults(suiteName: suite)))
        morning = store.makeTimeWindow(name: "Morning", order: 0)
        evening = store.makeTimeWindow(name: "Evening", order: 1)
        for (name, windows) in [
            ("Meditate", [morning]), ("Stretch", [morning]), ("Drink water", [morning, evening]), ("Read", [evening]),
        ] {
            store.makeHabit(name: name).timeWindows = windows
        }
        try store.save()
    }

    deinit {
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
    }

    func finish(_ window: TimeWindow, daysAgo: Int = 0) throws {
        finished.markCompleted(
            timeWindowID: try #require(window.uuid), on: calendar.adding(days: -daysAgo, to: today), calendar: calendar)
    }

    func refresh() {
        count.refresh(today: today, calendar: calendar, finished: finished, context: store.context)
    }

    @Test func itIsWhatsLeftInTheTimeOfDayTheWalkIsAt() throws {
        try finish(evening, daysAgo: 1)
        refresh()
        #expect(count.left == 3)

        let meditate = try #require(try Habit.getAll(context: store.context).first { $0.name == "Meditate" })
        store.makeCheckIn(for: meditate, on: today, type: .success, value: nil)
        try store.save()
        refresh()
        #expect(count.left == 2)

        try finish(morning)
        refresh()
        #expect(count.left == 2)

        try finish(evening)
        refresh()
        #expect(count.left == 0)
    }

    /// The last answer on Current Focus finishes the morning, so the count is the evening's, on the screen and read from
    /// the store.
    @Test func aStopThatFinishesItselfLeavesTheNextOnesCount() throws {
        try finish(evening, daysAgo: 1)
        let habits = try Habit.getAll(context: store.context)
        let focus = CurrentFocusModel(
            calendar: calendar, store: finished, leaveAfter: .seconds(3600), refreshReminders: {})
        focus.load(timeWindows: [morning, evening], habits: habits, today: today, context: store.context)
        #expect(focus.left == 3)

        for habit in habits where habit.name != "Read" {
            focus.tap(habit, context: store.context)
        }

        #expect(focus.left == 0)
        focus.settle()
        // Drink water is due in the evening too, and has its answer.
        #expect(focus.left == 1)
        refresh()
        #expect(count.left == 1)
    }

    @Test func whileYesterdayIsWrappedUpItIsWhatsLeftOfThat() {
        refresh()
        #expect(count.left == 4)
    }

    /// Current Focus sets the count itself while it's in front, so a save there doesn't. A save anywhere else reads it: on
    /// All Habits, whatever Current Focus's tab has open, and on a habit's page on Current Focus's own tab.
    @Test func aSaveReadsTheCountUnlessCurrentFocusIsInFront() {
        #expect(!FocusCount.isRead(at: .saved, tab: .currentFocus, isFocusPathEmpty: true))
        #expect(FocusCount.isRead(at: .saved, tab: .currentFocus, isFocusPathEmpty: false))
        #expect(FocusCount.isRead(at: .saved, tab: .allHabits, isFocusPathEmpty: true))
        #expect(FocusCount.isRead(at: .saved, tab: .allHabits, isFocusPathEmpty: false))
    }

    /// As the tabs come up, and on a new day, it's read wherever the app is.
    @Test(arguments: [FocusCount.Moment.appeared, .newDay], [AppTab.allHabits, .currentFocus])
    func theStartAndANewDayAlwaysReadTheCount(moment: FocusCount.Moment, tab: AppTab) {
        for isFocusPathEmpty in [true, false] {
            #expect(FocusCount.isRead(at: moment, tab: tab, isFocusPathEmpty: isFocusPathEmpty))
        }
    }

    @Test func aReadThatFailsKeepsTheLastCount() throws {
        let broken = TestStore(onDisk: true)
        broken.makeHabit(name: "Meditate")
        broken.makeTimeWindow(name: "Morning", order: 0)
        try broken.save()
        count.show(3)
        try broken.breakFile()

        count.refresh(
            today: today, calendar: calendar, finished: finished, context: ModelContext(broken.container))

        #expect(count.left == 3)
    }
}
