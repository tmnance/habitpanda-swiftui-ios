//
//  ReminderAddEditView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/23/22.
//

import SwiftData
import SwiftUI

struct ReminderAddEditView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var time: Date = Date().rounded(
        minutes: TimeInterval(Constants.TimePicker.minuteInterval),
        rounding: .floor
    )
    @State private var selectedFrequencyDays: Set<DayOfWeek.Day> = []
    @State private var interactionMode: Constants.ViewInteractionMode = .add
    @State private var toast: FancyToast? = nil

    let habit: Habit
    @Binding var reminderToEdit: Reminder?
    /// Removes the reminder being edited, as the form closes, so its toast shows on the screen behind.
    var onRemove: ((Reminder) -> Void)? = nil
    private let layoutGrid = [
        GridItem(.adaptive(minimum: 80))
    ]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 8) {
                Group {
                    Text("Reminder Time").font(.title2)
                    DatePicker(
                        "",
                        selection: $time,
                        displayedComponents: [.hourAndMinute]
                    )
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .onAppear {
                        // TODO: refactor into something that doesn't clobber all datepickers
                        // (e.g. https://d1v1b.com/en/swiftui/datepicker)
                        UIDatePicker.appearance().minuteInterval = Constants.TimePicker.minuteInterval
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }

                Group {
                    Text("Reminder Days").font(.title2)
                    Text("(which days should this reminder be sent)").font(.footnote)
                    DaysOfWeekPicker(selectedDays: $selectedFrequencyDays)
                }

                if interactionMode == .edit, let onRemove, let reminder = reminderToEdit {
                    Button("Remove Reminder", role: .destructive) {
                        reminderToEdit = nil
                        dismiss()
                        onRemove(reminder)
                    }
                    .buttonStyle(.text)
                    .padding(.top, 16)
                }

                Spacer()
            }
            .padding(.horizontal, 20)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark", role: .cancel) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", role: .confirm) {
                        do {
                            try save()
                            dismiss()
                        } catch {
                            toast = .couldNotSave(error)
                        }
                    }
                    .disabled(selectedFrequencyDays.count == 0)
                }
            }
            .navigationTitle("\(interactionMode == .add ? "Add" : "Edit") Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toastView(toast: $toast)
        }
        .onAppear {
            interactionMode = reminderToEdit == nil ? .add : .edit
            guard let reminderToEdit else { return }
            guard interactionMode == .edit else { return }

            time =
                Calendar.current.date(
                    bySettingHour: Int(reminderToEdit.hour),
                    minute: Int(reminderToEdit.minute),
                    second: 0,
                    of: Date()
                ) ?? Date()

            selectedFrequencyDays = Set(
                reminderToEdit.frequencyDays
                    .compactMap { DayOfWeek.Day(rawValue: $0) })
        }
    }

    private func save() throws {
        let isNew = interactionMode == .add
        guard let reminderToSave = isNew ? Reminder(habit: habit) : reminderToEdit else { return }
        if isNew {
            modelContext.insert(reminderToSave)
        }

        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        reminderToSave.hour = Int32(components.hour ?? 0)
        reminderToSave.minute = Int32(components.minute ?? 0)

        reminderToSave.frequencyDays =
            selectedFrequencyDays
            .map { $0.rawValue }
            .sorted()

        try modelContext.saveAction()
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }
}

#Preview {
    ReminderAddEditView(habit: PreviewData.habit, reminderToEdit: .constant(nil))
        .modelContainer(.preview)
}
