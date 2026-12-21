import Foundation
import SwiftData
import Testing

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

extension Day {
    /// A day written as a test reads it: `Day(2026, 3, 10)`.
    init(_ year: Int, _ month: Int, _ day: Int) {
        self.init(year: year, month: month, day: day)
    }
}

extension ModelContainer {
    /// Opens a store file as the app does, with the stage from version 5 reading each stored instant's day in
    /// `calendar`, as on a phone there, so a test's days don't depend on the simulator's time zone.
    static func habitPanda(url: URL, migratingIn calendar: Calendar) throws -> ModelContainer {
        try HabitPandaMigrationPlan.$calendar.withValue(calendar) { try habitPanda(url: url) }
    }
}

/// The app's schema on an in-memory SQLite store, one per test. Fetches run real SQL, so predicates meet SQL's NULL
/// rules as they do on the phone.
struct TestStore {
    let container: ModelContainer
    /// The store's file, for one on disk.
    let url: URL?

    /// In memory, unless the test needs a file to break (`breakFile()`).
    init(onDisk: Bool = false) {
        url =
            onDisk
            ? FileManager.default.temporaryDirectory.appending(
                path: "TestStores/\(UUID().uuidString)/HabitPandaSwiftUI.sqlite") : nil
        do {
            container = try ModelContainer.habitPanda(isInMemory: !onDisk, url: url)
        } catch {
            fatalError("The test store didn't open: \(error)")
        }
    }

    /// Overwrites the store's files under the open container, so that its next read fails, as on a damaged store.
    func breakFile() throws {
        let url = try #require(url)
        for suffix in ["", "-wal", "-shm"] {
            let file = URL(filePath: url.path(percentEncoded: false) + suffix)
            guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { continue }
            let handle = try FileHandle(forWritingTo: file)
            try handle.write(contentsOf: Data(repeating: 0x41, count: 65536))
            try handle.close()
        }
    }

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

    /// A check-in on the day `date` falls on in `calendar`, added at `date`.
    @discardableResult
    func makeCheckIn(
        for habit: Habit, on date: Date, type: CheckInType?, value: String?, calendar: Calendar = .newYork
    ) -> CheckIn {
        let day = Day(date, calendar: calendar)
        let checkIn = CheckIn(day: day, createdAt: date, habit: habit, typeRaw: type?.rawValue, valueRaw: value)
        context.insert(checkIn)
        habit.noteCheckIn(on: day)
        return checkIn
    }

    func save() throws {
        try context.save()
    }

    /// The store's check-ins, in the given order; only the habit's, with a habit.
    func checkIns(of habit: Habit? = nil, sortBy: [SortDescriptor<CheckIn>] = [SortDescriptor(\.dayRaw)]) throws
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
