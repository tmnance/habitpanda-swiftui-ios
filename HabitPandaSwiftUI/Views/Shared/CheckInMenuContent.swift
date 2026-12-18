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
    /// Shows what a check-in or a day off did, with Undo, or that it couldn't be saved.
    var onToast: ((FancyToast) -> Void)? = nil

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

    /// Undo takes the check-in back, with whatever it replaced (a day off, or the day's answer).
    private func checkIn(on date: Date, value: String? = nil) {
        record(habit.checkInType, value: value, on: date) {
            try habit.addCheckIn(forDate: date, value: value, context: modelContext)
        }
    }

    private func snoozeForToday() {
        let today = Date()
        record(.dayOff, value: nil, on: today) {
            try habit.addDayOffCheckIn(forDate: today, context: modelContext)
        }
    }

    private func record(_ type: CheckInType, value: String?, on date: Date, _ write: () throws -> Habit.Added) {
        let added: Habit.Added
        do {
            added = try write()
        } catch {
            onToast?(.couldNotSave(error))
            return
        }
        // The day may be done, which silences its remaining reminders, or be open again.
        ReminderNotificationService.refreshNotificationsForAllReminders()
        afterSuccess?()
        onToast?(
            .recorded(type, value: value, habit: habit.name, on: date) { [habit, modelContext] in
                undo(added, of: habit, context: modelContext)
            })
    }

    private func undo(_ added: Habit.Added, of habit: Habit, context: ModelContext) {
        do {
            try habit.undo(added, context: context)
        } catch {
            onToast?(.couldNotSave(error))
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        afterSuccess?()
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
                onToast: { _ in }
            )
        }
    }
    .modelContainer(.preview)
}
