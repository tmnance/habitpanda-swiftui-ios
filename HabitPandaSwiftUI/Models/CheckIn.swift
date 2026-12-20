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
        dayOff,  // treat as a day off, e.g. on vacation or sick
        number  // an amount, such as hours slept or pages read, stored as `Amount.stored` writes it
    static let defaultValue: CheckInType = .success
    /// What the habit form calls the way a habit is tracked. A day off isn't one: it's a check-in any habit can have.
    var trackingName: String {
        switch self {
        case .success: "Plain"
        case .successOrFailure: "Pass or Fail"
        case .letterGrade: "Grade"
        case .sentimentEmoji: "Mood"
        case .dayOff: "Day Off"
        case .number: "Number"
        }
    }
    var options: [String] {
        switch self {
        case .success: return ["✅"]
        case .successOrFailure: return ["✅", "❌"]
        case .dayOff: return []
        case .letterGrade: return ["A", "B", "C", "D", "F"]
        case .sentimentEmoji: return ["😄", "🙂", "😐", "😟", "😢"]
        case .number: return []
        }
    }
    /// Whether checking in means choosing a grade or a sentiment first, so one tap isn't enough.
    var asksForValue: Bool {
        self == .letterGrade || self == .sentimentEmoji
    }
    /// Whether one tap checks in: not for a grade or mood, which is chosen first, nor for a number, which is picked or
    /// typed.
    var checksInWithOneTap: Bool {
        !asksForValue && self != .number
    }
    /// What a check-in stores when no value has to be chosen: a pass or fail habit's is a pass.
    var doneValue: String? {
        self == .successOrFailure ? "✅" : nil
    }
    /// Whether a day holds one answer: a grade, a sentiment, a pass or a miss, or a number, which a new one replaces.
    /// A plain habit can be done more than once a day, so its check-ins add up.
    var holdsOneAnswerADay: Bool {
        self == .successOrFailure || asksForValue || self == .number
    }
    /// The most a target can be, a week: 7 for a type that holds one answer a day, which can't reach more.
    var targetLimit: Int { holdsOneAnswerADay ? 7 : 99 }
    /// The target the habit form allows for the type: the one asked for, up to the limit.
    func allowedTarget(_ target: Int) -> Int { min(target, targetLimit) }
    /// The values a day's check-ins of this type hold, to mark the day's answer among the options: one, unless the
    /// day is from before a day held one answer. A pass or fail check-in with no value is a pass.
    func answers(in checkIns: [CheckIn]) -> Set<String> {
        Set(checkIns.filter { $0.type == self }.compactMap { self == .successOrFailure ? $0.value ?? "✅" : $0.value })
    }
    /// Each mood's word, which shows under its face in the day's options and is what VoiceOver reads for it.
    static let moodWords = ["😄": "Great", "🙂": "Good", "😐": "Okay", "😟": "Bad", "😢": "Awful"]
    /// What a check-in of this type holding `value` is called in the day's options and on All Check-Ins: Done, Missed,
    /// Day Off, a grade's letter, a mood's word, or an amount. A grade or mood stored without a value, from before one
    /// was asked for, is Done. `Habit.name(of:)` adds a number's unit.
    func name(of value: String?) -> String {
        switch self {
        case .success: "Done"
        case .successOrFailure: value == "❌" ? "Missed" : "Done"
        case .dayOff: "Day Off"
        case .letterGrade: value ?? "Done"
        case .sentimentEmoji: value.map { Self.moodWords[$0] ?? $0 } ?? "Done"
        case .number: Amount.read(value).map { Amount.text($0) } ?? "Done"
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

    /// The habit's check-ins from `start` through `end` that count toward its target, by the rule of
    /// `WhatCounts.counts(_:value:)`: not day-off overrides, not "Missed ❌" success/failure check-ins, and not a grade
    /// or mood too low to count. The nil checks are spelled out: without them, `!=` becomes SQL's `<>`, which drops
    /// check-ins with no type or no value.
    static func countingTowardTarget(
        habitID: PersistentIdentifier, whatCounts: WhatCounts, from start: Date = .distantPast,
        through end: Date = .distantFuture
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
        var counted = #Predicate<CheckIn> {
            inRange.evaluate($0) && notDayOff.evaluate($0) && notMiss.evaluate($0)
        }
        // One comparison for each value: SwiftData can't turn `contains` on an optional column into SQL, and throws.
        let rated = whatCounts.type.rawValue
        for value in whatCounts.tooLow {
            let soFar = counted
            counted = #Predicate<CheckIn> {
                soFar.evaluate($0)
                    && ($0.typeRaw == nil || $0.typeRaw != rated || $0.valueRaw == nil || $0.valueRaw != value)
            }
        }
        return counted
    }

    // MARK: - Named queries, each for one screen

    /// Every check-in of the habit, to count with `ModelContext.checkedCount(_:)`: habit details shows how many it has,
    /// and asks before deleting them. All Check-Ins reads the same ones, in order.
    static func all(of habit: Habit) -> FetchDescriptor<CheckIn> {
        let habitID = habit.persistentModelID
        return FetchDescriptor<CheckIn>(predicate: #Predicate { $0.habit.persistentModelID == habitID })
    }

    /// Where the habit's chart starts: its earliest check-in but for a miss and a day off, one row. One too low to count
    /// starts it too, at 0, since the habit isn't one that was never checked in.
    static func startOfChart(of habit: Habit) -> FetchDescriptor<CheckIn> {
        var descriptor = FetchDescriptor<CheckIn>(
            predicate: countingTowardTarget(
                habitID: habit.persistentModelID, whatCounts: WhatCounts(type: habit.checkInType)),
            sortBy: [SortDescriptor(\.checkInDate)])
        descriptor.fetchLimit = 1
        return descriptor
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
    /// 50 as they're drawn. What it needs of every check-in, its ID and its month's count, the store gives without
    /// building one, which is the slow part of a read. Load it after saving: it leaves out unsaved changes.
    static func history(of habit: Habit, calendar: Calendar, context: ModelContext) throws -> CheckInHistory {
        let descriptor = newestFirst(of: habit)
        do {
            let ids = try context.fetchIdentifiers(descriptor)
            return CheckInHistory(
                ids: ids,
                checkIns: try context.fetch(descriptor, batchSize: 50),
                months: try months(of: habit, holding: ids.count, calendar: calendar, context: context))
        } catch {
            Logger.persistence.failure("Couldn't fetch the habit's history", error)
            throw error
        }
    }

    /// The day of every check-in in the habit's history, in its order, for Delete Check-Ins to count. This builds
    /// each one to read its day, so it's read when Delete Check-Ins opens, not with the history.
    static func days(of habit: Habit, context: ModelContext) throws -> [Date] {
        var descriptor = newestFirst(of: habit)
        descriptor.propertiesToFetch = [\.checkInDate]
        do {
            return try context.fetch(descriptor).map(\.checkInDate)
        } catch {
            Logger.persistence.failure("Couldn't fetch the days of the habit's history", error)
            throw error
        }
    }

    /// The habit's history in its order: the newest day first, and within a day, the one added last.
    private static func newestFirst(of habit: Habit) -> FetchDescriptor<CheckIn> {
        var descriptor = all(of: habit)
        descriptor.sortBy = [
            SortDescriptor(\.checkInDate, order: .reverse), SortDescriptor(\.createdAt, order: .reverse),
        ]
        descriptor.includePendingChanges = false
        return descriptor
    }

    /// The months of a history of `total` check-ins, newest first, each counted by the store. After an empty month,
    /// the newest check-in before it says which month is next, so a gap of any length is one step.
    private static func months(of habit: Habit, holding total: Int, calendar: Calendar, context: ModelContext) throws
        -> [CheckInHistory.Month]
    {
        let habitID = habit.persistentModelID
        func count(from start: Date, before end: Date) throws -> Int {
            var descriptor = FetchDescriptor<CheckIn>(
                predicate: #Predicate {
                    $0.habit.persistentModelID == habitID && $0.checkInDate >= start && $0.checkInDate < end
                })
            descriptor.includePendingChanges = false
            return try context.checkedCount(descriptor)
        }
        func newestDay(before end: Date) throws -> Date? {
            var descriptor = FetchDescriptor<CheckIn>(
                predicate: #Predicate { $0.habit.persistentModelID == habitID && $0.checkInDate < end },
                sortBy: [SortDescriptor(\.checkInDate, order: .reverse)])
            descriptor.includePendingChanges = false
            descriptor.fetchLimit = 1
            return try context.fetch(descriptor).first?.checkInDate
        }
        func monthStart(_ date: Date) -> Date {
            calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        }

        var months: [CheckInHistory.Month] = []
        var counted = 0
        while counted < total {
            let end = months.last?.start ?? .distantFuture
            // The month before the last one found, or with none found yet or none in it, the next check-in's.
            var start = months.isEmpty ? end : monthStart(end.addingTimeInterval(-1))
            var inMonth = months.isEmpty ? 0 : try count(from: start, before: end)
            if inMonth == 0 {
                guard let next = try newestDay(before: end) else { break }
                start = monthStart(next)
                inMonth = try count(from: start, before: end)
            }
            months.append(CheckInHistory.Month(start: start, range: counted..<counted + inMonth))
            counted += inMonth
        }
        // The months share out the history's IDs, so a store that counts them differently can't be read.
        guard counted == total else { throw CocoaError(.fileReadUnknown) }
        return months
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

/// Counts by calendar day, for Delete Check-Ins, from `CheckIn.days(of:context:)`. Nonisolated, as `CheckInDeletion` is.
nonisolated extension Sequence where Element == Date {
    /// How many fall on the given day or before it: before the next day starts, as `Habit.removeCheckIns` deletes,
    /// compared as instants so the calendar is asked once, not once a date.
    func count(throughDay day: Date, calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return count { $0 < end }
    }
}
