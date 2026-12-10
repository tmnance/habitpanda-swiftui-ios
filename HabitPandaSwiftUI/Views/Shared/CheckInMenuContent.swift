import CoreData
import SwiftUI

// Shared view for check-in menu content
struct CheckInMenuContent: View {
    @Environment(\.managedObjectContext) private var viewContext

    let habit: Habit
    let checkInDateOptions: [Date]
    // Controls whether to show a snooze option and which date to snooze
    let showSnooze: Bool
    // Called after a successful add (either check-in or snooze)
    var afterSuccess: (() -> Void)? = nil
    // Toast helpers
    var onSuccessToast: ((String) -> Void)? = nil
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

    private func checkIn(on date: Date, value: String? = nil) {
        do {
            try habit.addCheckIn(forDate: date, value: value, context: viewContext)
        } catch {
            onErrorToast?(error.localizedDescription)
            return
        }
        // Re-arms the reminders' notifications for the week ahead.
        ReminderNotificationService.refreshNotificationsForAllReminders()
        afterSuccess?()
        onSuccessToast?("Check-in added")
    }

    private func snoozeForToday() {
        do {
            try habit.addDayOffCheckIn(forDate: Date(), context: viewContext)
        } catch {
            onErrorToast?(error.localizedDescription)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        afterSuccess?()
        onSuccessToast?("Snoozed habit for today")
    }
}

#Preview {
    VStack {
        Menu("Check In!") {
            CheckInMenuContent(
                habit: Habit.example,
                checkInDateOptions: [Date().stripTime()],
                showSnooze: true,
                afterSuccess: {},
                onSuccessToast: { _ in },
                onErrorToast: { _ in }
            )
        }
    }
    .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
