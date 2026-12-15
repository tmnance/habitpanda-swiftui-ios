//
//  CheckIn.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/9/22.
//

import Foundation
import OSLog
import SwiftData

// Pure values, so nonisolated: the SwiftData models, which are nonisolated, use it.
nonisolated enum CheckInType: String, Hashable {
    case success,  // only show positive indicators
        successOrFailure,  // used when caring about logging both positive and negative indicators,
        //   e.g. something maintaining a streak on or something you're trying not to do
        letterGrade,  // something you want to score A-F
        sentimentEmoji,  // something you want to score with a sentiment emoji
        dayOff  // treat as a day off, e.g. on vacation or sick
    static let defaultValue: CheckInType = .success
    func descriptionWithCheckInValue(_ checkInValue: String? = nil) -> String {
        switch self {
        case .success: return "Success ✅"
        case .successOrFailure: return ((checkInValue ?? "✅") == "✅" ? "Success ✅" : "Missed ❌")
        case .dayOff: return "Day off 💤 (override)"
        case .letterGrade: return "Grade: \(checkInValue ?? "unknown")"
        case .sentimentEmoji: return "Sentiment: \(checkInValue ?? "unknown")"
        }
    }
    var label: String {
        switch self {
        case .success: return "Success (✔️)"
        case .successOrFailure: return "Success/Failure (✅ ❌)"
        case .dayOff: return "Day off"
        case .letterGrade: return "Letter Grade (A to F)"
        case .sentimentEmoji: return "Sentiment (😄 to 😢)"
        }
    }
    var options: [String] {
        switch self {
        case .success: return ["✅"]
        case .successOrFailure: return ["✅", "❌"]
        case .dayOff: return []
        case .letterGrade: return ["A", "B", "C", "D", "F"]
        case .sentimentEmoji: return ["😄", "🙂", "😐", "😟", "😢"]
        }
    }
    /// Whether checking in means choosing a grade or a sentiment first, so one tap isn't enough.
    var asksForValue: Bool {
        self == .letterGrade || self == .sentimentEmoji
    }
    /// What a check-in stores when no value has to be chosen: a pass or fail habit's is a pass.
    var doneValue: String? {
        self == .successOrFailure ? "✅" : nil
    }
    static func getFromRawValue(_ rawValue: String? = nil) -> CheckInType {
        return CheckInType(
            rawValue: rawValue ?? CheckInType.defaultValue.rawValue
        ) ?? CheckInType.defaultValue
    }
}

extension CheckIn {
    var type: CheckInType {
        guard let typeRaw else {
            return CheckInType.defaultValue
        }
        return CheckInType(rawValue: typeRaw) ?? CheckInType.defaultValue
    }
    var value: String? {
        return valueRaw == "" ? nil : valueRaw
    }

