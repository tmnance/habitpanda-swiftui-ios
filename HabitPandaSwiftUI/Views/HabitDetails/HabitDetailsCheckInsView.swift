//
//  HabitDetailsCheckInsView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/11/22.
//

import CoreData
import SwiftUI

struct HabitDetailsCheckInsView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @ObservedObject var habit: Habit
    @FetchRequest var checkIns: FetchedResults<CheckIn>

    @State private var toast: FancyToast? = nil
    @State private var showBulkDeleteDialog = false
    @State private var showDatePicker = false
    @State private var selectedDate = Date()
    @State private var includeSelectedDate = false

    init(habit: Habit) {
        self.habit = habit
        _checkIns = FetchRequest(
            entity: CheckIn.entity(),
            sortDescriptors: [
                NSSortDescriptor(keyPath: \CheckIn.checkInDate, ascending: false),
                NSSortDescriptor(keyPath: \CheckIn.createdAt, ascending: false),
            ],
            predicate: NSPredicate(format: "habit == %@", habit)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if checkIns.isEmpty {
                Text("No check-ins yet").font(.title3)
                    .padding()
            } else {
                List {
                    ForEach(checkIns) { checkIn in
                        VStack(alignment: .leading) {
                            Text(getTitleText(checkIn: checkIn))
                                .font(.system(size: 17))
                            Text(getSubTitleText(checkIn: checkIn))
                                .foregroundStyle(Constants.Colors.subText)
                                .font(.system(size: 13))
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete(perform: delete(offsets:))
                }
                .listStyle(.plain)
                .padding(8)

                Button(action: {
                    showBulkDeleteDialog = true
                }) {
                    Text("Bulk Delete Check-Ins")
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
                .padding()
                .confirmationDialog(
                    "Select Bulk Delete Action",
                    isPresented: $showBulkDeleteDialog,
                    titleVisibility: .visible
                ) {
                    Button("Delete All (\(checkIns.count))", role: .destructive) {
                        deleteCheckIns(throughDay: nil)
                    }
                    Button("Delete Through Date") {
                        selectedDate = Date.today
                        includeSelectedDate = false
                        showDatePicker = true
                    }
                    Button("Cancel", role: .cancel) {}
                }
            }
        }
        .toastView(toast: $toast)
        .sheet(isPresented: $showDatePicker) {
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
                    Button(action: {
                        showDatePicker = false
                    }) {
                        Text("Cancel")
                            .font(.system(size: 15))
                            .foregroundStyle(Constants.Colors.checkInButtonText)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .frame(height: Constants.comfortableTappableDimension)
                            .overlay {
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Constants.Colors.checkInButtonBorder, lineWidth: 1)
                            }
                    }

                    Spacer()

                    Button(action: {
                        deleteCheckIns(throughDay: lastDayToDelete)
                        showDatePicker = false
                    }) {
                        Text("Confirm")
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
                }
                .padding(.horizontal, 20)
                .padding(.vertical)
            }
        }
    }

    private func getTitleText(checkIn: CheckIn) -> String {
        guard let checkInDate = checkIn.checkInDate else { return "" }
        return DateHelper.getDateString(checkInDate) + " — " + checkIn.type.descriptionWithCheckInValue(checkIn.value)
    }

    private func getSubTitleText(checkIn: CheckIn) -> String {
        guard let createdAt = checkIn.createdAt else { return "" }
        var subTitleText = createdAt.formatted(.dateTime.hour().minute())
        if checkIn.wasAddedForPriorDate() {
            let dayOffset = checkIn.getAddedVsCheckInDateDayOffset()
            subTitleText = "*\(subTitleText) (added \(dayOffset) day\(dayOffset == 1 ? "" : "s") later)"
        }
        return subTitleText
    }

    // The counts come from the list already loaded, by calendar day, as `Habit.removeCheckIns` deletes.

    private func getIncludeCheckInsFromSelectedDateText() -> String {
        let checkInCount = checkIns.count(onDay: selectedDate, calendar: .current)
        return "Also delete the \(checkInCount) check-in\(checkInCount == 1 ? "" : "s") from this date?"
    }

    private func hasCheckInsOnSelectedDate() -> Bool {
        checkIns.count(onDay: selectedDate, calendar: .current) > 0
    }

    /// The selected day, or the day before it when the selected day's check-ins stay.
    private var lastDayToDelete: Date {
        includeSelectedDate
            ? selectedDate : (Calendar.current.date(byAdding: .day, value: -1, to: selectedDate) ?? selectedDate)
    }

    private func getCheckInsDeletedThroughDateText() -> String {
        let checkInCount = checkIns.count(throughDay: lastDayToDelete, calendar: .current)
        return "\(checkInCount) check-in\(checkInCount == 1 ? "" : "s") will be deleted"
    }

    private func delete(offsets: IndexSet) {
        withAnimation {
            do {
                try habit.deleteCheckIns(offsets.map { checkIns[$0] }, context: viewContext)
            } catch {
                toast = FancyToast.errorMessage(error.localizedDescription)
            }
        }
    }

    /// Deletes the check-ins through the given day, or all of them with no day.
    private func deleteCheckIns(throughDay lastDay: Date?) {
        let checkInCount = lastDay.map { checkIns.count(throughDay: $0, calendar: .current) } ?? checkIns.count
        do {
            try habit.removeCheckIns(throughDate: lastDay, context: viewContext)
        } catch {
            toast = FancyToast.errorMessage(error.localizedDescription)
            return
        }
        toast = FancyToast(
            type: .success,
            message: "\(checkInCount) check-in\(checkInCount == 1 ? "" : "s") deleted",
            duration: 2,
            tapToDismiss: true
        )
    }
}

#Preview {
    HabitDetailsCheckInsView(habit: Habit.example)
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
