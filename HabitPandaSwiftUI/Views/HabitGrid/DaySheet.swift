import SwiftData
import SwiftUI

/// One day's options for a habit, from the grid: check in, or the values for a graded habit; missed, for a pass or
/// fail habit; day off; and the day's check-ins, each with Remove. The day's answer is marked among them.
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
        // A grade, a sentiment, or a pass or a miss is the day's one answer, marked here; picking another replaces it.
        let answers = type.holdsOneAnswerADay ? type.answers(in: checkIns) : []
        NavigationStack {
            List {
                Section {
                    if type.asksForValue {
                        HStack {
                            ForEach(type.options, id: \.self) { value in
                                valueButton(value, isAnswer: answers.contains(value))
                            }
                        }
                    } else {
                        Button("Check in", systemImage: "checkmark") {
                            grid.checkIn(habit, on: day, value: type.doneValue, context: modelContext)
                        }
                        .markedAsAnswer(type.doneValue.map(answers.contains) ?? false)
                    }
                    if type == .successOrFailure {
                        Button("Missed", systemImage: "xmark") {
                            grid.checkIn(habit, on: day, value: "❌", context: modelContext)
                        }
                        .markedAsAnswer(answers.contains("❌"))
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

    /// A grade or sentiment, filled in when it's the day's answer.
    @ViewBuilder
    private func valueButton(_ value: String, isAnswer: Bool) -> some View {
        let button = Button {
            grid.checkIn(habit, on: day, value: value, context: modelContext)
        } label: {
            Text(value)
                .font(.title2)
                .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension)
        }
        .accessibilityAddTraits(isAnswer ? .isSelected : [])
        if isAnswer {
            button.buttonStyle(.borderedProminent)
        } else {
            button.buttonStyle(.bordered)
        }
    }
}

extension View {
    /// Marks the day's answer among the options of a pass or fail habit.
    @ViewBuilder
    fileprivate func markedAsAnswer(_ isAnswer: Bool) -> some View {
        if isAnswer {
            badge("Current").accessibilityAddTraits(.isSelected)
        } else {
            self
        }
    }
}

#Preview {
    let days = GridDay.days(from: .yesterday, through: .today, calendar: .current)
    DaySheet(openDay: .init(habit: PreviewData.habit, day: days[1]), grid: HabitGridModel())
        .modelContainer(.preview)
}
