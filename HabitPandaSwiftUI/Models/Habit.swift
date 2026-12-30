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

    /// The habit as it's named outside the app, such as in a notification's title: its picture, if it has one, a space,
    /// and its name. In the app the picture is drawn beside the name, never as part of its text.
    var nameWithPicture: String {
        HabitPicture.name(name, with: picture)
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

    /// The days the habit was one of that day's priorities, oldest first. Change them through `setPriority`.
    var priorityDays: [Day] {
        priorityDaysRaw?.compactMap { Day(stored: $0) } ?? []
    }

    /// Whether the habit is, or was, one of `day`'s priorities.
    func isPriority(on day: Day) -> Bool {
        priorityDays.contains(day)
    }

    /// Makes the habit one of `day`'s priorities, or takes it off them, in one save. The days before it stay as they
    /// are. Nothing is saved when it's so already.
    func setPriority(_ isPriority: Bool, on day: Day, context: ModelContext) throws {
        guard isPriority != self.isPriority(on: day) else { return }
        var days = priorityDays
        if isPriority {
            days.append(day)
            days.sort()
        } else {
            days.removeAll { $0 == day }
        }
        priorityDaysRaw = days.isEmpty ? nil : days.map(\.stored)
        try context.saveAction()
    }

    // MARK: - Set aside

    /// The day the habit was set aside, or nil for one that's on the grid.
    var setAsideDay: Day? { setAsideDayRaw.flatMap { Day(stored: $0) } }

    /// Whether the habit is set aside: off the grid and Current Focus, with no reminders and nothing from Apple Health, and
    /// all it recorded kept.
    var isSetAside: Bool { setAsideDayRaw != nil }

    /// Sets the habit aside, in one save. It keeps its place in the order, to come back to. The caller refreshes the
    /// notifications.
    func setAside(on day: Day, context: ModelContext) throws {
        setAsideDayRaw = day.stored
        try context.saveAction()
    }

    /// Brings the habit back to the grid, in one save. What Apple Health holds from while it was away stays out of it. The
    /// caller refreshes the notifications.
    func bringBack(today: Day, context: ModelContext) throws {
        setAsideDayRaw = nil
        if healthRuleRaw != nil { settleHealth(before: today) }
        try context.saveAction()
    }

    // MARK: - Apple Health

    /// Whether a habit tracked this way can check itself in: one that's done or not. A grade, a mood, or an amount is the
    /// owner's to give.
    var canCheckItselfIn: Bool { checkInType == .success || checkInType == .successOrFailure }

    /// When the habit checks itself in from Apple Health, or nil when it doesn't.
    var healthRule: HealthRule? { canCheckItselfIn ? healthRuleRaw.flatMap(HealthRule.init(stored:)) : nil }

    /// The days Apple Health is done with, oldest first.
    private(set) var healthDays: [Day] {
        get { healthDaysRaw?.compactMap { Day(stored: $0) } ?? [] }
        set { healthDaysRaw = newValue.isEmpty ? nil : newValue.sorted().map(\.stored) }
    }

    /// Leaves every day before today as it is, whatever Apple Health holds for it.
    private func settleHealth(before today: Day) {
        healthDays = (1..<HealthRule.daysRead).map { today.adding(days: -$0) } + healthDays.filter { $0 == today }
    }

    /// Sets when the habit checks itself in, from today on, in one save.
    func setHealthRule(_ rule: HealthRule, today: Day, context: ModelContext) throws {
        healthRuleRaw = rule.stored
        settleHealth(before: today)
        try context.saveAction()
    }

    /// A removed rule, to bring it back as it was.
    struct RemovedHealthRule {
        fileprivate let rule: String?
        fileprivate let days: [String]?
    }

    /// Stops the habit from checking itself in. What it recorded stays.
    @discardableResult
    func removeHealthRule(context: ModelContext) throws -> RemovedHealthRule {
        let removed = RemovedHealthRule(rule: healthRuleRaw, days: healthDaysRaw)
        healthRuleRaw = nil
        healthDaysRaw = nil
        try context.saveAction()
        return removed
    }

    /// Brings back a rule just removed. Does nothing when its habit is gone too.
    func restoreHealthRule(_ removed: RemovedHealthRule, context: ModelContext) throws {
        guard modelContext != nil else { return }
        healthRuleRaw = removed.rule
        healthDaysRaw = removed.days
        try context.saveAction()
    }

    /// Checks in each habit on the days that met its rule, in one save, and returns how many check-ins that made. A day
    /// checks in once: it's marked as done with, so a check-in taken back doesn't come again, and so is one that already
    /// had an answer of the owner's own, which stays.
    static func checkInFromHealth(_ found: [Day: HealthDay], today: Day, context: ModelContext) throws -> Int {
        let days = (0..<HealthRule.daysRead).map { today.adding(days: -$0) }.reversed()
        // Every read before any change, so a failed one leaves nothing waiting for the next save.
        var met: [(habit: Habit, day: Day, isOpen: Bool)] = []
        for habit in try onGrid(context: context) {
            guard let rule = habit.healthRule else { continue }
            let settled = habit.healthDays
            for day in days where !settled.contains(day) && found[day].map(rule.isMet(by:)) ?? false {
                met.append((habit, day, try context.checkedCount(CheckIn.onDay(day, of: habit)) == 0))
            }
        }
        guard !met.isEmpty else { return 0 }
        for (habit, day, isOpen) in met {
            if isOpen {
                let type = habit.checkInType
                habit.insertCheckIn(on: day, type: type, value: type.doneValue, source: .health, context: context)
            }
            // The days no longer read are let go.
            habit.healthDays = habit.healthDays.filter { days.contains($0) } + [day]
        }
        try context.saveAction()
        return met.count { $0.isOpen }
    }

    /// Takes back check-ins that came from Apple Health, of any habits, in one save. They don't come again.
    static func takeBackFromHealth(_ checkIns: [CheckIn], context: ModelContext) throws {
        let left = checkIns.filter { $0.modelContext != nil }
        for (_, ofHabit) in Dictionary(grouping: left, by: \.habit.persistentModelID) {
            try ofHabit.first?.habit.deleteUnsaved(ofHabit, context: context)
        }
        try context.saveAction()
    }

    // MARK: - First check-in day
    // `firstCheckInDay` is the stored day of the habit's earliest check-in, of any type, so the grid knows where the
    // habit starts without a query. Check-ins are only ever added or deleted, and only through the writes below,
    // which keep it right; code that inserts check-ins another way (Admin, the seeders) calls `noteCheckIn(on:)`.

    /// The day of the habit's earliest check-in, or nil when it has none.
    var firstCheckInDay: Day? {
        get { firstCheckInDayRaw.flatMap { Day(stored: $0) } }
        set { firstCheckInDayRaw = newValue?.stored }
    }

    /// Keeps `firstCheckInDay` the earliest day: call it for each check-in inserted.
    func noteCheckIn(on day: Day) {
        if firstCheckInDay.map({ day < $0 }) ?? true {
            firstCheckInDay = day
        }
    }

    /// The day of the habit's earliest check-in from `day` on (from any day, with none), leaving out `deleted`: the
    /// check-ins this action is about to delete.
    private func earliestCheckInDay(
        from day: Day? = nil, leavingOut deleted: Set<PersistentIdentifier> = [], context: ModelContext
    ) throws -> Day? {
        let habitID = persistentModelID
        let start = day?.stored ?? Day.beforeAll
        var descriptor = FetchDescriptor<CheckIn>(
            predicate: #Predicate { $0.habit.persistentModelID == habitID && $0.dayRaw >= start },
            sortBy: [SortDescriptor(\.dayRaw)])
        descriptor.fetchLimit = deleted.count + 1
        return try context.fetch(descriptor).first { !deleted.contains($0.persistentModelID) }?.day
    }

    // MARK: - Writes
    // Each is one user action: it changes its rows and saves once. The caller shows the error and, after a check-in
    // or a deleted habit, refreshes the reminders' notifications.
    //
    // Two things keep a failure from leaving half an action behind. Each fetches what it needs before it changes
    // anything, so a failed fetch leaves no changes waiting for the next save. And each deletes object by object:
    // `ModelContext.delete(model:where:)` deletes the rows from the store at once, where a failed save can't roll
    // them back.

    /// Deletes the habit's check-ins through the given day, that day included, or all of them with no day, and returns
    /// how many, as Delete Check-Ins counts them.
    @discardableResult
    func removeCheckIns(through lastDay: Day? = nil, context: ModelContext) throws -> Int {
        let habitID = persistentModelID
        let last = lastDay?.stored ?? Day.afterAll
        let checkIns = try context.fetch(
            FetchDescriptor<CheckIn>(
                predicate: #Predicate { $0.habit.persistentModelID == habitID && $0.dayRaw <= last }))
        let firstLeft = try lastDay.flatMap { try earliestCheckInDay(from: $0.adding(days: 1), context: context) }
        for checkIn in checkIns {
            context.delete(checkIn)
        }
        if firstCheckInDay != firstLeft {
            firstCheckInDay = firstLeft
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
        var firstLeft = firstCheckInDay
        if let first = firstCheckInDay, checkIns.contains(where: { $0.day <= first }) {
            firstLeft = try earliestCheckInDay(
                leavingOut: Set(checkIns.map(\.persistentModelID)), context: context)
        }
        for checkIn in checkIns {
            context.delete(checkIn)
        }
        if firstCheckInDay != firstLeft {
            firstCheckInDay = firstLeft
        }
    }

    /// A deleted check-in's values, to bring it back as it was.
    fileprivate struct DeletedCheckIn {
        let day: Day
        let createdAt: Date
        let typeRaw: String?
        let valueRaw: String?
        let uuid: UUID?
        let sourceRaw: String?

        init(_ checkIn: CheckIn) {
            day = checkIn.day
            createdAt = checkIn.createdAt
            typeRaw = checkIn.typeRaw
            valueRaw = checkIn.valueRaw
            uuid = checkIn.uuid
            sourceRaw = checkIn.sourceRaw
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

        /// How much it added toward the target: what it counts for, less what the answers it replaced did. Below 0 when
        /// they counted for more.
        func gain(_ whatCounts: WhatCounts) -> Double {
            let before = replaced.reduce(0) { sum, checkIn in
                let type = CheckInType.getFromRawValue(checkIn.typeRaw)
                return sum + whatCounts.contribution(type, value: checkIn.valueRaw)
            }
            let gain = whatCounts.contribution(checkIn.type, value: checkIn.value) - before
            // To a tenth, as amounts are stored: 0.3 less 0.1 isn't quite 0.2.
            return (gain * 10).rounded() / 10
        }
    }

    private func reinsert(_ checkIns: [DeletedCheckIn], context: ModelContext) {
        for checkIn in checkIns {
            context.insert(
                CheckIn(
                    day: checkIn.day, createdAt: checkIn.createdAt, habit: self, typeRaw: checkIn.typeRaw,
                    valueRaw: checkIn.valueRaw, uuid: checkIn.uuid, sourceRaw: checkIn.sourceRaw))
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
    func addCheckIn(on day: Day, value: String? = nil, context: ModelContext) throws -> Added {
        let type = checkInType
        let replacing = try context.fetch(CheckIn.onDay(day, of: self))
            .filter { type != .dayOff && (type.holdsOneAnswerADay || $0.type == .dayOff) }
        // The first check-in day needs no work: the new check-in is on the same day as any it replaces.
        for checkIn in replacing {
            context.delete(checkIn)
        }
        let checkIn = insertCheckIn(on: day, type: type, value: value, context: context)
        try context.saveAction()
        return Added(checkIn: checkIn, replaced: replacing.map(DeletedCheckIn.init))
    }

    /// Snoozes the habit for the day.
    @discardableResult
    func addDayOffCheckIn(on day: Day, context: ModelContext) throws -> Added {
        let checkIn = insertCheckIn(on: day, type: .dayOff, value: nil, context: context)
        try context.saveAction()
        return Added(checkIn: checkIn)
    }

    @discardableResult
    private func insertCheckIn(
        on day: Day, type: CheckInType, value: String?, source: CheckIn.Source? = nil, context: ModelContext
    ) -> CheckIn {
        let checkIn = CheckIn(
            day: day, habit: self, typeRaw: type.rawValue, valueRaw: value, sourceRaw: source?.rawValue)
        context.insert(checkIn)
        noteCheckIn(on: day)
        return checkIn
    }

    /// Deletes the habit, with its check-ins, target history, and reminders, and closes the gap it leaves in the order.
    /// A habit doesn't list its check-ins or its targets, so they are fetched and deleted here; its reminders go with it
    /// by cascade.
    static func delete(_ habit: Habit, context: ModelContext) throws {
        let habitID = habit.persistentModelID
        let checkIns = try context.fetch(
            FetchDescriptor<CheckIn>(predicate: #Predicate { $0.habit.persistentModelID == habitID }))
        let targets = try TargetRecord.all(of: habit, context: context)
        let remaining = try context.fetch(FetchDescriptor(sortBy: inOrder))
            .filter { $0.persistentModelID != habitID }
        for checkIn in checkIns {
            context.delete(checkIn)
        }
        for target in targets {
            context.delete(target)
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

    /// The ones that aren't set aside, in order: what the grid, Current Focus, the reminders, and Apple Health go by.
    static func onGrid(context: ModelContext) throws -> [Habit] {
        try getAll(context: context).filter { !$0.isSetAside }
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
