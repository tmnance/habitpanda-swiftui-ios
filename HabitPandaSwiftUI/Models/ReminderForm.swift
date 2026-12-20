import Foundation
import SwiftData

/// What the reminder form holds while it's filled in: a time, and the days. A new one starts with its habit's own days,
/// so it can be saved at once. The reminder itself changes only in `save(context:)`.
struct ReminderForm {
    struct Values: Equatable {
        var time: TimeOfDay
        var days: Set<DayOfWeek.Day>
    }

    let habit: Habit
    /// The reminder being edited, or nil when adding one.
    let reminder: Reminder?
    /// What the form opened with.
    private let original: Values
    var values: Values

    /// A new reminder for the habit, at `time`.
    init(addingTo habit: Habit, at time: TimeOfDay) {
        self.habit = habit
        reminder = nil
        original = Values(time: time, days: Set(habit.applicableDayIndexes.compactMap(DayOfWeek.Day.from(offset:))))
        values = original
    }

    init(editing reminder: Reminder) {
        habit = reminder.habit
        self.reminder = reminder
        original = Values(
            time: TimeOfDay(hour: Int(reminder.hour), minute: Int(reminder.minute)),
            days: Set(reminder.frequencyDays.compactMap(DayOfWeek.Day.from(offset:))))
        values = original
    }

    var isNew: Bool { reminder == nil }
    var title: String { isNew ? "Add Reminder" : "Edit Reminder" }
    var needsDay: Bool { values.days.isEmpty }
    /// What keeps it from being saved, or nil.
    var missing: String? { FormWords.missing([needsDay ? "a day" : nil]) }
    /// Whether closing the form would lose something.
    var isChanged: Bool { values != original }
    var daysWords: String { FormWords.days(values.days) }

    /// Saves the reminder in one save. The caller refreshes the notifications. A save that fails leaves the form as it
    /// was, to try again.
    @discardableResult
    func save(context: ModelContext) throws -> Reminder {
        let saved: Reminder
        if let reminder {
            saved = reminder
        } else {
            saved = Reminder(habit: habit)
            context.insert(saved)
        }
        saved.hour = Int32(values.time.hour)
        saved.minute = Int32(values.time.minute)
        saved.frequencyDays = values.days.map(\.rawValue).sorted()
        try context.saveAction()
        return saved
    }
}
