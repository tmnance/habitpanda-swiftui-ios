//
//  DayOfWeek.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/9/22.
//

import Foundation

// Pure values, so nonisolated: the SwiftData models, which are nonisolated, use it.
nonisolated struct DayOfWeek {
    // Enum representing days of the week, both as readable strings and bitmask values
    enum Day: Int, CaseIterable {
        // Values are the offset from Sunday (0 to 6)
        case sun = 0
        case mon = 1
        case tue = 2
        case wed = 3
        case thu = 4
        case fri = 5
        case sat = 6
        var description: String {
            switch self {
            case .sun: return "Sun"
            case .mon: return "Mon"
            case .tue: return "Tue"
            case .wed: return "Wed"
            case .thu: return "Thu"
            case .fri: return "Fri"
            case .sat: return "Sat"
            }
        }
        /// The whole word, for VoiceOver and the largest text sizes.
        var name: String {
            switch self {
            case .sun: "Sunday"
            case .mon: "Monday"
            case .tue: "Tuesday"
            case .wed: "Wednesday"
            case .thu: "Thursday"
            case .fri: "Friday"
            case .sat: "Saturday"
            }
        }
        var bitmaskValue: Int {
            // Left shift 1 by rawValue positions to create a bitmask
            // For example: Day.mon (rawValue=1) becomes 1 << 1 = 2 (binary: 10)
            // This creates a unique bit position for each day of the week
            return 1 << self.rawValue
        }

        static func from(offset: Int) -> Day? {
            return Day(rawValue: offset)
        }

        static func from(bitmask: Int) -> Day? {
            // Ensure we have a valid positive number
            guard bitmask > 0 else { return nil }

            // trailingZeroBitCount returns the number of trailing (rightmost) zero bits
            // For example: 8 (binary: 1000) has 3 trailing zeros, so trailingZeroBitCount = 3
            // This gives us the position of the rightmost set bit (0-indexed from the right)
            let rawValue = bitmask.trailingZeroBitCount

            // Verify that the bitmask has exactly one bit set by reconstructing it
            // (1 << rawValue) creates a number with only one bit set at position rawValue
            // For example: 1 << 3 = 8 (binary: 1000)
            // If this equals the original bitmask, then the bitmask had exactly one bit set
            return (1 << rawValue) == bitmask ? Day(rawValue: rawValue) : nil
        }
    }

    // The sets of days the forms offer in one tap, over the seven days.
    enum WeekSubset: CaseIterable {
        case all, weekdays, weekends
        /// What its chip says.
        var name: String {
            switch self {
            case .all: "Every Day"
            case .weekdays: "Weekdays"
            case .weekends: "Weekends"
            }
        }
        var days: Set<Day> {
            switch self {
            case .all: return Set(Day.allCases)
            case .weekdays: return [.mon, .tue, .wed, .thu, .fri]
            case .weekends: return [.sat, .sun]
            }
        }
    }

    // Utility methods for working with bitmask values
    static func convertBitmaskToOffsets(_ bitmask: Int) -> [Int] {
        // Convert a bitmask (like 42 = 101010) back to an array of day offsets
        return Day.allCases
            .filter { (bitmask & $0.bitmaskValue) != 0 }
            .map { $0.rawValue }
    }

    static func convertOffsetsToBitmask(_ offsets: [Int]) -> Int {
        // Convert an array of day offsets to a single bitmask
        // For each offset, get the corresponding day's bitmaskValue
        // Combine all bitmaskValues using bitwise OR (|) to create the final bitmask
        // For example: [0, 2, 4] becomes 1 | 4 | 16 = 21 (binary: 10101)
        return
            offsets
            .compactMap { Day.from(offset: $0)?.bitmaskValue }
            .reduce(0, |)
    }

    /// Days in words, for a reminder: "Every day", "Weekdays", "Weekends", or the days from Sunday on, as in "Mon,
    /// Wed, Fri".
    static func words(forOffsets offsets: [Int]) -> String {
        let days = Set(offsets.compactMap(Day.from(offset:)))
        if days == WeekSubset.all.days {
            return "Every day"
        }
        if days == WeekSubset.weekdays.days {
            return "Weekdays"
        }
        if days == WeekSubset.weekends.days {
            return "Weekends"
        }
        if days.isEmpty {
            return "No days"
        }
        return Day.allCases.filter(days.contains).map(\.description).joined(separator: ", ")
    }

    // Converts a Calendar weekday (1 = Sunday ... 7 = Saturday) to an offset from Sunday (0 ... 6).
    static func convertWeekdayToOffset(_ weekday: Int) -> Int {
        return (weekday + 6) % 7
    }

    // The offset from Sunday of the day `dayCount` days after (or, if negative, before) a day at `startOffset`.
    static func offset(addingDays dayCount: Int, to startOffset: Int) -> Int {
        return ((startOffset + dayCount) % 7 + 7) % 7
    }
}
