import Foundation
import OSLog
import SwiftData

// A habit's target history: a `TargetRecord` for each target it has had, with the days of the week it was for, from the
// day it started. Nothing on screen reads it: each counts by the target the habit has now.
extension TargetRecord {
    /// The day it starts from, or nil for as far back as the app knows.
    var day: Day? { dayRaw.flatMap { Day(stored: $0) } }

    /// Its day as text to compare, where one from as far back as the app knows is before every day.
    fileprivate var start: String { dayRaw ?? Day.beforeAll }

    /// The habit's records, the earliest first. Sorted here and not by the store: there are few, and some can be unsaved.
    static func all(of habit: Habit, context: ModelContext) throws -> [TargetRecord] {
        let habitID = habit.persistentModelID
        do {
            return try context.fetch(
                FetchDescriptor<TargetRecord>(predicate: #Predicate { $0.habit.persistentModelID == habitID })
            ).sorted { $0.start < $1.start }
        } catch {
            Logger.persistence.failure("Couldn't fetch the habit's targets", error)
            throw error
        }
    }

    /// The habit's records, for an edit that may change its target: read them before it does. A habit with none gets its
    /// first here, of the target it has. The migration gives each habit one, but the store is at the new version even
    /// when that part is cut short, as on a full iPhone, and it never runs again.
    static func started(for habit: Habit, context: ModelContext) throws -> [TargetRecord] {
        let records = try all(of: habit, context: context)
        guard records.isEmpty else { return records }
        let first = TargetRecord(of: habit, from: nil)
        context.insert(first)
        return [first]
    }
}

extension Habit {
    /// The target the habit had on `day`. For a day before its first record, that record's: a new habit's first starts
    /// on the day it was made, and a check-in can be added for a day before that. With no record at all, the target has
    /// never changed since they were kept, so it's the one it has.
    func target(on day: Day, context: ModelContext) throws -> HabitTarget {
        let records = try TargetRecord.all(of: self, context: context)
        return (records.last { $0.start <= day.stored } ?? records.first)?.target ?? target
    }

    /// Keeps the habit's target from `today` on when it isn't the one its latest record holds, or is for other days of the
    /// week: call it once they have changed, before the save. `records` are the habit's from before that
    /// (`TargetRecord.started`), none for a new habit.
    ///
    /// A day holds one target, its last, so this takes the place of today's record, and of any later one, which a trip
    /// west can leave. When that brings back the target from before today, that record goes on, with no new one.
    func recordTarget(on today: Day, after records: [TargetRecord], context: ModelContext) {
        if let latest = records.last, latest.asksTheSame(as: self) { return }
        let earlier = records.prefix { $0.start < today.stored }
        for record in records.dropFirst(earlier.count) {
            context.delete(record)
        }
        if let before = earlier.last, before.asksTheSame(as: self) { return }
        context.insert(TargetRecord(of: self, from: today))
    }
}
