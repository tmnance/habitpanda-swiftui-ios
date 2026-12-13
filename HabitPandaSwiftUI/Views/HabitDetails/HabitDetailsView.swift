//
//  HabitDetailsView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

struct HabitDetailsView: View {
    enum TabOption: Hashable {
        case summary, checkIns, reminders
    }
    @Environment(\.modelContext) private var modelContext

    let habit: Habit
    @State private var selectedTab: TabOption
    @State private var toast: FancyToast? = nil
    @State private var isEditHabitViewPresented = false
    @State private var currentDate = Date.today

    private var checkInDateOptions: [Date] {
        Array(0...4).compactMap { Calendar.current.date(byAdding: .day, value: (-1 * $0), to: currentDate) }
    }
    @Query var mostRecentCheckIns: [CheckIn]

    init(habit: Habit, tab: TabOption = .summary) {
        self.habit = habit
        self.selectedTab = tab
        // The habit's latest check-in: one row.
        let habitID = habit.persistentModelID
        var latest = FetchDescriptor<CheckIn>(
            predicate: #Predicate { $0.habit.persistentModelID == habitID },
            sortBy: [SortDescriptor(\.checkInDate, order: .reverse)])
        latest.fetchLimit = 1
        _mostRecentCheckIns = Query(latest)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: 0) {
                    TimeWindowShortDisplayView(timeWindows: habit.orderedTimeWindows)
                        .padding(.trailing, 4)
                        .frame(width: 40)
                    Text(habit.name)
                        .font(.system(size: 20))
                        .lineLimit(3)
                }
                Spacer()
                Menu {
                    CheckInMenuContent(
                        habit: habit,
                        checkInDateOptions: checkInDateOptions,
                        showSnooze: (!anyCheckInsToday() && !isTodayOff()),
                        onSuccessToast: { message in
                            toast = FancyToast(type: .success, message: message, duration: 2, tapToDismiss: true)
                        },
                        onErrorToast: { message in
                            toast = FancyToast.errorMessage(message)
                        }
                    )
                } label: {
                    Text("Check In!")
                        .font(.system(size: 15))
                        .foregroundStyle(Constants.Colors.checkInButtonText)
                        .padding(12)
                        .frame(height: Constants.comfortableTappableDimension)
                        .overlay {
                            RoundedRectangle(cornerRadius: 15)
                                .stroke(Constants.Colors.checkInButtonBorder, lineWidth: 1)
                        }
                }
                .frame(height: Constants.comfortableTappableDimension)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)

            Picker("", selection: $selectedTab) {
                Text("Summary").tag(TabOption.summary)
                Text("Check-ins").tag(TabOption.checkIns)
                Text("Reminders").tag(TabOption.reminders)
            }
            .pickerStyle(.segmented)

            switch selectedTab {
            case .summary:
                HabitDetailsSummaryView(habit: habit)
            case .checkIns:
                // Starts over on a new day: its dates are named from today, and no form opens from it.
                HabitDetailsCheckInsView(habit: habit)
                    .id(currentDate)
            case .reminders:
                HabitDetailsRemindersView(habit: habit)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .toastView(toast: $toast)
        .fullScreenCover(isPresented: $isEditHabitViewPresented) {
            HabitAddEditView(habitToEdit: habit)
        }
        .onNewDay {
            withAnimation {
                currentDate = Date.today
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    isEditHabitViewPresented.toggle()
                }
            }
        }
        .navigationTitle("Habit Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    func anyCheckInsToday() -> Bool {
        return mostRecentCheckIns.first?.checkInDate == currentDate
    }

    func isTodayOff() -> Bool {
        if let mostRecentCheckIn = mostRecentCheckIns.first {
            if mostRecentCheckIn.checkInDate == currentDate {
                return mostRecentCheckIn.type == .dayOff
            }
            let cooldownDays = Int(habit.checkInCooldownDays ?? 0)
            if cooldownDays > 0,
                let dayDelta = Calendar.current.dateComponents(
                    [.day], from: mostRecentCheckIn.checkInDate, to: currentDate
                ).day,
                dayDelta <= cooldownDays
            {
                return true
            }
        }
        if habit.hasInactiveDaysOfWeek {
            let currentDayOffset = DayOfWeek.convertWeekdayToOffset(
                Calendar.current.component(.weekday, from: currentDate))
            return !habit.isActiveOnDay(currentDayOffset)
        }
        return false
    }
}

#Preview {
    NavigationStack {
        HabitDetailsView(habit: PreviewData.habit)
    }
    .modelContainer(.preview)
}
