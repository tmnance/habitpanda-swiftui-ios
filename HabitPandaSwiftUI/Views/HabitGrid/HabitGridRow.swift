import SwiftData
import SwiftUI

/// A habit's row: its title, which stays in view while the days scroll sideways, above a cell for each day.
struct HabitGridRow: View {
    let habit: Habit
    let row: GridReport.Row
    let days: [GridDay]
    /// The day whose options are open, if it's this habit's.
    let openDayOffset: Int?
    let scrollWindowWidth: CGFloat
    let grid: HabitGridModel

    var body: some View {
        let name = habit.name
        HStack(spacing: 0) {
            ForEach(days) { day in
                HabitGridCell(
                    cell: row.cell(day.offset), day: day, isOpen: day.offset == openDayOffset, habit: habit,
                    habitName: name, grid: grid)
            }
        }
        .overlay(alignment: .bottom) { GridRowDivider() }
        .overlay(alignment: .topTrailing) {
            GeometryReader { geometry in
                HabitGridTitle(
                    habit: habit, today: days.last, canSnooze: row.canTakeDayOff(days.count - 1), grid: grid
                )
                .frame(width: scrollWindowWidth)
                .offset(x: titleOffset(in: geometry.frame(in: .named("ScrollViewSpace"))))
            }
            // VoiceOver reads the habit before its days.
            .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
    }

    private func titleOffset(in scrollFrame: CGRect) -> CGFloat {
        if scrollFrame.minX > 0 {  // fix leading overflow scrolling
            return 0
        }
        if scrollFrame.maxX < scrollWindowWidth {  // fix trailing overflow scrolling
            return scrollFrame.width - scrollWindowWidth
        }
        return -1 * scrollFrame.minX
    }
}

struct GridRowDivider: View {
    var body: some View {
        Divider()
            .frame(maxWidth: .infinity, maxHeight: 1)
            .background(.hairline)
    }
}

/// Opens the habit's details. Holding it opens what can be done with the habit; check-ins are the cells'.
private struct HabitGridTitle: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Router.self) private var router

    let habit: Habit
    let today: GridDay?
    let canSnooze: Bool
    let grid: HabitGridModel

    var body: some View {
        HStack(spacing: 0) {
            NavigationLink(value: habit) {
                HStack(spacing: 0) {
                    TimeWindowShortDisplayView(timeWindows: habit.orderedTimeWindows)
                        .padding(.horizontal, 4)
                        .frame(width: 50)

                    Text(habit.name)
                        .font(.system(size: 15))
                        .lineLimit(2)
                        .frame(height: Constants.minTappableDimension)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .multilineTextAlignment(.leading)
                }
            }
            .contextMenu {
                if canSnooze, let today {
                    Button("Snooze for today", systemImage: "zzz") {
                        grid.takeDayOff(habit, on: today, context: modelContext)
                    }
                }
                Button("Edit habit", systemImage: "pencil") {
                    grid.habitToEdit = habit
                }
                Button("Reminders", systemImage: "bell") {
                    router.path.append(HabitReminders(habit: habit))
                }
            }
            Text("🎯\n\(habit.frequencyPerWeek)x/wk")
                .font(.system(size: 13, weight: .thin))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 10)
        }
        // The title floats over the cells, which show through it. The grid's own redesign puts the name on a line of
        // its own.
        .background(.grid.opacity(0.6))
    }
}

/// One day of a habit. The title covers the upper half, so the lower half is what's tapped.
private struct HabitGridCell: View {
    @Environment(\.modelContext) private var modelContext
    @State private var isPressed = false

    let cell: GridReport.Cell
    let day: GridDay
    let isOpen: Bool
    let habit: Habit
    let habitName: String
    let grid: HabitGridModel

    var body: some View {
        HabitGridMark(cell: cell)
            .frame(width: 50, height: Constants.minTappableDimension, alignment: .bottom)
            .background(isPressed ? Color.controlFill : .clear)
            .border(isOpen ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), width: 2)
            .contentShape(.rect)
            .onTapGesture {
                grid.tap(habit, on: day, context: modelContext)
            }
            // Longer than the two-finger feedback hold (0.5 s), which cancels what its fingers rest on: a capture
            // must not open a day's options.
            .onLongPressGesture(minimumDuration: 0.6) {
                grid.open(habit, on: day)
            } onPressingChanged: { pressing in
                isPressed = pressing
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(habitName), \(day.spoken), \(cell.spoken)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                grid.tap(habit, on: day, context: modelContext)
            }
            .accessibilityAction(named: "Day options") {
                grid.open(habit, on: day)
            }
            .padding(.top, Constants.minTappableDimension)
            .background(day.background)
    }
}

/// What a cell shows for its day.
private struct HabitGridMark: View {
    @Environment(\.colorScheme) private var colorScheme

    let cell: GridReport.Cell

    var body: some View {
        ZStack {
            switch cell {
            case .done(let count):
                Image("checkmark-icon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 25, height: 33.5)
                    .padding(.bottom, 5)
                if count > 1 {
                    Text("\(count)")
                        .foregroundStyle(.text)
                        .font(.system(size: 10))
                        .frame(width: 25, height: 33.5, alignment: .bottomTrailing)
                        .padding(.bottom, 5)
                }
            case .missed(let count):
                symbol("❌")
                    .padding(.top, 3)
                    .padding(.bottom, 2)
                if count > 1 {
                    Text("\(count)")
                        .foregroundStyle(.text)
                        .font(.system(size: 10))
                        .frame(width: 35, height: 44, alignment: .bottomTrailing)
                        .padding(.bottom, 2)
                }
            case .value(let value):
                symbol(value)
            case .dayOff:
                symbol("💤")
                    .brightness(colorScheme == .dark ? 0.4 : 0.0)
                    .opacity(0.5)
            case .empty:
                Color.clear
            case .beforeStart:
                Image("disabled-diag-stripe")
                    .resizable(resizingMode: .tile)
                    .frame(width: 50, height: 44)
                    .opacity(0.05)
            }
        }
    }

    private func symbol(_ text: String) -> some View {
        Text(text)
            .frame(width: 50, height: 44)
            .scaledToFill()
            .minimumScaleFactor(0.5)
    }
}
