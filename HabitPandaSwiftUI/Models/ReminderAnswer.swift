import Foundation
import SwiftData

/// A day as a notification's identifier holds it, "2026-12-20", and the same read back. It's always Gregorian: an iPhone's
/// calendar can change between a notification and its answer, and the year 2026 is another year in most others.
enum NotificationDay {
    static func text(_ date: Date, calendar: Calendar) -> String {
        let parts = gregorian(in: calendar).dateComponents([.year, .month, .day], from: calendar.startOfDay(for: date))
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The start of the day, or nil when the text isn't one.
    static func date(_ text: Substring, calendar: Calendar) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return gregorian(in: calendar)
            .date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
            .map(calendar.startOfDay(for:))
    }

    private static func gregorian(in calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }
}

/// Which reminder a notification is for, and on which day: its identifier, "<reminder UUID>.<yyyy-MM-dd>.<minutes after
/// midnight>", and the same read back from one.
struct ReminderNotificationID: Equatable {
    let reminderUUID: UUID
    /// The start of the day the notification is for.
    let day: Date
    let identifier: String

    init(reminderUUID: UUID, date: Date, minutes: Int, calendar: Calendar) {
        self.reminderUUID = reminderUUID
        day = calendar.startOfDay(for: date)
        identifier = "\(reminderUUID.uuidString).\(NotificationDay.text(date, calendar: calendar)).\(minutes)"
    }

    /// Nil for an identifier that isn't a reminder's.
    init?(_ identifier: String, calendar: Calendar) {
        let parts = identifier.split(separator: ".")
        guard parts.count == 3, let reminderUUID = UUID(uuidString: String(parts[0])),
            let day = NotificationDay.date(parts[1], calendar: calendar)
        else { return nil }
        self.reminderUUID = reminderUUID
        self.day = day
        self.identifier = identifier
    }
}

/// An answer a reminder's notification has a button for, which records it without opening the app. The raw value is
/// the button's action identifier.
enum ReminderAnswer: String, CaseIterable {
    case checkIn = "reminder.checkIn"
    case missed = "reminder.missed"

    /// What a habit tracked this way can answer from its reminder. A grade or mood is chosen in the app, where its
    /// values are on the first screen a tapped reminder opens.
    static func offered(for type: CheckInType) -> [ReminderAnswer] {
        switch type {
        case .success: [.checkIn]
        case .successOrFailure: [.checkIn, .missed]
        case .letterGrade, .sentimentEmoji, .dayOff: []
        }
    }

    /// The notification category that has the type's buttons, or nil for a type without any.
    static func category(for type: CheckInType) -> String? {
        offered(for: type).isEmpty ? nil : "habit.reminder.\(type.rawValue)"
    }

    var title: String {
        switch self {
        case .checkIn: "Check In"
        case .missed: "Missed"
        }
    }

    var symbol: String {
        switch self {
        case .checkIn: "checkmark"
        case .missed: "xmark"
        }
    }

    /// Records the answer on the day the reminder was for, which is yesterday for one answered after midnight. Does
    /// nothing when the reminder is gone, and nothing once the day is settled, so two reminders answered for one day
    /// don't count twice. Returns whether it recorded anything.
    @discardableResult
    func record(for id: ReminderNotificationID, calendar: Calendar, context: ModelContext) throws -> Bool {
        guard let habit = try Reminder.get(withUUID: id.reminderUUID, context: context)?.habit,
            Self.offered(for: habit.checkInType).contains(self),
            try !ReminderSchedule.isSettled(habit, on: id.day, calendar: calendar, context: context)
        else { return false }
        try record(of: habit, on: id.day, calendar: calendar, context: context)
        return true
    }

    func record(of habit: Habit, on day: Date, calendar: Calendar, context: ModelContext) throws {
        try habit.addCheckIn(
            forDate: day, value: self == .missed ? "❌" : habit.checkInType.doneValue, calendar: calendar,
            context: context)
    }
}

/// What a reminder's notification says under the habit's name.
enum ReminderWords {
    static func body(for habit: Habit) -> String {
        let target = Int(habit.frequencyPerWeek)
        let counting = habit.whatCounts.words.map { ", \($0)" } ?? ""
        return "Time to check in. Your target is \(target) time\(target == 1 ? "" : "s") a week\(counting)."
    }
}
