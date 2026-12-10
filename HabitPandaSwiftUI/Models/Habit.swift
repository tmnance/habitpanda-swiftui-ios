//
//  Habit.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import Foundation
import CoreData

extension Habit {
    // MARK: - Computed Properties
    var applicableDayIndexes: [Int] {
        get {
            DayOfWeek.convertBitmaskToOffsets(Int(self.applicableDaysOfWeekBitmask))
        }
        set {
            self.applicableDaysOfWeekBitmask = Int32(DayOfWeek.convertOffsetsToBitmask(newValue))
        }
    }

    var hasInactiveDaysOfWeek: Bool {
        return applicableDaysOfWeekBitmask != (1 << 7) - 1
    }

    var checkInType: CheckInType {
        return CheckInType.getFromRawValue(checkInTypeRaw)
    }

    // MARK: - Instance Methods
    func isActiveOnDay(_ dayIndex: Int) -> Bool {
        guard dayIndex >= 0 && dayIndex < 7 else { return false }
        return (applicableDaysOfWeekBitmask & (1 << dayIndex)) != 0
    }

    func getFirstCheckInDate() -> Date? {
        guard let context = managedObjectContext, let habitUUID = uuid else { return nil }
        let checkIns = CheckIn.getAll(
            sortedBy: [("checkInDate", .asc)],
            forHabitUUIDs: [habitUUID],
            withLimit: 1,
            context: context
        )
        return checkIns.first?.checkInDate?.stripTime()
    }

    func getLastCheckInDate() -> Date? {
        guard let context = managedObjectContext, let habitUUID = uuid else { return nil }
        let checkIns = CheckIn.getAll(
            sortedBy: [("checkInDate", .desc)],
            forHabitUUIDs: [habitUUID],
            withLimit: 1,
            context: context
        )
        return checkIns.first?.checkInDate?.stripTime()
    }

    func getCheckInCount(
        throughDate: Date? = nil,
        context: NSManagedObjectContext
    ) -> Int {
        guard let habitUUID = uuid else { return 0 }
        return CheckIn.getCount(
            forHabitUUIDs: [habitUUID],
            toEndDate: throughDate?.stripTime(),
            context: context
        )
    }

    func removeCheckIns(
        throughDate: Date? = nil,
        context: NSManagedObjectContext,
        completionHandler: ((Error?) -> Void)? = nil
    ) {
        guard let habitUUID = uuid else {
            completionHandler?(nil)
            return
        }
        do {
            try CheckIn.getAll(
                forHabitUUIDs: [habitUUID],
                toEndDate: throughDate?.stripTime(),
                context: context
            ).forEach { checkInToDelete in
                try PersistenceController.delete(checkInToDelete, context: context)
            }
            completionHandler?(nil)
        } catch {
            completionHandler?(error)
        }
    }

    func getCheckInsForDate(
        _ date: Date,
        ofType types: [CheckInType]? = nil,
        context: NSManagedObjectContext
    ) -> [CheckIn] {
        guard let habitUUID = uuid else { return [] }
        return CheckIn.getAll(
            forHabitUUIDs: [habitUUID],
            fromStartDate: date,
            toEndDate: date,
            ofType: types,
            context: context
        )
    }

    func addCheckIn(
        forDate date: Date,
        value: String? = nil,
        context: NSManagedObjectContext,
        completionHandler: ((Error?) -> Void)? = nil
    ) {
        let checkInToSave = CheckIn(context: context)

        checkInToSave.createdAt = Date()
        checkInToSave.uuid = UUID()
        checkInToSave.habit = self
        checkInToSave.checkInDate = date.stripTime()
        checkInToSave.typeRaw = checkInType.rawValue
        checkInToSave.valueRaw = value

        do {
            try PersistenceController.save(context: context)
            // remove any "day off" check ins for this day if we are doing anything
            if checkInType != .dayOff {
                removeDayOffCheckIns(forDate: date, context: context)
            }
            ReminderNotificationService.refreshNotificationsForAllReminders()
            completionHandler?(nil)
        } catch {
            completionHandler?(error)
        }
    }

    func addDayOffCheckIn(
        forDate date: Date,
        context: NSManagedObjectContext,
        completionHandler: ((Error?) -> Void)? = nil
    ) {
        let checkInToSave = CheckIn(context: context)

        checkInToSave.createdAt = Date()
        checkInToSave.uuid = UUID()
        checkInToSave.habit = self
        checkInToSave.checkInDate = date.stripTime()
        checkInToSave.typeRaw = CheckInType.dayOff.rawValue

        do {
            try PersistenceController.save(context: context)
            ReminderNotificationService.refreshNotificationsForAllReminders()
            completionHandler?(nil)
        } catch {
            completionHandler?(error)
        }
    }

    func removeDayOffCheckIns(
        forDate date: Date,
        context: NSManagedObjectContext
    ) {
        getCheckInsForDate(
            date,
            ofType: [.dayOff],
            context: context
        ).forEach { checkInToDelete in
            do {
                try PersistenceController.delete(checkInToDelete, context: context)
            } catch {
                print(error.localizedDescription)
            }
        }
    }

    // MARK: - Static Methods
    static func getAll(
        sortedBy sortKeys: [(String, Constants.SortDir)] = [("name", .asc)],
        context: NSManagedObjectContext
    ) -> [Habit] {
        var habits: [Habit] = []

        let request: NSFetchRequest<Habit> = Habit.fetchRequest()
        request.sortDescriptors = sortKeys.map {
            NSSortDescriptor(key: $0.0, ascending: $0.1 == Constants.SortDir.asc)
        }

        do {
            habits = try context.fetch(request)
        } catch {
            print("Error fetching data from context, \(error)")
        }

        return habits
    }

    static func getCount(context: NSManagedObjectContext) -> Int {
        let request: NSFetchRequest<Habit> = Habit.fetchRequest()
        var count = 0

        do {
            count = try context.count(for: request)
        } catch {
            print("Error fetching data from context, \(error)")
        }

        return count
    }

    static func fixHabitOrder(context: NSManagedObjectContext) {
        let habits = Habit.getAll(
            sortedBy: [("order", .asc), ("createdAt", .asc)],
            context: context
        )
        guard habits.count > 0 else { return }

        var order = 0

        habits.forEach { habit in
            let habitToSave = habit
            habitToSave.order = Int32(order)
            order += 1
        }

        do {
            try PersistenceController.save(context: context)
        } catch {
            print(error.localizedDescription)
        }
    }
}


// MARK: - Xcode Preview Content
extension Habit {
    static var example: Habit {
        let context = PersistenceController.preview.container.viewContext

        let request: NSFetchRequest<Habit> = Habit.fetchRequest()
        request.sortDescriptors = [("order", Constants.SortDir.asc)].map {
            NSSortDescriptor(key: $0.0, ascending: $0.1 == Constants.SortDir.asc)
        }
        request.fetchLimit = 1

        let results = try? context.fetch(request)
        if let first = results?.first {
            return first
        }
        let fallback = Habit(context: context)
        fallback.uuid = UUID()
        fallback.name = "Sample Habit"
        fallback.frequencyPerWeek = 3
        fallback.createdAt = Date()
        return fallback
    }
}
