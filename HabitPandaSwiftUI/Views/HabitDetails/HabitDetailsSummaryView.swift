//
//  HabitDetailsSummaryView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/11/22.
//

import SwiftData
import SwiftUI

struct HabitDetailsSummaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Router.self) private var router

    let habit: Habit
    @State private var showDeleteHabitAlert = false
    @State private var toast: FancyToast? = nil

    var body: some View {
        ScrollView(.vertical) {
            VStack {
                HabitDetailsChartWrapperView(habit: habit)
                    .padding(.bottom, 16)

                Button(action: {
                    showDeleteHabitAlert = true
                }) {
                    Text("Delete Habit")
                        .font(.system(size: 15))
                        .foregroundStyle(Constants.Colors.deleteButtonText)
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .frame(height: Constants.comfortableTappableDimension)
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Constants.Colors.deleteButtonBorder, lineWidth: 1)
                        }
                }
                .padding()  //.horizontal, 16)
                .alert("Confirm Delete", isPresented: $showDeleteHabitAlert) {
                    Button("Cancel", role: .cancel) {}
                    Button("Confirm", role: .destructive, action: deleteHabit)
                } message: {
                    Text("Are you sure you want to delete your habit named \"\(habit.name)\"?")
                }
            }
        }
        .toastView(toast: $toast)
    }

    private func deleteHabit() {
        do {
            try Habit.delete(habit, context: modelContext)
        } catch {
            toast = FancyToast.errorMessage(error.localizedDescription)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        ReminderNotificationService.removeOrphanedDeliveredNotifications()
        router.reset()
    }
}

#Preview {
    HabitDetailsSummaryView(habit: PreviewData.habit)
        .modelContainer(.preview)
        .environment(Router())
}
