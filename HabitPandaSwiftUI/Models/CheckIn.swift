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
    /// Whether a day holds one answer: a grade, a sentiment, or a pass or a miss, which a new one replaces. A plain
    /// habit can be done more than once a day, so its check-ins add up.
    var holdsOneAnswerADay: Bool {
        self == .successOrFailure || asksForValue
    }
    /// The most a week can hold, as a target: a type that holds one answer a day can't reach more than 7.
    static let oneAnswerADayTargetLimit = 7
    /// The target the habit form allows for the type: the one asked for, but no more than 7 a week for a type that
    /// holds one answer a day.
    func allowedTarget(_ target: Int) -> Int {
        holdsOneAnswerADay ? min(target, Self.oneAnswerADayTargetLimit) : target
    }
    /// The values a day's check-ins of this type hold, to mark the day's answer among the options: one, unless the
    /// day is from before a day held one answer. A pass or fail check-in with no value is a pass.
    func answers(in checkIns: [CheckIn]) -> Set<String> {
        Set(checkIns.filter { $0.type == self }.compactMap { self == .successOrFailure ? $0.value ?? "✅" : $0.value })
    }
    /// Each mood's word, which shows under its face in the day's options and is what VoiceOver reads for it.
    static let moodWords = ["😄": "Great", "🙂": "Good", "😐": "Okay", "😟": "Bad", "😢": "Awful"]
    /// What a check-in of this type holding `value` is called in the day's options and on All Check-Ins: Done, Missed,
    /// Day Off, a grade's letter, or a mood's word. A grade or mood stored without a value, from before one was asked for, is Done.
    func name(of value: String?) -> String {
        switch self {
        case .success: "Done"
        case .successOrFailure: value == "❌" ? "Missed" : "Done"
        case .dayOff: "Day Off"
        case .letterGrade: value ?? "Done"
        case .sentimentEmoji: value.map { Self.moodWords[$0] ?? $0 } ?? "Done"
        }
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

    /// Every check-in of the habit, to count with `ModelContext.checkedCount(_:)`: habit details shows how many it has,
    /// and asks before deleting them.
    static func all(of habit: Habit) -> FetchDescriptor<CheckIn> {
        let habitID = habit.persistentModelID
        return FetchDescriptor<CheckIn>(predicate: #Predicate { $0.habit.persistentModelID == habitID })
    }

    /// The grid's check-ins: every habit's, from the first day shown on, newest first. Current Focus reads these too,
    /// from the earlier of a week ago and yesterday less the longest cooldown.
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

    /// One habit's check-ins from the first day shown on, newest first: for its details page, whose recent days are
    /// the grid's.
    static func forGrid(from startDate: Date, of habitID: PersistentIdentifier, context: ModelContext) throws
        -> [CheckIn]
    {
        let descriptor = FetchDescriptor<CheckIn>(
            predicate: #Predicate { $0.habit.persistentModelID == habitID && $0.checkInDate >= startDate },
            sortBy: [SortDescriptor(\.checkInDate, order: .reverse)])
        do {
            return try context.fetch(descriptor)
        } catch {
            Logger.persistence.failure("Couldn't fetch the habit's recent check-ins", error)
            throw error
        }
    }

    /// All Check-Ins' history: the habit's whole history, newest first, in months, with the rows read in batches of
    /// 50 as they're drawn. Load it after saving: a batched fetch leaves out unsaved changes.
    static func history(of habit: Habit, calendar: Calendar, context: ModelContext) throws -> CheckInHistory {
        let habitID = habit.persistentModelID
        var descriptor = FetchDescriptor<CheckIn>(
            predicate: #Predicate { $0.habit.persistentModelID == habitID },
            sortBy: [SortDescriptor(\.checkInDate, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.includePendingChanges = false
        // The days alone, in the same order, for the rows' IDs, the months, and Delete Check-Ins' counts.
        var daysOnly = descriptor
        daysOnly.propertiesToFetch = [\.checkInDate]
        do {
            let rows = try context.fetch(daysOnly)
            let days = rows.map(\.checkInDate)
            return CheckInHistory(
                ids: rows.map(\.persistentModelID),
                days: days,
                checkIns: try context.fetch(descriptor, batchSize: 50),
                months: CheckInHistory.months(of: days, calendar: calendar))
        } catch {
            Logger.persistence.failure("Couldn't fetch the habit's history", error)
            throw error
        }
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

    /// One day's check-ins of every habit: for the reminders still to come that day, and for a feedback note.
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
}

/// Counts by calendar day, for Delete Check-Ins, from the history's days. Nonisolated, as `CheckInDeletion` is.
nonisolated extension Sequence where Element == Date {
    /// How many fall on the given day or before it: before the next day starts, as `Habit.removeCheckIns` deletes,
    /// compared as instants so the calendar is asked once, not once a date.
    func count(throughDay day: Date, calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return count { $0 < end }
    }
}
