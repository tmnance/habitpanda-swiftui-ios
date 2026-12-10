//
//  Persistence.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import CoreData

struct PersistenceController {
    static let shared = PersistenceController()

    static let preview: PersistenceController = {
        let result = PersistenceController(inMemory: true)

        let viewContext = result.container.viewContext

        result.insertInitialTimeWindows(context: viewContext)
        let timeWindows = TimeWindow.getAll(context: viewContext)
        let morningWindow = timeWindows.first(where: { $0.name == "Morning" })
        let afternoonWindow = timeWindows.first(where: { $0.name == "Afternoon" })
        let eveningWindow = timeWindows.first(where: { $0.name == "Evening" })

        let habit1 = Habit(context: viewContext)
        habit1.createdAt = Date()
        habit1.uuid = UUID()
        habit1.name = "Test habit 1"
        habit1.frequencyPerWeek = Int32(5)
        habit1.checkInTypeRaw = CheckInType.letterGrade.rawValue
        habit1.order = Int32(0)
        habit1.applicableDayIndexes = DayOfWeek.WeekSubset.weekends.days
            .map { $0.rawValue }
            .sorted()
        habit1.checkInCooldownDays = Int32(0)
        habit1.timeWindows = NSSet(array: [morningWindow, afternoonWindow].compactMap { $0 })

        for dateOffset in [-15, -14, -12, -8, -4, -4, 0] {
            let checkIn = CheckIn(context: viewContext)
            checkIn.createdAt = Calendar.current.date(
                byAdding: .day,
                value: dateOffset,
                to: Date()
            )!.stripTime()
            checkIn.uuid = UUID()
            checkIn.checkInDate = checkIn.createdAt
            checkIn.habit = habit1
        }

        let lateCheckIn = CheckIn(context: viewContext)
        lateCheckIn.createdAt = Date().stripTime()
        lateCheckIn.uuid = UUID()
        lateCheckIn.checkInDate = Calendar.current.date(
            byAdding: .day,
            value: -1,
            to: Date()
        )!.stripTime()
        lateCheckIn.habit = habit1

        let reminder1 = Reminder(context: viewContext)
        reminder1.createdAt = Date()
        reminder1.uuid = UUID()
        reminder1.habit = habit1
        reminder1.hour = Int32(13)
        reminder1.minute = Int32(15)
        reminder1.frequencyDays =
            Array(" XXXXX ").enumerated().filter { $0.1 != " " }.map { $0.0 }

        let reminder2 = Reminder(context: viewContext)
        reminder2.createdAt = Date()
        reminder2.uuid = UUID()
        reminder2.habit = habit1
        reminder2.hour = Int32(10)
        reminder2.minute = Int32(45)
        reminder2.frequencyDays =
            Array(" XXXXX ").enumerated().filter { $0.1 != " " }.map { $0.0 }

        let habit2 = Habit(context: viewContext)
        habit2.createdAt = Date()
        habit2.uuid = UUID()
        habit2.name = "Test habit 2"
        habit2.frequencyPerWeek = Int32(2)
        habit2.order = Int32(1)
        habit2.applicableDayIndexes = DayOfWeek.WeekSubset.weekdays.days
            .map { $0.rawValue }
            .sorted()
        habit2.checkInCooldownDays = Int32(0)
        habit2.timeWindows = NSSet(array: [afternoonWindow].compactMap { $0 })

        for dateOffset in [-16] {
            let checkIn = CheckIn(context: viewContext)
            checkIn.createdAt = Calendar.current.date(
                byAdding: .day,
                value: dateOffset,
                to: Date()
            )!.stripTime()
            checkIn.uuid = UUID()
            checkIn.checkInDate = checkIn.createdAt
            checkIn.habit = habit2
        }

        let habit3 = Habit(context: viewContext)
        habit3.createdAt = Date()
        habit3.uuid = UUID()
        habit3.name = "Test habit 3"
        habit3.frequencyPerWeek = Int32(2)
        habit3.order = Int32(2)
        habit3.applicableDayIndexes = DayOfWeek.WeekSubset.weekends.days
            .map { $0.rawValue }
            .sorted()
        habit3.checkInCooldownDays = Int32(0)

        for dateOffset in [-16] {
            let checkIn = CheckIn(context: viewContext)
            checkIn.createdAt = Calendar.current.date(
                byAdding: .day,
                value: dateOffset,
                to: Date()
            )!.stripTime()
            checkIn.uuid = UUID()
            checkIn.checkInDate = checkIn.createdAt
            checkIn.habit = habit3
        }

        let habit4 = Habit(context: viewContext)
        habit4.createdAt = Date()
        habit4.uuid = UUID()
        habit4.name = "Test habit 4"
        habit4.frequencyPerWeek = Int32(2)
        habit4.order = Int32(3)
        habit4.applicableDayIndexes = DayOfWeek.WeekSubset.all.days
            .map { $0.rawValue }
            .sorted()
        habit4.checkInCooldownDays = Int32(0)
        habit4.timeWindows = NSSet(array: [morningWindow, eveningWindow].compactMap { $0 })

        for dateOffset in [-16] {
            let checkIn = CheckIn(context: viewContext)
            checkIn.createdAt = Calendar.current.date(
                byAdding: .day,
                value: dateOffset,
                to: Date()
            )!.stripTime()
            checkIn.uuid = UUID()
            checkIn.checkInDate = checkIn.createdAt
            checkIn.habit = habit4
        }

        let habit5 = Habit(context: viewContext)
        habit5.createdAt = Date()
        habit5.uuid = UUID()
        habit5.name = "Test habit 5"
        habit5.frequencyPerWeek = Int32(2)
        habit5.order = Int32(4)
        habit5.applicableDayIndexes = []
        habit5.checkInCooldownDays = Int32(1)

        for dateOffset in [-2] {
            let checkIn = CheckIn(context: viewContext)
            checkIn.createdAt = Calendar.current.date(
                byAdding: .day,
                value: dateOffset,
                to: Date()
            )!.stripTime()
            checkIn.uuid = UUID()
            checkIn.checkInDate = checkIn.createdAt
            checkIn.habit = habit5
        }

        do {
            try PersistenceController.save(context: viewContext)
            try Habit.fillMissingFirstCheckInDates(context: viewContext)
        } catch {
            print(error.localizedDescription)
            // Replace this implementation with code to handle the error appropriately.
            // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }

        return result
    }()

    let container: NSPersistentContainer

    // Loaded once and shared by every container: if two containers each load their own copy, `Habit(context:)` can't
    // tell which copy's entity it is. The tests open a store each, beside the app's.
    private static let model: NSManagedObjectModel = {
        guard let url = Bundle.main.url(forResource: "HabitPandaSwiftUI", withExtension: "momd"),
            let model = NSManagedObjectModel(contentsOf: url)
        else {
            fatalError("HabitPandaSwiftUI.momd is missing from the app bundle")
        }
        return model
    }()

    /// Opens the app's store, or with `url` a store file elsewhere (the tests' fixture).
    init(inMemory: Bool = false, url: URL? = nil) {
        // Same name as before, so the store is still HabitPandaSwiftUI.sqlite.
        container = NSPersistentContainer(name: "HabitPandaSwiftUI", managedObjectModel: Self.model)
        let description = container.persistentStoreDescriptions.first!
        if inMemory {
            description.url = URL(fileURLWithPath: "/dev/null")
        } else if let url {
            description.url = url
        }
        // On for good. Once a store holds history, a Core Data build without this key opens it read-only and every
        // save fails. SwiftData records history on every save, so this is also what lets a Core Data build open the
        // store after a SwiftData build has (the port's rollback).
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.loadPersistentStores { _, error in
            if let error {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this
                // function in a shipping application, although it may be useful during development.
                //
                // Typical reasons for an error here include:
                // * The parent directory does not exist, cannot be created, or disallows writing.
                // * The persistent store is not accessible, due to permissions or data protection when the device is
                //   locked.
                // * The device is out of space.
                // * The store could not be migrated to the current model version.
                // Check the error message to determine what the actual problem was.
                fatalError(error.localizedDescription)
            }
        }
        if !inMemory {
            seedInitialDataIfNeeded()
            do {
                try Habit.fillMissingFirstCheckInDates(context: container.viewContext)
            } catch {
                print("Error filling in first check-in dates: \(error)")
            }
        }
    }

    /// Saves a user action's changes, once, at its end. If the save fails, the changes are rolled back, so the context
    /// holds nothing the store doesn't and the action can be tried again.
    static func save(context: NSManagedObjectContext) throws {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    // On the view context: the model classes are main-actor isolated, and three rows need no background work.
    private func seedInitialDataIfNeeded() {
        let context = container.viewContext
        let fetchRequest: NSFetchRequest<TimeWindow> = TimeWindow.fetchRequest()

        do {
            if try context.count(for: fetchRequest) == 0 {
                insertInitialTimeWindows(context: context)
            }
        } catch {
            print("Error checking existing data: \(error)")
        }
    }

    private func insertInitialTimeWindows(context: NSManagedObjectContext) {
        let defaultTimeWindows: [(name: String, emoji: String, dayIndexes: [Int], order: Int)] = [
            ("Morning", "🌅", Array(0...6), 0),
            ("Afternoon", "🌤️", Array(0...6), 1),
            ("Evening", "🌙", Array(0...6), 2),
        ]

        for timeWindowData in defaultTimeWindows {
            let timeWindow = TimeWindow(context: context)
            timeWindow.uuid = UUID()
            timeWindow.name = timeWindowData.name
            timeWindow.emoji = timeWindowData.emoji
            timeWindow.applicableDayIndexes = timeWindowData.dayIndexes
            timeWindow.order = Int32(timeWindowData.order)
        }

        do {
            try context.save()
            print("Initial data seeded successfully.")
        } catch {
            print("Error seeding initial data: \(error)")
        }
    }
}
