//
//  Persistence.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import Foundation
import OSLog
import SwiftData

extension ModelContainer {
    /// The app's store, or nil when it won't open. The app then says so instead of starting, and nothing that needs
    /// the store runs. `AppDelegate` and `ReminderNotificationService`, which run outside the view tree, reach it here.
    static var app: ModelContainer? { appStore.container }

    private static let appStore = StoreOpener {
        let container = try habitPanda()
        let context = container.mainContext
        do {
            try TimeWindow.insertDefaultsIfNone(context: context)
        } catch {
            Logger.persistence.failure("Couldn't prepare the store", error)
        }
        return container
    }
}

/// Opens a store the first time it's asked for, and keeps it. An open that fails is tried again the next time, since
/// what stopped it may pass: the device out of space, or not yet unlocked since it started. A store that can't be
/// migrated to this build's schema fails every time.
final class StoreOpener {
    private let open: () throws -> ModelContainer
    private var opened: ModelContainer?

    init(open: @escaping () throws -> ModelContainer) {
        self.open = open
    }

    var container: ModelContainer? {
        if let opened { return opened }
        do {
            let container = try open()
            opened = container
            return container
        } catch {
            Logger.persistence.failure("The store didn't open", error)
            return nil
        }
    }
}

/// What a read of the app's data throws when the store isn't open; `ModelContainer.app` logged why.
struct StoreNotOpenError: LocalizedError {
    var errorDescription: String? { "HabitPanda's data couldn't be opened." }
}

extension ModelContext {
    /// Saves a user action's changes, once, at its end. If the save fails, the changes are rolled back, so the context
    /// holds nothing the store doesn't and the action can be tried again. The caller shows the error.
    nonisolated func saveAction() throws {
        do {
            try save()
        } catch {
            Logger.persistence.failure("A save failed and was rolled back", error)
            rollback()
            throw error
        }
    }

    /// `fetchCount`, except that a count that fails throws. SwiftData's returns `NSNotFound` instead when the store
    /// can't be read.
    nonisolated func checkedCount<Model: PersistentModel>(_ descriptor: FetchDescriptor<Model>) throws -> Int {
        let count = try fetchCount(descriptor)
        guard count != NSNotFound else { throw CocoaError(.fileReadUnknown) }
        return count
    }
}

extension TimeWindow {
    /// Morning, Afternoon and Evening, inserted only when there are no time windows at all: after that they are the
    /// owner's to edit, so they are never seeded again or matched by name.
    static func insertDefaultsIfNone(context: ModelContext) throws {
        guard try context.checkedCount(FetchDescriptor<TimeWindow>()) == 0 else { return }
        for (order, (name, emoji)) in [("Morning", "🌅"), ("Afternoon", "🌤️"), ("Evening", "🌙")].enumerated() {
            let timeWindow = TimeWindow(name: name, emoji: emoji)
            timeWindow.applicableDayIndexes = Array(0...6)
            timeWindow.order = Int32(order)
            context.insert(timeWindow)
        }
        try context.saveAction()
    }
}

// MARK: - Xcode preview content
extension ModelContainer {
    static let preview: ModelContainer = {
        let container: ModelContainer
        do {
            container = try habitPanda(isInMemory: true)
            try TimeWindow.insertDefaultsIfNone(context: container.mainContext)
        } catch {
            fatalError("The preview store didn't open: \(error)")
        }
        let context = container.mainContext
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today)!
        }
        func checkIn(_ habit: Habit, on checkInDay: Date, added: Date? = nil) {
            let day = Day(checkInDay, calendar: calendar)
            context.insert(CheckIn(day: day, createdAt: added ?? checkInDay, habit: habit, typeRaw: nil, valueRaw: nil))
            habit.noteCheckIn(on: day)
        }

        let timeWindows = (try? TimeWindow.getAll(context: context)) ?? []
        let morning = timeWindows.first { $0.name == "Morning" }
        let afternoon = timeWindows.first { $0.name == "Afternoon" }
        let evening = timeWindows.first { $0.name == "Evening" }

        func habit(
            _ name: String, picture: String? = nil, order: Int, perWeek: Int, type: CheckInType? = nil,
            days: DayOfWeek.WeekSubset?,
            cooldown: Int = 0, windows: [TimeWindow?] = [], checkInDays: [Int]
        ) -> Habit {
            let habit = Habit(name: name)
            habit.picture = picture
            habit.frequencyPerWeek = Int32(perWeek)
            habit.checkInTypeRaw = type?.rawValue
            habit.order = Int32(order)
            habit.applicableDayIndexes = days?.days.map(\.rawValue).sorted() ?? []
            habit.checkInCooldownDays = Int32(cooldown)
            habit.timeWindows = windows.compactMap { $0 }
            context.insert(habit)
            context.insert(TargetRecord(of: habit, from: nil))
            for offset in checkInDays {
                checkIn(habit, on: day(offset))
            }
            return habit
        }

        let habit1 = habit(
            "Test habit 1", picture: "📖", order: 0, perWeek: 5, type: .letterGrade, days: .weekends,
            windows: [morning, afternoon],
            checkInDays: [-15, -14, -12, -8, -4, -4, 0])
        habit1.why = "So the last thing I see at night isn't a screen."
        checkIn(habit1, on: day(-1), added: today)  // checked in today for yesterday
        for (hour, minute) in [(13, 15), (10, 45)] {
            let reminder = Reminder(habit: habit1)
            reminder.hour = Int32(hour)
            reminder.minute = Int32(minute)
            reminder.frequencyDays = Array(1...5)
            context.insert(reminder)
        }
        _ = habit(
            "Test habit 2", picture: "🏃", order: 1, perWeek: 2, days: .weekdays, windows: [afternoon],
            checkInDays: [-16])
        _ = habit("Test habit 3", picture: "🪴", order: 2, perWeek: 2, days: .weekends, checkInDays: [-16])
        _ = habit("Test habit 4", order: 3, perWeek: 2, days: .all, windows: [morning, evening], checkInDays: [-16])
        _ = habit("Test habit 5", picture: "🎸", order: 4, perWeek: 2, days: nil, cooldown: 1, checkInDays: [-2])

        do {
            try context.saveAction()
        } catch {
            fatalError("Couldn't save the preview data: \(error)")
        }
        return container
    }()
}

/// Rows from the preview store, for `#Preview`s. Here rather than on the models: the models are nonisolated, and the
/// preview store's context belongs to the main actor.
enum PreviewData {
    static var habit: Habit {
        (try? Habit.getAll(context: ModelContainer.preview.mainContext))![0]
    }

    static var checkIn: CheckIn {
        let habitID = habit.persistentModelID
        var descriptor = FetchDescriptor<CheckIn>(predicate: #Predicate { $0.habit.persistentModelID == habitID })
        descriptor.fetchLimit = 1
        return (try? ModelContainer.preview.mainContext.fetch(descriptor).first)!
    }

    static var reminder: Reminder {
        (try? Reminder.getAll(withLimit: 1, context: ModelContainer.preview.mainContext))![0]
    }

    static var timeWindow: TimeWindow {
        (try? TimeWindow.getAll(context: ModelContainer.preview.mainContext))![0]
    }
}
