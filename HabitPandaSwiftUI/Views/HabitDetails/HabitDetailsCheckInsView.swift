//
//  HabitDetailsCheckInsView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/11/22.
//

import Combine
import SwiftData
import SwiftUI

/// A habit's whole history, opened from its details. It starts over on a new day: its dates are named from today.
struct AllCheckInsView: View {
    let habit: Habit
    @State private var today = Date.today

    var body: some View {
        HabitDetailsCheckInsView(habit: habit)
            .id(today)
            .frame(maxHeight: .infinity, alignment: .top)
            .navigationTitle("All Check-Ins")
            .navigationBarTitleDisplayMode(.inline)
            .onNewDay {
                today = .today
            }
    }
}

struct HabitDetailsCheckInsView: View {
    @Environment(\.modelContext) private var modelContext

    let habit: Habit
    /// The habit's whole history, newest first, in batches (`CheckIn.forCheckInsTab`): loaded on appear and after
    /// every save, so a check-in added from the details screen's menu shows too.
    @State private var list: CheckInsTabList?

    @State private var toast: FancyToast? = nil
    @State private var showBulkDeleteDialog = false
    @State private var showDatePicker = false
    /// The days of the habit's check-ins, for the date sheet's counts: loaded once, as the sheet opens.
    @State private var checkInDays: [Date] = []
    @State private var selectedDate = Date()
    @State private var includeSelectedDate = false

