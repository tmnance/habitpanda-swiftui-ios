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

    /// A plain habit aiming at 7 a week or fewer is done or not each day, so a tap on today, once it's done, takes the
    /// check-in back. One aiming higher can be done several times a day, so its check-ins add up.
    var isDoneOrNot: Bool {
        checkInType == .success && frequencyPerWeek <= 7
    }

    /// What earns a grade or mood, in the owner's words, or nil when they left it out.
    func meaning(of value: String) -> String? {
        valueMeanings?[value]
    }

    /// Whether any value the habit offers has a line, which turns its values into rows where one is chosen.
    var hasMeanings: Bool {
        checkInType.asksForValue && checkInType.options.contains { meaning(of: $0) != nil }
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

    // MARK: - Priority

    /// Whether the habit is, or was, one of `day`'s priorities.
    func isPriority(on day: Date, calendar: Calendar) -> Bool {
        priorityDays?.contains { calendar.isDate($0, inSameDayAs: day) } ?? false
    }

    /// Makes the habit one of `day`'s priorities, or takes it off them, in one save. The days before it stay as they
    /// are. Nothing is saved when it's so already.
    func setPriority(_ isPriority: Bool, on day: Date, calendar: Calendar, context: ModelContext) throws {
        guard isPriority != self.isPriority(on: day, calendar: calendar) else { return }
        var days = priorityDays ?? []
        if isPriority {
            days.append(calendar.startOfDay(for: day))
            days.sort()
        } else {
            days.removeAll { calendar.isDate($0, inSameDayAs: day) }
        }
        priorityDays = days.isEmpty ? nil : days
        try context.saveAction()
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
    /// a day means before the next one starts, so a check-in saved at another hour of that day goes too, as Delete
    /// Check-Ins counts it.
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
        /// What checking in took from its day: a day off it ended, and the answers it replaced.
        fileprivate var replaced: [DeletedCheckIn] = []

        /// Whether the check-in took anything from its day, which Undo brings back.
        var replacedAny: Bool { !replaced.isEmpty }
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

    /// Undoes a check-in or day off just added, and brings back what it replaced. Does nothing when the check-in is
    /// gone already, as when it was removed on another screen.
    func undo(_ added: Added, context: ModelContext) throws {
        guard added.checkIn.modelContext != nil else { return }
        try deleteUnsaved([added.checkIn], context: context)
        reinsert(added.replaced, context: context)
        try context.saveAction()
    }

    /// Checks in for the day, in one save with what it replaces. Checking in ends that day's day off. A habit whose
    /// day holds one answer (a grade, a sentiment, or a pass or a miss) gets a new one: everything the day has goes,
    /// several check-ins too on a day from before a day held one. A plain habit's check-ins add up.
    @discardableResult
    func addCheckIn(
        forDate date: Date,
        value: String? = nil,
        calendar: Calendar = .current,
        context: ModelContext
    ) throws -> Added {
        let day = calendar.startOfDay(for: date)
        let type = checkInType
        let replacing = try context.fetch(CheckIn.onDay(day, of: self, calendar: calendar))
            .filter { type != .dayOff && (type.holdsOneAnswerADay || $0.type == .dayOff) }
        // The first check-in date needs no work: the new check-in is at the start of the day, so it comes no later
        // than any it replaces.
        for checkIn in replacing {
            context.delete(checkIn)
        }
        let checkIn = insertCheckIn(on: day, type: type, value: value, context: context)
        try context.saveAction()
        return Added(checkIn: checkIn, replaced: replacing.map(DeletedCheckIn.init))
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

    static func get(withUUID uuid: UUID, context: ModelContext) throws -> Habit? {
        var descriptor = FetchDescriptor<Habit>(predicate: #Predicate { $0.uuid == uuid })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            Logger.persistence.failure("Couldn't fetch the habit", error)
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
