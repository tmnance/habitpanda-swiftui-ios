import CoreData
import Foundation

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

/// A Core Data stack on an in-memory SQLite store, one per test. Fetches run real SQL, so predicates meet SQL's NULL
/// rules as they do on the phone.
struct TestStore {
    let controller = PersistenceController(inMemory: true)

    var context: NSManagedObjectContext { controller.container.viewContext }

    @discardableResult
    func makeHabit(name: String = "Habit", activeDays: [Int] = Array(0...6)) -> Habit {
        let habit = Habit(context: context)
        habit.uuid = UUID()
        habit.name = name
        habit.createdAt = Date(timeIntervalSinceReferenceDate: 0)
        habit.applicableDayIndexes = activeDays
        return habit
    }

    @discardableResult
    func makeTimeWindow(name: String, order: Int, activeDays: [Int] = Array(0...6)) -> TimeWindow {
        let timeWindow = TimeWindow(context: context)
        timeWindow.uuid = UUID()
        timeWindow.name = name
        timeWindow.emoji = "🕐"
        timeWindow.order = Int32(order)
        timeWindow.applicableDayIndexes = activeDays
        return timeWindow
    }

    @discardableResult
    func makeCheckIn(for habit: Habit, on date: Date, type: CheckInType?, value: String?) -> CheckIn {
        let checkIn = CheckIn(context: context)
        checkIn.uuid = UUID()
        checkIn.habit = habit
        checkIn.createdAt = date
        checkIn.checkInDate = date
        checkIn.typeRaw = type?.rawValue
        checkIn.valueRaw = value
        habit.noteCheckIn(on: date)
        return checkIn
    }

    func save() throws {
        try context.save()
    }

    /// How many times the context saved while `action` ran, to check that one user action saves once.
    func saveCount(during action: () throws -> Void) rethrows -> Int {
        let saves = SaveCount()
        let observer = NotificationCenter.default.addObserver(
            forName: NSManagedObjectContext.didSaveObjectsNotification,
            object: context,
            queue: nil
        ) { _ in
            // The view context saves on the main thread, and so posts there.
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
