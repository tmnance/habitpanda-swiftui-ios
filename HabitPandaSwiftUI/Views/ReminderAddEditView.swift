//
//  ReminderAddEditView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/23/22.
//

import SwiftData
import SwiftUI

/// Adds, edits, or removes a habit's reminder, in a sheet only as tall as what it holds: the time, then the days, then
/// Remove Reminder. `ReminderForm` holds what's chosen.
struct ReminderAddEditView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var form: ReminderForm
    @State private var toast: FancyToast?

    /// Called once a reminder is saved, as the sheet closes.
    var onSave: () -> Void = {}
    /// Removes the reminder being edited, as the sheet closes, so its toast shows on the screen behind.
    var onRemove: ((Reminder) -> Void)?

    /// Adds a reminder to the habit, starting at the time it is now.
    init(addingTo habit: Habit, onSave: @escaping () -> Void = {}) {
        self.onSave = onSave
        let now = TimeOfDay.generateFromCurrentTime(withMinuteRounding: Constants.TimePicker.minuteInterval)
        _form = State(initialValue: ReminderForm(addingTo: habit, at: now))
    }

    init(editing reminder: Reminder, onSave: @escaping () -> Void = {}, onRemove: ((Reminder) -> Void)? = nil) {
        self.onSave = onSave
        self.onRemove = onRemove
        _form = State(initialValue: ReminderForm(editing: reminder))
    }

    var body: some View {
        FormSheet(
            title: form.title, missing: form.missing, isChanged: form.isChanged, isShort: true, toast: $toast,
            save: save
        ) {
            // The wheel keeps its text small at every text size, so the heading says the time too.
            FormHeading("Time", value: form.values.time.getDisplayTime())
            FormCard { TimeWheel(time: $form.values.time) }
            FormHeading("Days", value: form.daysWords)
                .padding(.top, 22)
            FormCard { DaysOfWeekPicker(days: $form.values.days) }
            if form.needsDay {
                FormNote("Choose at least one day.")
            }
            if let reminder = form.reminder, let onRemove {
                FormCard {
                    Button(role: .destructive) {
                        dismiss()
                        onRemove(reminder)
                    } label: {
                        HStack(spacing: 8) {
                            Text("Remove Reminder")
                                .fontWeight(.semibold)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "trash")
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(.delete)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(minHeight: Constants.minTappableDimension + 8)
                    }
                    .buttonStyle(.row)
                }
                .padding(.top, 22)
            }
        }
    }

    private func save() throws {
        try form.save(context: modelContext)
        ReminderNotificationService.refreshNotificationsForAllReminders()
        onSave()
    }
}

#Preview("Add") {
    Color.page
        .sheet(isPresented: .constant(true)) { ReminderAddEditView(addingTo: PreviewData.habit) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}

#Preview("Largest text") {
    Color.page
        .sheet(isPresented: .constant(true)) { ReminderAddEditView(addingTo: PreviewData.habit) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility5)
}
