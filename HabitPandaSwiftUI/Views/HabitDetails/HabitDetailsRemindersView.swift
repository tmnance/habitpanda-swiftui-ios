//
//  HabitDetailsRemindersView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/11/22.
//

import SwiftData
import SwiftUI

struct HabitDetailsRemindersView: View {
    @Environment(\.modelContext) private var modelContext

    let habit: Habit
    @Query var reminders: [Reminder]
    @State private var isAddEditReminderViewPresented = false
    @State private var reminderToEdit: Reminder? = nil
    @State private var toast: FancyToast? = nil

    init(habit: Habit) {
        self.habit = habit
        let habitID = habit.persistentModelID
        _reminders = Query(filter: #Predicate { $0.habit.persistentModelID == habitID }, sort: Reminder.byTime)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                Text("(reminders will trigger app notifications on the specified days and times)").font(.footnote)

                VStack(alignment: .leading) {
                    ForEach(reminders) { reminder in
                        ReminderListCellView(
                            reminder: reminder,
                            onEdit: { reminder in
                                reminderToEdit = reminder
                                isAddEditReminderViewPresented.toggle()
                            },
                            onRemove: { reminder in
                                deleteReminder(reminder)
                            }
                        )
                    }
                    .padding(.vertical, 10)
                }

                Button("Add reminder") {
                    reminderToEdit = nil
                    isAddEditReminderViewPresented.toggle()
                }

                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .fullScreenCover(isPresented: $isAddEditReminderViewPresented) {
                ReminderAddEditView(habit: habit, reminderToEdit: self.$reminderToEdit)
            }
        }
        .onAppear {
            reminderToEdit = nil
        }
        .toastView(toast: $toast)
    }

    /// Removes at once, with Undo in the toast.
    private func deleteReminder(_ reminder: Reminder) {
        let message = TimeOfDay.getDisplayTime(hour: Int(reminder.hour), minute: Int(reminder.minute))
        let removed: Reminder.Removed
        do {
            removed = try Reminder.delete(reminder, context: modelContext)
        } catch {
            toast = FancyToast.errorMessage(error.localizedDescription)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        toast = .undoable("Reminder removed", message: message) { restore(removed) }
    }

    private func restore(_ removed: Reminder.Removed) {
        do {
            try Reminder.restore(removed, context: modelContext)
        } catch {
            toast = FancyToast.errorMessage(error.localizedDescription)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }
}

#Preview {
    HabitDetailsRemindersView(habit: PreviewData.habit)
        .modelContainer(.preview)
}
