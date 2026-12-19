//
//  Reminder.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/9/22.
//

import Foundation
import OSLog
import SwiftData

extension Reminder {
    /// The order a habit's reminders are listed and scheduled in: by time of day.
    static let byTime = [SortDescriptor(\Reminder.hour), SortDescriptor(\Reminder.minute)]

    /// Every reminder of the habit, to count before deleting it.
    static func all(of habit: Habit) -> FetchDescriptor<Reminder> {
        let habitID = habit.persistentModelID
        return FetchDescriptor<Reminder>(predicate: #Predicate { $0.habit.persistentModelID == habitID })
    }

    // MARK: - Computed Properties
    var frequencyDays: [Int] {
        get {
            DayOfWeek.convertBitmaskToOffsets(Int(frequencyDaysRaw ?? 0))
        }
        set {
            frequencyDaysRaw = Int32(DayOfWeek.convertOffsetsToBitmask(newValue))
        }
    }

    // MARK: - Instance Methods
    func getTimeInMinutes() -> Int {
        return Int(hour * 60) + Int(minute)
    }

    func isActiveOnDay(_ offset: Int) -> Bool {
        return frequencyDays.contains(offset)
    }

    // MARK: - Writes

    /// A deleted reminder's values, to bring it back as it was. Its UUID comes back too, since the notifications
    /// already delivered find their reminder by it.
    struct Removed {
        fileprivate let habit: Habit
        fileprivate let createdAt: Date
        fileprivate let frequencyDaysRaw: Int32?
        fileprivate let hour: Int32
        fileprivate let minute: Int32
        fileprivate let isEnabled: Bool
        fileprivate let uuid: UUID?
    }

    /// Deletes the reminder, and returns it as values for `restore(_:context:)`. The caller refreshes the
    /// notifications.
    @discardableResult
    static func delete(_ reminder: Reminder, context: ModelContext) throws -> Removed {
        let removed = Removed(
            habit: reminder.habit, createdAt: reminder.createdAt, frequencyDaysRaw: reminder.frequencyDaysRaw,
            hour: reminder.hour, minute: reminder.minute, isEnabled: reminder.isEnabled, uuid: reminder.uuid)
        context.delete(reminder)
        try context.saveAction()
        return removed
    }

    /// Brings back a reminder just deleted. Does nothing when its habit is gone too.
    static func restore(_ removed: Removed, context: ModelContext) throws {
        guard removed.habit.modelContext != nil else { return }
        let reminder = Reminder(habit: removed.habit, createdAt: removed.createdAt, uuid: removed.uuid)
        reminder.frequencyDaysRaw = removed.frequencyDaysRaw
        reminder.hour = removed.hour
        reminder.minute = removed.minute
        reminder.isEnabled = removed.isEnabled
        context.insert(reminder)
        try context.saveAction()
    }

    // MARK: - Static Methods
    static func getAll(withLimit limit: Int? = nil, context: ModelContext) throws -> [Reminder] {
        var descriptor = FetchDescriptor(sortBy: byTime)
        descriptor.fetchLimit = limit
        do {
            return try context.fetch(descriptor)
        } catch {
            Logger.persistence.failure("Couldn't fetch the reminders", error)
            throw error
        }
    }

    static func get(withUUID uuid: UUID, context: ModelContext) throws -> Reminder? {
        let wanted: UUID? = uuid
        var descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.uuid == wanted })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            Logger.persistence.failure("Couldn't fetch the reminder", error)
            throw error
        }
    }
}
