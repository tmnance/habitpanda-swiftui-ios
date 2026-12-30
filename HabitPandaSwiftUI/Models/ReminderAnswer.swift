import Foundation
import SwiftData

/// A day as a notification's identifier holds it, "2026-12-20", and the same read back: as the store keeps a day
/// (`Day.stored`), always Gregorian, since an iPhone's calendar can change between a notification and its answer, and
/// the year 2026 is another year in most others.
enum NotificationDay {
    static func text(_ date: Date, calendar: Calendar) -> String {
        Day(date, calendar: calendar).stored
    }

    /// The start of the day, or nil when the text isn't one.
    static func date(_ text: Substring, calendar: Calendar) -> Date? {
        Day(stored: text)?.start(in: calendar)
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
    /// A number habit's amount, typed in the notification's field.
    case amount = "reminder.amount"

    /// What a habit tracked this way can answer from its reminder. A grade or mood is chosen in the app, where its
    /// values are on the first screen a tapped reminder opens.
    static func offered(for type: CheckInType) -> [ReminderAnswer] {
        switch type {
        case .success: [.checkIn]
        case .successOrFailure: [.checkIn, .missed]
        case .number: [.amount]
        case .letterGrade, .sentimentEmoji, .dayOff: []
        }
    }

    /// What was typed for `.amount` isn't an amount, so nothing was recorded.
    struct NotAnAmount: Error {}

    /// The notification category that has the type's buttons, or nil for a type without any.
    static func category(for type: CheckInType) -> String? {
        offered(for: type).isEmpty ? nil : "habit.reminder.\(type.rawValue)"
    }

    var title: String {
        switch self {
        case .checkIn: "Check In"
        case .missed: "Missed"
        case .amount: "Enter Amount"
        }
    }

    var symbol: String {
        switch self {
        case .checkIn: "checkmark"
        case .missed: "xmark"
        case .amount: "keyboard"
        }
    }

    /// Records the answer on the day the reminder was for, which is yesterday for one answered after midnight. Does
    /// nothing when the reminder is gone, and nothing once the day is settled, so two reminders answered for one day
    /// don't count twice. Returns whether it recorded anything. `typed` is what was typed for `.amount`.
    @discardableResult
    func record(
        for id: ReminderNotificationID, typed: String? = nil, calendar: Calendar, context: ModelContext
    ) throws -> Bool {
        guard let habit = try Reminder.get(withUUID: id.reminderUUID, context: context)?.habit,
            Self.offered(for: habit.checkInType).contains(self),
            try !ReminderSchedule.isSettled(habit, on: id.day, calendar: calendar, context: context)
        else { return false }
        try record(of: habit, on: id.day, typed: typed, calendar: calendar, context: context)
        return true
    }

    /// Throws `NotAnAmount` for an amount that was typed as something else, such as a word.
    func record(of habit: Habit, on day: Date, typed: String?, calendar: Calendar, context: ModelContext) throws {
        let value: String?
        switch self {
        case .checkIn: value = habit.checkInType.doneValue
        case .missed: value = "❌"
        case .amount:
            guard let amount = typed.flatMap({ Amount.typed($0) }) else { throw NotAnAmount() }
            value = Amount.stored(amount)
        }
        try habit.addCheckIn(on: Day(day, calendar: calendar), value: value, context: context)
    }
}

/// What a reminder's notification says under the habit's name: that it's time, and the target. Or why the habit matters,
/// in the owner's words, for one whose owner turned that on, on an iPhone that doesn't show it to everyone.
enum ReminderWords {
    /// The habit's why, when its reminders may say it. A why can be private, so it takes both: the habit's own switch, and
    /// `showsWhys`, which is whether this iPhone keeps what notifications say hidden while it's locked.
    static func why(of habit: Habit, showsWhys: Bool) -> String? {
        showsWhys && habit.showsWhyInReminders ? habit.why : nil
    }

    static func body(for habit: Habit, showsWhys: Bool) -> String {
        if let why = why(of: habit, showsWhys: showsWhys) { return why }
        let target = habit.target
        let counting = target.whatCounts.words.map { ", \($0)" } ?? ""
        return "Time to check in. Your target is \(target.timesAWeek)\(counting)."
    }
}
