//
//  TimeWindow.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 2/11/25.
//

import Foundation
import OSLog
import SwiftData

extension TimeWindow {
    static let inOrder = [SortDescriptor(\TimeWindow.order)]

    // MARK: - Computed Properties
    var applicableDayIndexes: [Int] {
        get {
            DayOfWeek.convertBitmaskToOffsets(Int(applicableDaysOfWeekBitmask ?? 0))
        }
        set {
            applicableDaysOfWeekBitmask = Int32(DayOfWeek.convertOffsetsToBitmask(newValue))
        }
    }

    var displayName: String {
        name
    }

    var displayEmoji: String {
        emoji
    }

    // MARK: - Instance Methods
    func isActiveOnDay(_ dayIndex: Int) -> Bool {
        return ((applicableDaysOfWeekBitmask ?? 0) & (1 << dayIndex)) != 0
    }

    // MARK: - Static Methods
    static func getAll(context: ModelContext) throws -> [TimeWindow] {
        do {
            return try context.fetch(FetchDescriptor(sortBy: inOrder))
        } catch {
            Logger.persistence.failure("Couldn't fetch the time windows", error)
            throw error
        }
    }

    // MARK: - Date/DayIndex Helpers
    static func dayIndex(for date: Date, calendar: Calendar = .current) -> Int {
        return DayOfWeek.convertWeekdayToOffset(calendar.component(.weekday, from: date))
    }

    func isActive(on date: Date, calendar: Calendar = .current) -> Bool {
        let idx = Self.dayIndex(for: date, calendar: calendar)
        return self.isActiveOnDay(idx)
    }
}
