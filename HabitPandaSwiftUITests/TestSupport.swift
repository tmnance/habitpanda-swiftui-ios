import Foundation
import SwiftData

@testable import HabitPandaSwiftUI

extension Calendar {
    /// Gregorian in New York, so a test's days don't depend on the simulator's settings, and US daylight saving
    /// changes fall where a test can reach them (2026-03-08 and 2026-11-01).
    static let newYork: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()

    /// Midnight at the start of the given day.
    func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        date(from: DateComponents(year: year, month: month, day: day))!
    }

    func adding(days: Int, to date: Date) -> Date {
        self.date(byAdding: .day, value: days, to: date)!
    }
}

/// The app's schema on an in-memory SQLite store, one per test. Fetches run real SQL, so predicates meet SQL's NULL
/// rules as they do on the phone.
struct TestStore {
    let container: ModelContainer = {
        do {
            return try ModelContainer.habitPanda(isInMemory: true)
        } catch {
            fatalError("The test store didn't open: \(error)")
        }
    }()

    var context: ModelContext { container.mainContext }

    @discardableResult
    func makeHabit(name: String = "Habit", activeDays: [Int] = Array(0...6)) -> Habit {
        let habit = Habit(name: name, createdAt: Date(timeIntervalSinceReferenceDate: 0))
        habit.applicableDayIndexes = activeDays
        context.insert(habit)
        return habit
    }

    @discardableResult
    func makeTimeWindow(name: String, order: Int, activeDays: [Int] = Array(0...6)) -> TimeWindow {
        let timeWindow = TimeWindow(name: name, emoji: "🕐")
        timeWindow.order = Int32(order)
        timeWindow.applicableDayIndexes = activeDays
        context.insert(timeWindow)
        return timeWindow
    }

    @discardableResult
    func makeCheckIn(for habit: Habit, on date: Date, type: CheckInType?, value: String?) -> CheckIn {
        let checkIn = CheckIn(
            checkInDate: date, createdAt: date, habit: habit, typeRaw: type?.rawValue, valueRaw: value)
        context.insert(checkIn)
        habit.noteCheckIn(on: date)
        return checkIn
    }

    func save() throws {
        try context.save()
    }

    /// The store's check-ins, in the given order; only the habit's, with a habit.
    func checkIns(of habit: Habit? = nil, sortBy: [SortDescriptor<CheckIn>] = [SortDescriptor(\.checkInDate)]) throws
        -> [CheckIn]
    {
        guard let habitID = habit?.persistentModelID else {
            return try context.fetch(FetchDescriptor(sortBy: sortBy))
        }
        return try context.fetch(
            FetchDescriptor(predicate: #Predicate { $0.habit.persistentModelID == habitID }, sortBy: sortBy))
    }

    /// How many times the context saved while `action` ran, to check that one user action saves once.
    func saveCount(during action: () throws -> Void) rethrows -> Int {
        let saves = SaveCount()
        let observer = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: context,
            queue: nil
        ) { _ in
            // The main context saves on the main thread, and so posts there.
            MainActor.assumeIsolated { saves.value += 1 }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        try action()
        return saves.value
    }
}

private final class SaveCount {
    var value = 0
}
