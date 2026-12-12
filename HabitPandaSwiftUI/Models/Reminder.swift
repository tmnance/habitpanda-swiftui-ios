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

    // MARK: - Static Methods
    static func getAll(withLimit limit: Int? = nil, context: ModelContext) -> [Reminder] {
        var descriptor = FetchDescriptor(sortBy: byTime)
        descriptor.fetchLimit = limit
        do {
            return try context.fetch(descriptor)
        } catch {
            Logger.persistence.failure("Couldn't fetch the reminders", error)
            return []
        }
    }

    static func get(withUUID uuid: UUID, context: ModelContext) -> Reminder? {
        let wanted: UUID? = uuid
        var descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.uuid == wanted })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            Logger.persistence.failure("Couldn't fetch the reminder", error)
            return nil
        }
    }
}
