//
//  Habit.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import CoreData
import Foundation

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

    // MARK: - First check-in date
    // `firstCheckInDate` is the stored day of the habit's earliest check-in, of any type, so the grid knows where the
    // habit starts without a query. Check-ins are only ever added or deleted, and only through the writes below,
    // which keep it right; code that inserts check-ins another way (Admin, the seeders) calls `noteCheckIn(on:)`.

    /// Keeps `firstCheckInDate` the earliest day: call it for each check-in inserted.
    func noteCheckIn(on day: Date) {
        if firstCheckInDate.map({ day < $0 }) ?? true {
            firstCheckInDate = day
        }
    }

    /// The day of the habit's earliest check-in among those `remaining` matches, for after a delete. The predicate
    /// leaves out the deleted check-ins itself, since they are still in the store until the save.
    private func earliestCheckInDay(remaining: NSPredicate, context: NSManagedObjectContext) throws -> Date? {
        let request: NSFetchRequest<CheckIn> = CheckIn.fetchRequest()
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "habit == %@", self), remaining,
        ])
        request.sortDescriptors = [NSSortDescriptor(key: "checkInDate", ascending: true)]
        request.fetchLimit = 1
        return try context.fetch(request).first?.checkInDate
    }

    /// Fills in the first check-in date of each habit that has none, from its check-ins: once for a store from
    /// before the date was stored, and then only for habits never checked in. Run at launch; saves if it changed any.
    static func fillMissingFirstCheckInDates(context: NSManagedObjectContext) throws {
        let request: NSFetchRequest<Habit> = Habit.fetchRequest()
        request.predicate = NSPredicate(format: "firstCheckInDate == nil")
        for habit in try context.fetch(request) {
            habit.firstCheckInDate = try habit.earliestCheckInDay(remaining: NSPredicate(value: true), context: context)
        }
        try PersistenceController.save(context: context)
    }

    // MARK: - Writes
    // Each is one user action: it changes its rows and saves once. The caller shows the error and, after a check-in
    // or a deleted habit, refreshes the reminders' notifications.

    /// Deletes the habit's check-ins through the given day, or all of them with no day.
    func removeCheckIns(
        throughDate: Date? = nil,
        calendar: Calendar = .current,
        context: NSManagedObjectContext
    ) throws {
        guard let habitUUID = uuid else { return }
        let lastDay = throughDate.map { calendar.startOfDay(for: $0) }
        let checkInsToDelete = CheckIn.getAll(forHabitUUIDs: [habitUUID], toEndDate: lastDay, context: context)
        for checkIn in checkInsToDelete {
            context.delete(checkIn)
        }
        if let lastDay {
            if let first = firstCheckInDate, first <= lastDay {
                firstCheckInDate = try earliestCheckInDay(
                    remaining: NSPredicate(format: "checkInDate > %@", lastDay as NSDate), context: context)
            }
        } else {
            firstCheckInDate = nil
        }
        try PersistenceController.save(context: context)
    }

    /// Deletes the given check-ins of this habit.
    func deleteCheckIns(_ checkIns: [CheckIn], context: NSManagedObjectContext) throws {
        for checkIn in checkIns {
            context.delete(checkIn)
        }
        if let first = firstCheckInDate, checkIns.contains(where: { ($0.checkInDate ?? .distantFuture) <= first }) {
            firstCheckInDate = try earliestCheckInDay(
                remaining: NSPredicate(format: "NOT (SELF IN %@)", argumentArray: [checkIns]), context: context)
        }
        try PersistenceController.save(context: context)
    }

    /// Checks in for the day. Checking in ends that day's day off, so its day-off check-ins go in the same save.
    func addCheckIn(
        forDate date: Date,
        value: String? = nil,
        calendar: Calendar = .current,
        context: NSManagedObjectContext
    ) throws {
        let day = calendar.startOfDay(for: date)
        if checkInType != .dayOff {
            for dayOff in getCheckInsForDate(day, ofType: [.dayOff], context: context) {
                context.delete(dayOff)
            }
        }
        insertCheckIn(on: day, type: checkInType, value: value, context: context)
        try PersistenceController.save(context: context)
    }

    /// Snoozes the habit for the day.
    func addDayOffCheckIn(
        forDate date: Date,
        calendar: Calendar = .current,
        context: NSManagedObjectContext
    ) throws {
        insertCheckIn(on: calendar.startOfDay(for: date), type: .dayOff, value: nil, context: context)
        try PersistenceController.save(context: context)
    }

    private func insertCheckIn(on day: Date, type: CheckInType, value: String?, context: NSManagedObjectContext) {
        let checkIn = CheckIn(context: context)
        checkIn.createdAt = Date()
        checkIn.uuid = UUID()
        checkIn.habit = self
        checkIn.checkInDate = day
        checkIn.typeRaw = type.rawValue
        checkIn.valueRaw = value
        noteCheckIn(on: day)
    }

    /// Deletes the habit, with its check-ins and reminders, and closes the gap it leaves in the order.
    static func delete(_ habit: Habit, context: NSManagedObjectContext) throws {
        context.delete(habit)
        // A fetch leaves out objects deleted in the context, so this is every habit but the one deleted.
        let remaining = Habit.getAll(sortedBy: [("order", .asc), ("createdAt", .asc)], context: context)
        for (order, habit) in remaining.enumerated() {
            habit.order = Int32(order)
        }
        try PersistenceController.save(context: context)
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
