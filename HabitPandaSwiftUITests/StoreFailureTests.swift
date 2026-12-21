import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A store that won't open, or can't be read, is said to be so: the app doesn't stop, and nothing reads it as empty
/// and acts on that.
@Suite struct StoreFailureTests {
    let calendar = Calendar.newYork
    let today = Calendar.newYork.day(2026, 3, 10)

    // MARK: - Opening

    @Test func aFileThatIsntAStoreDoesntOpen() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "TestStores/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "HabitPandaSwiftUI.sqlite")
        try Data(repeating: 0x41, count: 8192).write(to: url)

        #expect(throws: (any Error).self) { try ModelContainer.habitPanda(url: url) }
    }

    @Test func theStoreIsOpenedAgainUntilItOpensAndThenKept() throws {
        var attempts = 0
        let opener = StoreOpener {
            attempts += 1
            guard attempts > 1 else { throw CocoaError(.fileReadNoPermission) }
            return try ModelContainer.habitPanda(isInMemory: true)
        }

        #expect(opener.container == nil)
        let opened = try #require(opener.container)
        #expect(opener.container === opened)
        #expect(attempts == 2)
    }

    // MARK: - Reading a damaged store

    /// A store on disk with a habit, a reminder, and today's check-in, whose file is then damaged.
    func brokenStore() throws -> (TestStore, Habit) {
        let store = TestStore(onDisk: true)
        let habit = store.makeHabit()
        let reminder = Reminder(habit: habit)
        reminder.hour = 20
        reminder.frequencyDays = Array(0...6)
        store.context.insert(reminder)
        store.makeCheckIn(for: habit, on: today, type: .success, value: nil)
        try store.save()
        try store.breakFile()
        return (store, habit)
    }

    @Test func readsOfADamagedStoreThrowRatherThanFindNothing() throws {
        let (store, habit) = try brokenStore()
        let context = store.context

        #expect(throws: (any Error).self) { try Habit.getAll(context: context) }
        #expect(throws: (any Error).self) { try Habit.getCount(context: context) }
        #expect(throws: (any Error).self) { try TimeWindow.getAll(context: context) }
        #expect(throws: (any Error).self) { try Reminder.getAll(context: context) }
        #expect(throws: (any Error).self) { try Reminder.get(withUUID: UUID(), context: context) }
        #expect(throws: (any Error).self) {
            try CheckIn.forGrid(from: Day(today, calendar: calendar), context: context)
        }
        #expect(throws: (any Error).self) { try CheckIn.onDay(Day(today, calendar: calendar), context: context) }
        #expect(throws: (any Error).self) { try CheckIn.history(of: habit, context: context) }
        #expect(throws: (any Error).self) { try CheckIn.days(of: habit, context: context) }
    }

    /// Scheduling removes every pending notification first, so an empty schedule would silence every reminder.
    @Test func noReminderScheduleIsBuiltFromADamagedStore() throws {
        let (store, _) = try brokenStore()
        #expect(throws: (any Error).self) {
            try ReminderNotificationService.schedule(context: store.context, now: today, calendar: calendar)
        }
    }

    /// A count that can't be made isn't zero, which would seed the time windows again.
    @Test func timeWindowsAreNotSeededWhenTheyCantBeCounted() throws {
        let (store, _) = try brokenStore()
        #expect(throws: (any Error).self) { try TimeWindow.insertDefaultsIfNone(context: store.context) }
        #expect(!store.context.hasChanges)
    }

    @Test func theGridKeepsWhatItShowedAndSaysSo() throws {
        let (store, habit) = try brokenStore()
        let days = GridDay.days(from: calendar.adding(days: -6, to: today), through: today, calendar: calendar)
        let grid = HabitGridModel(calendar: calendar, refreshReminders: {})
        // Loaded before the damage: rebuild the store for that.
        let healthy = TestStore()
        let shown = healthy.makeHabit()
        healthy.makeCheckIn(for: shown, on: today, type: .success, value: nil)
        try healthy.save()
        grid.load(habits: [shown], days: days, context: healthy.context)
        let before = grid.report.row(for: shown).cell(6)

        grid.load(habits: [habit], days: days, context: store.context)

        #expect(grid.toast?.title == "Couldn't Load")
        #expect(grid.toast?.tone == .error)
        #expect(grid.report.row(for: shown).cell(6) == before)

        // Nor does it take the days of another month, which habit details reads back to: the marks are still the ones
        // of the days before, so the page has to stay on them.
        let back = GridDay.days(from: calendar.adding(days: -60, to: today), through: today, calendar: calendar)
        #expect(!grid.load(habits: [habit], days: back, context: store.context))
        #expect(grid.report.dayCount == 7)
        #expect(grid.load(habits: [shown], days: back, context: healthy.context))
        #expect(grid.report.dayCount == 61)
    }

    @Test func aFeedbackNoteSaysTheStoreCouldntBeRead() throws {
        let (store, _) = try brokenStore()
        let text = FeedbackAppState.text(context: store.context, mostRecent: nil, now: today, calendar: calendar)
        #expect(text.hasPrefix("## Data\nCouldn't read the store: NSCocoaErrorDomain"))
    }
}
