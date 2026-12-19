//
//  HabitDetailsRemindersView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/11/22.
//

import SwiftData
import SwiftUI
import UserNotifications

/// A habit's reminders on its details, in a card: each one's time and days, which opens it to change or remove, and
/// Add Reminder. Under the card, what a reminder is when there are none, and that they won't arrive while the app's
/// notifications are off, with the way to turn them on.
struct HabitDetailsRemindersView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    let habit: Habit
    /// Where a removal says what it did, with Undo: the details page's toast.
    let grid: HabitGridModel
    @Query private var reminders: [Reminder]
    @State private var isFormPresented = false
    @State private var reminderToEdit: Reminder? = nil
    @State private var notificationsAreOff = false

    init(habit: Habit, grid: HabitGridModel) {
        self.habit = habit
        self.grid = grid
        let habitID = habit.persistentModelID
        _reminders = Query(filter: #Predicate { $0.habit.persistentModelID == habitID }, sort: Reminder.byTime)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                ForEach(reminders) { reminder in
                    row(reminder)
                    RowDivider()
                }
                Button {
                    reminderToEdit = nil
                    isFormPresented = true
                } label: {
                    HStack {
                        Text("Add Reminder")
                            .font(.body.weight(.semibold))
                        Spacer(minLength: 8)
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(.tint)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension + 8, alignment: .leading)
                }
                .buttonStyle(.row)
            }
            .background(.card, in: .rect(cornerRadius: 26))
            .clipShape(.rect(cornerRadius: 26))
            if reminders.isEmpty {
                Text("A reminder is a notification at the time you choose, on the days you choose.")
                    .font(.footnote)
                    .foregroundStyle(.smallText)
                    .padding(.horizontal, 16)
            } else if notificationsAreOff {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Notifications are off for HabitPanda, so these won't arrive.")
                        .font(.footnote)
                        .foregroundStyle(.smallText)
                    Button("Turn On in Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            openURL(url)
                        }
                    }
                    .buttonStyle(.text)
                }
                .padding(.horizontal, 16)
            }
        }
        .fullScreenCover(isPresented: $isFormPresented) {
            ReminderAddEditView(habit: habit, reminderToEdit: $reminderToEdit) { reminder in
                remove(reminder)
            }
        }
        .task(id: scenePhase) {
            // Read again on coming back, as from Settings.
            guard scenePhase == .active else { return }
            notificationsAreOff =
                await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                == .denied
        }
    }

    /// A reminder's time over its days, in words. A tap opens it, to change or remove it; VoiceOver can remove it from
    /// here too.
    private func row(_ reminder: Reminder) -> some View {
        let time = TimeOfDay.getDisplayTime(hour: Int(reminder.hour), minute: Int(reminder.minute))
        let days = DayOfWeek.words(forOffsets: reminder.frequencyDays)
        return Button {
            reminderToEdit = reminder
            isFormPresented = true
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(time)
                        .font(.body)
                        .monospacedDigit()
                        .foregroundStyle(.text)
                    Text(days)
                        .font(.subheadline)
                        .foregroundStyle(.smallText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.smallText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: Constants.minTappableDimension + 8)
        }
        .buttonStyle(.row)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time), \(days)")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("reminderRow")
        .accessibilityAction {
            reminderToEdit = reminder
            isFormPresented = true
        }
        .accessibilityAction(named: "Edit") {
            reminderToEdit = reminder
            isFormPresented = true
        }
        .accessibilityAction(named: "Remove") {
            remove(reminder)
        }
    }

    /// Removes at once, with Undo in the toast.
    private func remove(_ reminder: Reminder) {
        let message = TimeOfDay.getDisplayTime(hour: Int(reminder.hour), minute: Int(reminder.minute))
        let removed: Reminder.Removed
        do {
            removed = try Reminder.delete(reminder, context: modelContext)
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        grid.toast = .removed("Reminder Removed", message) { restore(removed) }
    }

    private func restore(_ removed: Reminder.Removed) {
        do {
            try Reminder.restore(removed, context: modelContext)
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }
}

/// The hairline between a card's rows, from the rows' leading edge.
struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(.hairline)
            .frame(height: 1)
            .padding(.leading, 16)
    }
}

#Preview {
    ScrollView {
        HabitDetailsRemindersView(habit: PreviewData.habit, grid: HabitGridModel(refreshReminders: {}))
            .padding()
    }
    .background(.page)
    .modelContainer(.preview)
    .fontDesign(.rounded)
}
