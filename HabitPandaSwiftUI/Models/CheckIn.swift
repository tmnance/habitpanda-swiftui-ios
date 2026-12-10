//
//  CheckIn.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/9/22.
//

import CoreData
import Foundation

enum CheckInType: String, Hashable {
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

    /// Matches check-ins that count toward a habit's target: excludes day-off overrides and "Missed ❌" success/failure check-ins.
    /// The nil checks are spelled out so the SQLite store doesn't drop check-ins with no type or no value (SQL NULL comparisons).
    static var countsTowardTargetPredicate: NSPredicate {
        NSPredicate(
            format:
                "(typeRaw == nil OR typeRaw != %@) AND (typeRaw == nil OR typeRaw != %@ OR valueRaw == nil OR valueRaw != %@)",
            CheckInType.dayOff.rawValue,
            CheckInType.successOrFailure.rawValue,
            "❌"
        )
    }

    // MARK: - Named queries, each for one screen

    /// The All Habits grid's check-ins: every habit's, from the first day shown on, newest first.
    static func forGrid(from startDate: Date, context: NSManagedObjectContext) -> [CheckIn] {
        let request: NSFetchRequest<CheckIn> = CheckIn.fetchRequest()
        request.predicate = NSPredicate(format: "checkInDate >= %@", startDate as NSDate)
        request.sortDescriptors = [NSSortDescriptor(key: "checkInDate", ascending: false)]
        do {
            return try context.fetch(request)
        } catch {
            print("Error fetching the grid's check-ins: \(error)")
            return []
        }
    }

    /// Current Focus's check-ins: every habit's, from `startDate` on (yesterday, less the longest cooldown).
    static func forCurrentFocus(from startDate: Date, context: NSManagedObjectContext) -> [CheckIn] {
        let request: NSFetchRequest<CheckIn> = CheckIn.fetchRequest()
        request.predicate = NSPredicate(format: "checkInDate >= %@", startDate as NSDate)
        do {
            return try context.fetch(request)
        } catch {
            print("Error fetching Current Focus's check-ins: \(error)")
            return []
        }
    }

    // MARK: - General queries

    static func getCount(
        forHabitUUIDs habitUUIDs: [UUID]? = nil,
        fromStartDate startDate: Date? = nil,
        toEndDate endDate: Date? = nil,
        ofType types: [CheckInType]? = nil,
        context: NSManagedObjectContext
    ) -> Int {
        let request: NSFetchRequest<CheckIn> = CheckIn.fetchRequest()
        var predicates: [NSPredicate] = []

        if let habitUUIDs, !habitUUIDs.isEmpty {
            let uuidArgs = habitUUIDs.map { $0.uuidString as CVarArg }
            predicates.append(NSPredicate(format: "habit.uuid IN %@", argumentArray: [uuidArgs]))
        }

        if let types, !types.isEmpty {
            let typeArgs = types.map { $0.rawValue as CVarArg }
            predicates.append(NSPredicate(format: "typeRaw IN %@", argumentArray: [typeArgs]))
        }

        if let startDate {
            predicates.append(NSPredicate(format: "checkInDate >= %@", startDate as NSDate))
        }
        if let endDate {
            predicates.append(NSPredicate(format: "checkInDate <= %@", endDate as NSDate))
        }

        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)

        do {
            return try context.count(for: request)
        } catch {
            print("Error counting check-ins: \(error)")
            return 0
        }
    }

    static func getAll(
        sortedBy sortKeys: [(String, Constants.SortDir)] = [("checkInDate", .asc)],
        forHabitUUIDs habitUUIDs: [UUID]? = nil,
        fromStartDate startDate: Date? = nil,
        toEndDate endDate: Date? = nil,
        ofType types: [CheckInType]? = nil,
        withLimit limit: Int? = nil,
        context: NSManagedObjectContext
    ) -> [CheckIn] {
        var checkIns: [CheckIn] = []

        let request: NSFetchRequest<CheckIn> = CheckIn.fetchRequest()
        var predicates: [NSPredicate] = []

        if let habitUUIDs, !habitUUIDs.isEmpty {
            let uuidArgs = habitUUIDs.map { $0.uuidString as CVarArg }
            predicates.append(NSPredicate(format: "habit.uuid IN %@", argumentArray: [uuidArgs]))
        }

        if let types, !types.isEmpty {
            let typeArgs = types.map { $0.rawValue as CVarArg }
            predicates.append(NSPredicate(format: "typeRaw IN %@", argumentArray: [typeArgs]))
        }

        if let startDate {
            predicates.append(NSPredicate(format: "checkInDate >= %@", startDate as NSDate))
        }
        if let endDate {
            predicates.append(NSPredicate(format: "checkInDate <= %@", endDate as NSDate))
        }

        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = sortKeys.map {
            NSSortDescriptor(key: $0.0, ascending: $0.1 == Constants.SortDir.asc)
        }

        if let limit {
            request.fetchLimit = limit
        }

        do {
            checkIns = try context.fetch(request)
        } catch {
            print("Error fetching data from context, \(error)")
        }

        return checkIns
    }

    func wasAddedForPriorDate() -> Bool {
        return getAddedVsCheckInDateDayOffset() > 0
    }

    func getAddedVsCheckInDateDayOffset() -> Int {
        guard let checkInDate = checkInDate, let createdAt = createdAt else { return 0 }
        return Calendar.current.dateComponents(
            [.day],
            from: checkInDate.stripTime(),
            to: createdAt.stripTime()
        ).day ?? 0
    }
}

// MARK: - Xcode Preview Content
extension CheckIn {
    static var example: CheckIn {
        let context = PersistenceController.preview.container.viewContext

        let fetchRequest: NSFetchRequest<CheckIn> = CheckIn.fetchRequest()
        fetchRequest.fetchLimit = 1

        let results = try? context.fetch(fetchRequest)
        if let first = results?.first {
            return first
        }
        let fallback = CheckIn(context: context)
        fallback.uuid = UUID()
        fallback.checkInDate = Date().stripTime()
        fallback.createdAt = Date()
        fallback.typeRaw = CheckInType.success.rawValue
        return fallback
    }
}
