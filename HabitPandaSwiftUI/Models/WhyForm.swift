import Foundation
import SwiftData
import UserNotifications

/// What the sheet for a habit's why holds while it's written: the words, and whether the habit's reminders say them. The
/// habit itself changes only in `save(context:)`.
struct WhyForm {
    struct Values: Equatable {
        /// As typed, on as many lines as it takes.
        var text = ""
        /// Off until it's turned on, since a why can be private.
        var showsInReminders = false
    }

    let habit: Habit
    let isNew: Bool
    /// What the form opened with.
    private let original: Values
    var values: Values

    init(habit: Habit) {
        self.habit = habit
        isNew = habit.why == nil
        original = Values(text: habit.why ?? "", showsInReminders: habit.showsWhyInReminders)
        values = original
    }

    var title: String { isNew ? "Add a Why" : "Edit Why" }
    /// The words without the spaces and lines around them, as they're saved.
    private var words: String { values.text.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// What keeps it from being saved, or nil. One that's no longer wanted is removed, not emptied.
    var missing: String? { FormWords.missing([words.isEmpty ? "a few words" : nil]) }
    /// Whether closing the form would lose something.
    var isChanged: Bool { values != original }

    /// Under the switch: who can see the why, which depends on what the iPhone shows of a notification while it's
    /// locked, or at all.
    func note(previews: UNShowPreviewsSetting) -> String {
        guard values.showsInReminders else { return "Only the habit's page shows it." }
        return switch previews {
        case .always:
            "Your iPhone shows what notifications say while it's locked, so the habit's reminders leave this out."
        case .never: "Your iPhone never shows what notifications say, so it won't show in the habit's reminders."
        default: "The habit's reminders say it, but not while your iPhone is locked."
        }
    }

    /// Whether what a notification says stays hidden while the iPhone is locked. A setting this app doesn't know doesn't
    /// count as hidden.
    static func isHiddenWhileLocked(_ previews: UNShowPreviewsSetting) -> Bool {
        previews == .whenAuthenticated || previews == .never
    }

    /// Saves the why in one save. The caller refreshes the notifications. A save that fails leaves the form as it was, to
    /// try again.
    func save(context: ModelContext) throws {
        habit.why = words.isEmpty ? nil : words
        habit.showsWhyInReminders = values.showsInReminders
        try context.saveAction()
    }
}

extension Habit {
    /// A removed why, to bring it back as it was.
    struct RemovedWhy {
        fileprivate let why: String?
        fileprivate let showsInReminders: Bool
    }

    /// Takes the habit's why away, and turns off its place in reminders, so another one starts private. Returns it for
    /// `restoreWhy(_:context:)`. The caller refreshes the notifications.
    @discardableResult
    func removeWhy(context: ModelContext) throws -> RemovedWhy {
        let removed = RemovedWhy(why: why, showsInReminders: showsWhyInReminders)
        why = nil
        showsWhyInReminders = false
        try context.saveAction()
        return removed
    }

    /// Brings back a why just removed. Does nothing when its habit is gone too.
    func restoreWhy(_ removed: RemovedWhy, context: ModelContext) throws {
        guard modelContext != nil else { return }
        why = removed.why
        showsWhyInReminders = removed.showsInReminders
        try context.saveAction()
    }
}