    var body: some View {
        VStack(spacing: 0) {
            if let list {
                listView(list)
            }
        }
        .onAppear(perform: loadCheckIns)
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in
            loadCheckIns()
        }
        .toastView(toast: $toast)
        .sheet(isPresented: $showDatePicker) {
            datePickerSheet
        }
    }

    private func loadCheckIns() {
        do {
            list = try CheckIn.forCheckInsTab(habit: habit, context: modelContext)
        } catch {
            toast = .couldNotLoad(error)
        }
    }

    @ViewBuilder
    private func listView(_ list: CheckInsTabList) -> some View {
        let checkIns = list.checkIns
        Group {
            if checkIns.isEmpty {
                Text("No check-ins yet").font(.title3)
                    .padding()
            } else {
                List {
                    // By the IDs, so only the rows drawn load their check-ins (see `CheckInsTabList`).
                    ForEach(Array(list.ids.enumerated()), id: \.element) { index, _ in
                        let checkIn = checkIns[index]
                        VStack(alignment: .leading) {
                            Text(getTitleText(checkIn: checkIn))
                                .font(.system(size: 17))
                            Text(getSubTitleText(checkIn: checkIn))
                                .foregroundStyle(.smallText)
                                .font(.system(size: 13))
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete(perform: delete(offsets:))
                }
                .listStyle(.plain)
                .padding(8)

                Button(role: .destructive) {
                    showBulkDeleteDialog = true
                } label: {
                    Text("Bulk Delete Check-Ins")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.text)
                .padding()
                .confirmationDialog(
                    "Select Bulk Delete Action",
                    isPresented: $showBulkDeleteDialog,
                    titleVisibility: .visible
                ) {
                    Button("Delete All (\(checkIns.count))", role: .destructive) {
                        deleteCheckIns(throughDay: nil)
                    }
                    Button("Delete Through Date", action: openDatePicker)
                    Button("Cancel", role: .cancel) {}
                }
            }
        }
    }

    private var datePickerSheet: some View {
        VStack(spacing: 0) {
            DatePicker(
                "Select Date",
                selection: $selectedDate,
                in: ...Date(),  // Limit to today and earlier
                displayedComponents: .date
            )
            .datePickerStyle(GraphicalDatePickerStyle())
            .padding(.horizontal)

            Toggle(isOn: $includeSelectedDate) {
                Text(getIncludeCheckInsFromSelectedDateText())
            }
            .disabled(!hasCheckInsOnSelectedDate())
            .padding()

            Text(getCheckInsDeletedThroughDateText())
                .italic()

            HStack {
                Button {
                    showDatePicker = false
                } label: {
                    Text("Cancel")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.second)

                Spacer()

                Button(role: .destructive) {
                    deleteCheckIns(throughDay: lastDayToDelete)
                    showDatePicker = false
                } label: {
                    Text("Confirm")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.main)
            }
            .padding(.horizontal, 20)
            .padding(.vertical)
        }
    }

    private func getTitleText(checkIn: CheckIn) -> String {
        DateHelper.getDateString(checkIn.checkInDate) + " — " + checkIn.type.descriptionWithCheckInValue(checkIn.value)
    }

    private func getSubTitleText(checkIn: CheckIn) -> String {
        var subTitleText = checkIn.createdAt.formatted(.dateTime.hour().minute())
        if checkIn.wasAddedForPriorDate() {
            let dayOffset = checkIn.getAddedVsCheckInDateDayOffset()
            subTitleText = "*\(subTitleText) (added \(dayOffset) day\(dayOffset == 1 ? "" : "s") later)"
        }
        return subTitleText
    }

    private func openDatePicker() {
        do {
            checkInDays = try CheckIn.days(of: habit, context: modelContext)
        } catch {
            toast = .couldNotLoad(error)
            return
        }
        selectedDate = Date.today
        includeSelectedDate = false
        showDatePicker = true
    }

    // The sheet counts by calendar day, as `Habit.removeCheckIns` deletes.

    private func getIncludeCheckInsFromSelectedDateText() -> String {
        let checkInCount = checkInDays.count(onDay: selectedDate, calendar: .current)
        return "Also delete the \(checkInCount) check-in\(checkInCount == 1 ? "" : "s") from this date?"
    }

    private func hasCheckInsOnSelectedDate() -> Bool {
        checkInDays.count(onDay: selectedDate, calendar: .current) > 0
    }

    /// The selected day, or the day before it when the selected day's check-ins stay.
    private var lastDayToDelete: Date {
        includeSelectedDate
            ? selectedDate : (Calendar.current.date(byAdding: .day, value: -1, to: selectedDate) ?? selectedDate)
    }

    private func getCheckInsDeletedThroughDateText() -> String {
        let checkInCount = checkInDays.count(throughDay: lastDayToDelete, calendar: .current)
        return "\(checkInCount) check-in\(checkInCount == 1 ? "" : "s") will be deleted"
    }

    /// A swipe deletes at once, with Undo in the toast.
    private func delete(offsets: IndexSet) {
        guard let checkIns = list?.checkIns else { return }
        let deleting = offsets.map { checkIns[$0] }
        // Read before the delete, which leaves the rows behind.
        let day = deleting.first?.checkInDate
        withAnimation {
            let deleted: Habit.Deleted
            do {
                deleted = try habit.deleteCheckIns(deleting, context: modelContext)
            } catch {
                toast = .couldNotSave(error)
                return
            }
            // Without today's check-in, today's reminders are due again.
            ReminderNotificationService.refreshNotificationsForAllReminders()
            if deleting.count == 1, let day {
                toast = .removed(habit: habit.name, on: day) { restore(deleted) }
            } else {
                toast = .removed("Removed", "\(deleting.count) check-ins") { restore(deleted) }
            }
        }
    }

    private func restore(_ deleted: Habit.Deleted) {
        do {
            try habit.restore(deleted, context: modelContext)
        } catch {
            toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }

    /// Deletes the check-ins through the given day, or all of them with no day.
    private func deleteCheckIns(throughDay lastDay: Date?) {
        let checkInCount: Int
        do {
            checkInCount = try habit.removeCheckIns(throughDate: lastDay, context: modelContext)
        } catch {
            toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        // It asked first, so it has no Undo.
        toast = .removed("Deleted", "\(checkInCount) check-in\(checkInCount == 1 ? "" : "s")")
    }
}

#Preview {
    HabitDetailsCheckInsView(habit: PreviewData.habit)
        .modelContainer(.preview)
}
