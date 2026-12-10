//
//  TimeWindow.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 2/11/25.
//

import CoreData
import Foundation

extension TimeWindow {
    // MARK: - Computed Properties
    var applicableDayIndexes: [Int] {
        get {
            DayOfWeek.convertBitmaskToOffsets(Int(self.applicableDaysOfWeekBitmask))
        }
        set {
            self.applicableDaysOfWeekBitmask = Int32(DayOfWeek.convertOffsetsToBitmask(newValue))
        }
    }

    var displayName: String {
        name ?? ""
    }

    var displayEmoji: String {
        emoji ?? "❓"
    }

    // MARK: - Instance Methods
    func isActiveOnDay(_ dayIndex: Int) -> Bool {
        return (applicableDaysOfWeekBitmask & (1 << dayIndex)) != 0
    }

    // MARK: - Static Methods
    static func getAll(context: NSManagedObjectContext) -> [TimeWindow] {
        let request: NSFetchRequest<TimeWindow> = TimeWindow.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "order", ascending: true)]
        do {
            return try context.fetch(request)
        } catch {
            print("Error fetching data from context, \(error)")
            return []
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

// MARK: - Xcode preview content
extension TimeWindow {
    static var example: TimeWindow {
        let context = PersistenceController.preview.container.viewContext

        let fetchRequest: NSFetchRequest<TimeWindow> = TimeWindow.fetchRequest()
        fetchRequest.fetchLimit = 1

        let results = try? context.fetch(fetchRequest)

        return (results?.first!)!
    }
}
