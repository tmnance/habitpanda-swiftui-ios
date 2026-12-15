import SwiftData
import SwiftUI

/// One day's options for a habit, from the grid: check in, or the values for a graded habit; missed, for a pass or
/// fail habit; day off; and the day's check-ins, each with Remove.
struct DaySheet: View {
    @Environment(\.modelContext) private var modelContext

    let habit: Habit
    let day: GridDay
    let grid: HabitGridModel
    /// The day's check-ins, live, so a removed one leaves the list.
    @Query private var checkIns: [CheckIn]

    init(openDay: HabitGridModel.OpenDay, grid: HabitGridModel) {
        habit = openDay.habit
        day = openDay.day
        self.grid = grid
        _checkIns = Query(CheckIn.onDay(openDay.day.date, of: openDay.habit, calendar: .current))
    }

    var body: some View {
        let type = habit.checkInType
        let canTakeDayOff = grid.report.row(for: habit).canTakeDayOff(day.offset)
        NavigationStack {
            List {
                Section {
                    if type.asksForValue {
                        HStack {
                            ForEach(type.options, id: \.self) { value in
                                Button {
                                    grid.checkIn(habit, on: day, value: value, context: modelContext)
                                } label: {
                                    Text(value)
                                        .font(.title2)
                                        .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    } else {
                        Button("Check in", systemImage: "checkmark") {
                            grid.checkIn(habit, on: day, value: type.doneValue, context: modelContext)
                        }
                    }
                    if type == .successOrFailure {
                        Button("Missed", systemImage: "xmark") {
                            grid.checkIn(habit, on: day, value: "❌", context: modelContext)
                        }
                    }
                    Button("Day off", systemImage: "zzz") {
                        grid.takeDayOff(habit, on: day, context: modelContext)
                    }
                    .disabled(!canTakeDayOff)
                    .foregroundStyle(canTakeDayOff ? Constants.Colors.tint : Color(.tertiaryLabel))
                }
                if !checkIns.isEmpty {
                    Section("This day") {
                        ForEach(checkIns) { checkIn in
                            HStack {
                                Text(checkIn.type.descriptionWithCheckInValue(checkIn.value))
                                Spacer()
                                Button("Remove", role: .destructive) {
                                    grid.remove(checkIn, from: habit, context: modelContext)
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
            .navigationTitle(habit.name)
            .navigationSubtitle(day.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) {
                        grid.openDay = nil
                    }
                }
            }
        }
        .toastView(toast: Bindable(grid).dayToast)
        .onDisappear { grid.dayToast = nil }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    let days = GridDay.days(from: .yesterday, through: .today, calendar: .current)
    DaySheet(openDay: .init(habit: PreviewData.habit, day: days[1]), grid: HabitGridModel())
        .modelContainer(.preview)
}