    /// The habit's check-ins from `start` through `end` that count toward its target: not day-off overrides and not
    /// "Missed ❌" success/failure check-ins. The nil checks are spelled out: without them, `!=` becomes SQL's `<>`,
    /// which drops check-ins with no type or no value.
    static func countingTowardTarget(
        habitID: PersistentIdentifier, from start: Date = .distantPast, through end: Date = .distantFuture
    ) -> Predicate<CheckIn> {
        let dayOff = CheckInType.dayOff.rawValue
        let successOrFailure = CheckInType.successOrFailure.rawValue
        let miss = "❌"
        let inRange = #Predicate<CheckIn> {
            $0.habit.persistentModelID == habitID && $0.checkInDate >= start && $0.checkInDate <= end
        }
        let notDayOff = #Predicate<CheckIn> { $0.typeRaw == nil || $0.typeRaw != dayOff }
        let notMiss = #Predicate<CheckIn> {
            $0.typeRaw == nil || $0.typeRaw != successOrFailure || $0.valueRaw == nil || $0.valueRaw != miss
        }
        return #Predicate<CheckIn> { inRange.evaluate($0) && notDayOff.evaluate($0) && notMiss.evaluate($0) }
    }

    // MARK: - Named queries, each for one screen

    /// The All Habits grid's check-ins: every habit's, from the first day shown on, newest first.
    static func forGrid(from startDate: Date, context: ModelContext) throws -> [CheckIn] {
        let descriptor = FetchDescriptor<CheckIn>(
            predicate: #Predicate { $0.checkInDate >= startDate },
            sortBy: [SortDescriptor(\.checkInDate, order: .reverse)])
        do {
            return try context.fetch(descriptor)
        } catch {
            Logger.persistence.failure("Couldn't fetch the grid's check-ins", error)
            throw error
        }
    }

    /// Current Focus's check-ins: every habit's, from `startDate` on (yesterday, less the longest cooldown).
    static func forCurrentFocus(from startDate: Date, context: ModelContext) throws -> [CheckIn] {
        do {
            return try context.fetch(FetchDescriptor<CheckIn>(predicate: #Predicate { $0.checkInDate >= startDate }))
        } catch {
            Logger.persistence.failure("Couldn't fetch Current Focus's check-ins", error)
            throw error
        }
    }

    /// The Check-ins tab's list: the habit's whole history, newest first, fetched in batches of 50, so the rows not
    /// yet shown are held only as keys. Load it after saving: a batched fetch leaves out unsaved changes.
    static func forCheckInsTab(habit: Habit, context: ModelContext) throws -> CheckInsTabList {
        let habitID = habit.persistentModelID
        var descriptor = FetchDescriptor<CheckIn>(
            predicate: #Predicate { $0.habit.persistentModelID == habitID },
            sortBy: [SortDescriptor(\.checkInDate, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.includePendingChanges = false
        return CheckInsTabList(
            ids: try context.fetchIdentifiers(descriptor),
            checkIns: try context.fetch(descriptor, batchSize: 50))
    }

    /// The days of the habit's check-ins, for the Check-ins tab's bulk delete to count. The tab's own list can't be
    /// counted by day: reading every row loads the whole history, 50 at a time.
    static func days(of habit: Habit, context: ModelContext) throws -> [Date] {
        let habitID = habit.persistentModelID
        var descriptor = FetchDescriptor<CheckIn>(predicate: #Predicate { $0.habit.persistentModelID == habitID })
        descriptor.propertiesToFetch = [\.checkInDate]
        return try context.fetch(descriptor).map(\.checkInDate)
    }

    /// One day of a habit, for the day's options on the grid: in the order they were added.
    static func onDay(_ day: Date, of habit: Habit, calendar: Calendar) -> FetchDescriptor<CheckIn> {
        let habitID = habit.persistentModelID
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return FetchDescriptor<CheckIn>(
            predicate: #Predicate {
                $0.habit.persistentModelID == habitID && $0.checkInDate >= start && $0.checkInDate < end
            },
            sortBy: [SortDescriptor(\.createdAt)])
    }

    /// One day's check-ins of every habit, for the reminders still to come that day.
    static func onDay(_ day: Date, calendar: Calendar, context: ModelContext) throws -> [CheckIn] {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        do {
            return try context.fetch(
                FetchDescriptor<CheckIn>(predicate: #Predicate { $0.checkInDate >= start && $0.checkInDate < end }))
        } catch {
            Logger.persistence.failure("Couldn't fetch the day's check-ins", error)
            throw error
        }
    }

    /// Admin's export: every check-in, in the order they were added.
    static func forExport(context: ModelContext) throws -> [CheckIn] {
        try context.fetch(FetchDescriptor<CheckIn>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    func wasAddedForPriorDate() -> Bool {
        return getAddedVsCheckInDateDayOffset() > 0
    }

    func getAddedVsCheckInDateDayOffset() -> Int {
        return Calendar.current.dateComponents(
            [.day],
            from: checkInDate.stripTime(),
            to: createdAt.stripTime()
        ).day ?? 0
    }
}

/// Counts by calendar day, for the Check-ins tab's bulk delete, from `CheckIn.days(of:context:)`.
extension Sequence where Element == Date {
    /// How many fall on the given day.
    func count(onDay day: Date, calendar: Calendar) -> Int {
        count { calendar.isDate($0, inSameDayAs: day) }
    }

    /// How many fall on the given day or before it.
    func count(throughDay day: Date, calendar: Calendar) -> Int {
        let lastDay = calendar.startOfDay(for: day)
        return count { calendar.startOfDay(for: $0) <= lastDay }
    }
}

/// The Check-ins tab's list, from `CheckIn.forCheckInsTab`. A list tells its rows apart by ID before drawing any, and
/// reading a check-in's ID from a batched fetch loads its batch, so asking each check-in would load the whole
/// history. `ids` comes from one query of IDs alone, in the same order, so a row reads its check-in only when drawn.
/// Nonisolated because `CheckIn`'s extension, which is nonisolated, builds it.
nonisolated struct CheckInsTabList {
    let ids: [PersistentIdentifier]
    let checkIns: FetchResultsCollection<CheckIn>
}
