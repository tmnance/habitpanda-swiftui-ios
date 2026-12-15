import Foundation
import SwiftData

// Admin's export and import format: JSON of every habit, with its check-ins and reminders, and references to its time
// windows.
enum DataExport {
    /// Every habit in order, with its check-ins oldest first. The check-ins come from one fetch, not from each habit's
    /// relationship, which the SwiftData schema doesn't have.
    static func habits(context: ModelContext) throws -> [ExportHabit] {
        let habits = try Habit.getAll(context: context)
        let checkInsByHabit = Dictionary(grouping: try CheckIn.forExport(context: context)) {
            $0.habit.persistentModelID
        }
        return habits.map { ExportHabit(habit: $0, checkIns: checkInsByHabit[$0.persistentModelID] ?? []) }
    }
}

struct ExportHabit: Codable {
    let uuid: String
    let createdAt: Int
    let name: String
    let order: Int
    let frequencyPerWeek: Int
    let checkIns: [ExportCheckIn]
    let reminders: [ExportReminder]
    let applicableDayIndexes: [Int]
    let checkInCooldownDays: Int
    // optional so exports made before these were added still import
    let checkInTypeRaw: String?
    let timeWindows: [ExportTimeWindowRef]?

    init(habit: Habit, checkIns: [CheckIn]) {
        self.uuid = habit.uuid.uuidString
        self.createdAt = Int(habit.createdAt.timeIntervalSince1970)
        self.name = habit.name
        self.order = Int(habit.order ?? 0)
        self.frequencyPerWeek = Int(habit.frequencyPerWeek)
        self.checkIns = checkIns.map { ExportCheckIn(checkIn: $0) }
        self.reminders = (habit.reminders ?? [])
            .sorted { $0.createdAt < $1.createdAt }
            .map { ExportReminder(reminder: $0) }
        self.applicableDayIndexes = habit.applicableDayIndexes
        self.checkInCooldownDays = Int(habit.checkInCooldownDays ?? 0)
        self.checkInTypeRaw = habit.checkInTypeRaw
        self.timeWindows = habit.orderedTimeWindows.map { ExportTimeWindowRef(timeWindow: $0) }
    }
}

// Time windows aren't exported themselves, only referenced: each install seeds its own (with its own UUIDs),
// so import matches by UUID first, then by name
struct ExportTimeWindowRef: Codable {
    let uuid: String?
    let name: String?

    init(timeWindow: TimeWindow) {
        self.uuid = timeWindow.uuid?.uuidString
        self.name = timeWindow.name
    }
}

struct ExportCheckIn: Codable {
    let uuid: String
    let createdAt: Int
    let checkInDate: Int
    let typeRaw: String?
    let valueRaw: String?

    init(checkIn: CheckIn) {
        self.uuid = checkIn.uuid?.uuidString ?? UUID().uuidString
        self.createdAt = Int(checkIn.createdAt.timeIntervalSince1970)
        self.checkInDate = Int(checkIn.checkInDate.timeIntervalSince1970)
        self.typeRaw = checkIn.typeRaw
        self.valueRaw = checkIn.valueRaw
    }
}

struct ExportReminder: Codable {
    let uuid: String
    let createdAt: Int
    let isEnabled: Bool
    let hour: Int
    let minute: Int
    let frequencyDays: [Int]

    init(reminder: Reminder) {
        self.uuid = reminder.uuid?.uuidString ?? UUID().uuidString
        self.createdAt = Int(reminder.createdAt.timeIntervalSince1970)
        self.isEnabled = reminder.isEnabled
        self.hour = Int(reminder.hour)
        self.minute = Int(reminder.minute)
        self.frequencyDays = reminder.frequencyDays
    }
}
