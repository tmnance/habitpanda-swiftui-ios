//
//  Habit.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import Foundation
import OSLog
import SwiftData

extension Habit {
    /// The order the grid and Current Focus list habits in.
    static let inOrder = [SortDescriptor(\Habit.order), SortDescriptor(\Habit.createdAt)]

    // MARK: - Computed Properties
    var applicableDayIndexes: [Int] {
        get {
            DayOfWeek.convertBitmaskToOffsets(Int(applicableDaysOfWeekBitmask ?? 0))
        }
        set {
            applicableDaysOfWeekBitmask = Int32(DayOfWeek.convertOffsetsToBitmask(newValue))
        }
    }

    var hasInactiveDaysOfWeek: Bool {
        return (applicableDaysOfWeekBitmask ?? 0) != (1 << 7) - 1
    }

    var checkInType: CheckInType {
        return CheckInType.getFromRawValue(checkInTypeRaw)
    }

    /// The habit's time windows in their order.
    var orderedTimeWindows: [TimeWindow] {
        (timeWindows ?? []).sorted { ($0.order ?? 0) < ($1.order ?? 0) }
    }

    // MARK: - Instance Methods
    func isActiveOnDay(_ dayIndex: Int) -> Bool {
        guard dayIndex >= 0 && dayIndex < 7 else { return false }
        return ((applicableDaysOfWeekBitmask ?? 0) & (1 << dayIndex)) != 0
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

    /// The day of the habit's earliest check-in from `day` on (from any day, with none), leaving out `deleted`: the
    /// check-ins this action is about to delete.
    private func earliestCheckInDay(
        from day: Date? = nil, leavingOut deleted: Set<PersistentIdentifier> = [], context: ModelContext
    ) throws -> Date? {
        let habitID = persistentModelID
        let start = day ?? .distantPast
        var descriptor = FetchDescriptor<CheckIn>(
            predicate: #Predicate { $0.habit.persistentModelID == habitID && $0.checkInDate >= start },
            sortBy: [SortDescriptor(\.checkInDate)])
        descriptor.fetchLimit = deleted.count + 1
        return try context.fetch(descriptor).first { !deleted.contains($0.persistentModelID) }?.checkInDate
    }

    /// Fills in the first check-in date of each habit that has none, from its check-ins: once for a store from
    /// before the date was stored, and then only for habits never checked in. Run at launch; saves if it changed any.
    static func fillMissingFirstCheckInDates(context: ModelContext) throws {
        let habits = try context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.firstCheckInDate == nil }))
        var changed = false
        for habit in habits {
            if let first = try habit.earliestCheckInDay(context: context) {
                habit.firstCheckInDate = first
                changed = true
            }
        }
        if changed {
            try context.saveAction()
        }
    }

    // MARK: - Writes
    // Each is one user action: it changes its rows and saves once. The caller shows the error and, after a check-in
    // or a deleted habit, refreshes the reminders' notifications.
    //
    // Two things keep a failure from leaving half an action behind. Each fetches what it needs before it changes
    // anything, so a failed fetch leaves no changes waiting for the next save. And each deletes object by object:
    // `ModelContext.delete(model:where:)` deletes the rows from the store at once, where a failed save can't roll
    // them back.

    /// Deletes the habit's check-ins through the given day, or all of them with no day, and returns how many. Through
    /// a day means before the next one starts, so a check-in saved at another hour of that day goes too, as the
    /// Check-ins tab counts it.
    @discardableResult
    func removeCheckIns(
        throughDate: Date? = nil,
        calendar: Calendar = .current,
        context: ModelContext
    ) throws -> Int {
        let habitID = persistentModelID
        let end: Date
        if let throughDate {
            let day = calendar.startOfDay(for: throughDate)
            end = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        } else {
            end = .distantFuture
        }
        let checkIns = try context.fetch(
            FetchDescriptor<CheckIn>(
                predicate: #Predicate { $0.habit.persistentModelID == habitID && $0.checkInDate < end }))
        let firstLeft = try earliestCheckInDay(from: end, context: context)
        for checkIn in checkIns {
            context.delete(checkIn)
        }
        if firstCheckInDate != firstLeft {
            firstCheckInDate = firstLeft
        }
        try context.saveAction()
        return checkIns.count
    }

    /// Deletes the given check-ins of this habit, and returns them as values for `restore(_:context:)`.
    @discardableResult
    func deleteCheckIns(_ checkIns: [CheckIn], context: ModelContext) throws -> Deleted {
        let deleted = Deleted(checkIns: checkIns.map(DeletedCheckIn.init))
        try deleteUnsaved(checkIns, context: context)
        try context.saveAction()
        return deleted
    }

    /// Brings back check-ins just deleted, as they were. Does nothing when the habit is gone too.
    func restore(_ deleted: Deleted, context: ModelContext) throws {
        guard modelContext != nil else { return }
        reinsert(deleted.checkIns, context: context)
        try context.saveAction()
    }

    private func deleteUnsaved(_ checkIns: [CheckIn], context: ModelContext) throws {
        var firstLeft = firstCheckInDate
        if let first = firstCheckInDate, checkIns.contains(where: { $0.checkInDate <= first }) {
            firstLeft = try earliestCheckInDay(
                leavingOut: Set(checkIns.map(\.persistentModelID)), context: context)
        }
        for checkIn in checkIns {
            context.delete(checkIn)
        }
        if firstCheckInDate != firstLeft {
            firstCheckInDate = firstLeft
        }
    }

    /// A deleted check-in's values, to bring it back as it was.
    fileprivate struct DeletedCheckIn {
        let day: Date
        let createdAt: Date
        let typeRaw: String?
        let valueRaw: String?
        let uuid: UUID?

        init(_ checkIn: CheckIn) {
            day = checkIn.checkInDate
            createdAt = checkIn.createdAt
            typeRaw = checkIn.typeRaw
            valueRaw = checkIn.valueRaw
            uuid = checkIn.uuid
        }
    }

    /// Check-ins just deleted, as values, since their rows are gone.
    struct Deleted {
        fileprivate let checkIns: [DeletedCheckIn]
    }

    /// A check-in or day off just added, with what undoing it takes.
    struct Added {
        fileprivate let checkIn: CheckIn
        /// The days off that checking in ended.
        fileprivate var endedDaysOff: [DeletedCheckIn] = []
    }

    private func reinsert(_ checkIns: [DeletedCheckIn], context: ModelContext) {
        for checkIn in checkIns {
            context.insert(
                CheckIn(
                    checkInDate: checkIn.day, createdAt: checkIn.createdAt, habit: self, typeRaw: checkIn.typeRaw,
                    valueRaw: checkIn.valueRaw, uuid: checkIn.uuid))
            noteCheckIn(on: checkIn.day)
        }
    }

    /// Undoes a check-in or day off just added, and brings back any day off it ended. Does nothing when the check-in
    /// is gone already, as when it was removed on another screen.
    func undo(_ added: Added, context: ModelContext) throws {
        guard added.checkIn.modelContext != nil else { return }
        try deleteUnsaved([added.checkIn], context: context)
        reinsert(added.endedDaysOff, context: context)
        try context.saveAction()
    }

    /// Checks in for the day. Checking in ends that day's day off, so its day-off check-ins go in the same save.
    @discardableResult
    func addCheckIn(
        forDate date: Date,
        value: String? = nil,
        calendar: Calendar = .current,
        context: ModelContext
    ) throws -> Added {
        let day = calendar.startOfDay(for: date)
        var endedDaysOff: [DeletedCheckIn] = []
        if checkInType != .dayOff, let nextDay = calendar.date(byAdding: .day, value: 1, to: day) {
            let habitID = persistentModelID
            let dayOff: String? = CheckInType.dayOff.rawValue
            let dayOffs = FetchDescriptor<CheckIn>(
                predicate: #Predicate {
                    $0.habit.persistentModelID == habitID && $0.typeRaw == dayOff && $0.checkInDate >= day
                        && $0.checkInDate < nextDay
                })
            for checkIn in try context.fetch(dayOffs) {
                endedDaysOff.append(DeletedCheckIn(checkIn))
                context.delete(checkIn)
            }
        }
        let checkIn = insertCheckIn(on: day, type: checkInType, value: value, context: context)
        try context.saveAction()
        return Added(checkIn: checkIn, endedDaysOff: endedDaysOff)
    }

    /// Snoozes the habit for the day.
    @discardableResult
    func addDayOffCheckIn(
        forDate date: Date,
        calendar: Calendar = .current,
        context: ModelContext
    ) throws -> Added {
        let checkIn = insertCheckIn(
            on: calendar.startOfDay(for: date), type: .dayOff, value: nil, context: context)
        try context.saveAction()
        return Added(checkIn: checkIn)
    }

    private func insertCheckIn(on day: Date, type: CheckInType, value: String?, context: ModelContext) -> CheckIn {
        let checkIn = CheckIn(checkInDate: day, habit: self, typeRaw: type.rawValue, valueRaw: value)
        context.insert(checkIn)
        noteCheckIn(on: day)
        return checkIn
    }

    /// Deletes the habit, with its check-ins and reminders, and closes the gap it leaves in the order. A habit
    /// doesn't list its check-ins, so they are fetched and deleted here; its reminders go with it by cascade.
    static func delete(_ habit: Habit, context: ModelContext) throws {
        let habitID = habit.persistentModelID
        let checkIns = try context.fetch(
            FetchDescriptor<CheckIn>(predicate: #Predicate { $0.habit.persistentModelID == habitID }))
        let remaining = try context.fetch(FetchDescriptor(sortBy: inOrder))
            .filter { $0.persistentModelID != habitID }
        for checkIn in checkIns {
            context.delete(checkIn)
        }
        context.delete(habit)
        for (order, habit) in remaining.enumerated() {
            habit.order = Int32(order)
        }
        try context.saveAction()
    }

    // MARK: - Static Methods
    static func getAll(sortBy: [SortDescriptor<Habit>] = inOrder, context: ModelContext) throws -> [Habit] {
        do {
            return try context.fetch(FetchDescriptor(sortBy: sortBy))
        } catch {
            Logger.persistence.failure("Couldn't fetch the habits", error)
            throw error
        }
    }

    static func getCount(context: ModelContext) throws -> Int {
        do {
            return try context.checkedCount(FetchDescriptor<Habit>())
        } catch {
            Logger.persistence.failure("Couldn't count the habits", error)
            throw error
        }
    }
}
