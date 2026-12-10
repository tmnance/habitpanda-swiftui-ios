import CoreData
import Foundation

// Admin's export and import format: JSON of every habit, with its check-ins and reminders, and references to its time
// windows.
enum DataExport {
    /// Every habit in order, with its check-ins oldest first. The check-ins come from one fetch, not from each habit's
    /// relationship, which the SwiftData schema doesn't have.
    static func habits(context: NSManagedObjectContext) -> [ExportHabit] {
        let habits = Habit.getAll(sortedBy: [("order", .asc), ("createdAt", .asc)], context: context)
        let checkIns = CheckIn.getAll(sortedBy: [("createdAt", .asc)], context: context)
        let checkInsByHabit = Dictionary(grouping: checkIns) { $0.habit?.objectID }
        return habits.map { ExportHabit(habit: $0, checkIns: checkInsByHabit[$0.objectID] ?? []) }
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
        self.uuid = habit.uuid?.uuidString ?? UUID().uuidString
        self.createdAt = Int((habit.createdAt ?? Date()).timeIntervalSince1970)
        self.name = habit.name ?? ""
        self.order = Int(habit.order)
        self.frequencyPerWeek = Int(habit.frequencyPerWeek)
        self.checkIns = checkIns.map { ExportCheckIn(checkIn: $0) }
        self.reminders = (habit.reminders as? Set<Reminder> ?? [])
            .sorted { ($0.createdAt ?? Date()) < ($1.createdAt ?? Date()) }
            .map { ExportReminder(reminder: $0) }
        self.applicableDayIndexes = habit.applicableDayIndexes
        self.checkInCooldownDays = Int(habit.checkInCooldownDays)
        self.checkInTypeRaw = habit.checkInTypeRaw
        self.timeWindows = (habit.timeWindows as? Set<TimeWindow> ?? [])
            .sorted { $0.order < $1.order }
            .map { ExportTimeWindowRef(timeWindow: $0) }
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
        self.createdAt = Int((checkIn.createdAt ?? Date()).timeIntervalSince1970)
        self.checkInDate = Int((checkIn.checkInDate ?? Date()).timeIntervalSince1970)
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
        self.createdAt = Int((reminder.createdAt ?? Date()).timeIntervalSince1970)
        self.isEnabled = reminder.isEnabled
        self.hour = Int(reminder.hour)
        self.minute = Int(reminder.minute)
        self.frequencyDays = reminder.frequencyDays
    }
}
