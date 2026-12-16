import SwiftData
import SwiftUI

// Shared view for check-in menu content
struct CheckInMenuContent: View {
    @Environment(\.modelContext) private var modelContext

    let habit: Habit
    let checkInDateOptions: [Date]
    // Controls whether to show a snooze option and which date to snooze
    let showSnooze: Bool
    // Called after a successful add (either check-in or snooze)
    var afterSuccess: (() -> Void)? = nil
    // Toast helpers
    var onSuccessToast: ((FancyToast) -> Void)? = nil
    var onErrorToast: ((String) -> Void)? = nil

    var body: some View {
        Group {
            if habit.checkInType.options.count <= 1 {
                Section {
                    ForEach(Array(checkInDateOptions.enumerated()), id: \.element) { i, date in
                        Button(action: {
                            withAnimation {
                                checkIn(on: date)
                            }
                        }) {
                            Label(
                                DateHelper.getDateString(date),
                                systemImage: i == 0 ? "calendar" : "calendar.badge.clock"
                            )
                        }
                    }
                } header: {
                    Text("Select a Check-in Date")
                }
            } else {
                Section {
                    ForEach(Array(checkInDateOptions.enumerated()), id: \.element) { i, date in
                        Menu {
                            Section {
                                ForEach(habit.checkInType.options, id: \.self) { option in
                                    Button(action: {
                                        withAnimation {
                                            checkIn(on: date, value: option)
                                        }
                                    }) {
                                        Text(option)
                                    }
                                }
                            } header: {
                                Text("Select a Check-in Value")
                            }
                        } label: {
                            Label(
                                DateHelper.getDateString(date),
                                systemImage: i == 0 ? "calendar" : "calendar.badge.clock"
                            )
                        }
                    }
                } header: {
                    Text("Select a Check-in Date")
                }
            }

            if showSnooze {
                Button(action: {
                    withAnimation {
                        snoozeForToday()
                    }
                }) {
                    Label("Snooze for today", systemImage: "zzz")
                }
            }
        }
    }

    /// A check-in that replaced what its day had (a day off, or the day's answer) offers Undo, to bring that back.
    private func checkIn(on date: Date, value: String? = nil) {
        let added: Habit.Added
        do {
            added = try habit.addCheckIn(forDate: date, value: value, context: modelContext)
        } catch {
            onErrorToast?(error.localizedDescription)
            return
        }
        // The day may be done, which silences its remaining reminders, or be open again.
        ReminderNotificationService.refreshNotificationsForAllReminders()
        afterSuccess?()
        guard added.replacedAny else {
            onSuccessToast?(FancyToast(type: .success, message: "Check-in added", duration: 2, tapToDismiss: true))
            return
        }
        let message = "\(habit.name) · \(DateHelper.getDateString(date))"
        onSuccessToast?(
            .undoable(habit.checkInType.recordedTitle(value), message: message) { [habit, modelContext] in
                undo(added, of: habit, context: modelContext)
            })
    }

    private func undo(_ added: Habit.Added, of habit: Habit, context: ModelContext) {
        do {
            try habit.undo(added, context: context)
        } catch {
            onErrorToast?(error.localizedDescription)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        afterSuccess?()
    }

    private func snoozeForToday() {
        do {
            try habit.addDayOffCheckIn(forDate: Date(), context: modelContext)
        } catch {
            onErrorToast?(error.localizedDescription)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        afterSuccess?()
        onSuccessToast?(
            FancyToast(type: .success, message: "Snoozed habit for today", duration: 2, tapToDismiss: true))
    }
}

#Preview {
    VStack {
        Menu("Check In!") {
            CheckInMenuContent(
                habit: PreviewData.habit,
                checkInDateOptions: [Date().stripTime()],
                showSnooze: true,
                afterSuccess: {},
                onSuccessToast: { _ in },
                onErrorToast: { _ in }
            )
        }
    }
    .modelContainer(.preview)
}
