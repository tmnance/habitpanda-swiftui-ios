import SwiftData
import SwiftUI

/// A habit's row: its line, with the name, times of day, and progress, which stays in view while the days scroll
/// sideways, above a cell for each day. The columns' fills are behind the rows, so they show through the line.
struct HabitGridRow: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let habit: Habit
    let row: GridReport.Row
    let days: [GridDay]
    /// The day whose options are open, if it's this habit's.
    let openDayOffset: Int?
    let metrics: GridMetrics
    /// How wide the grid shows, which the habit's line keeps to.
    let visibleWidth: CGFloat
    /// What the habit's stars just did, to play on today.
    let effect: PriorityEffect?
    let grid: HabitGridModel

    var body: some View {
        let name = habit.name
        // How far the line can follow the scroll before the row ends.
        let farthest = max(0, CGFloat(days.count) * metrics.cellWidth - visibleWidth)
        VStack(alignment: .leading, spacing: 0) {
            HabitGridLine(habit: habit, row: row, today: days.last, grid: grid)
                .frame(width: visibleWidth, alignment: .leading)
                // See-through, so the columns' fills carry on behind the name, faintly, and today's column runs from
                // top to bottom. Solid with Reduce Transparency.
                .background(.grid.opacity(reduceTransparency ? 1 : Theme.nameLineOpacity))
                .visualEffect { content, proxy in
                    // The scroll view's left edge, from the line's own: the line moves there, within the row.
                    let scrolled = proxy.bounds(of: .scrollView)?.minX ?? 0
                    return content.offset(x: min(max(scrolled, 0), farthest))
                }
            HStack(spacing: 0) {
                ForEach(days) { day in
                    HabitGridCell(
                        cell: row.cell(day.offset), priority: row.priority(day.offset),
                        isNotStarted: row.isNotStarted(day.offset), day: day, isOpen: day.offset == openDayOffset,
                        effect: day.isToday ? effect : nil, metrics: metrics, habit: habit, habitName: name, grid: grid)
                }
            }
        }
        .overlay(alignment: .bottom) { GridRowDivider() }
        .accessibilityElement(children: .contain)
    }
}

struct GridRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(.hairline)
            .frame(height: 1)
    }
}

/// The habit's name, with its times of day and its progress at the end. It opens the habit's details, and holding it
/// opens what can be done with the habit; check-ins are the cells'. At the accessibility sizes the times of day and
/// progress go under the name.
private struct HabitGridLine: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    let row: GridReport.Row
    let today: GridDay?
    let grid: HabitGridModel

    var body: some View {
        let progress = row.progress
        let target = habit.target
        let timeWindows = habit.orderedTimeWindows
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 10))
        NavigationLink(value: habit) {
            layout {
                Text(habit.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    if !timeWindows.isEmpty {
                        Text(timeWindows.map(\.displayEmoji).joined())
                    }
                    Text(
                        "\(Text(Amount.text(progress)).fontWeight(.semibold).foregroundStyle(.text)) of \(target.goalWords)"
                    )
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.smallText)
                .fixedSize()
            }
            .padding(EdgeInsets(top: 4, leading: 16, bottom: 2, trailing: 12))
            .frame(minHeight: Constants.minTappableDimension)
        }
        .buttonStyle(.row)
        .contextMenu {
            if today != nil {
                priorityButton(hasSymbol: true)
            }
            if let today, row.canTakeDayOff(today.offset) {
                Button("Day Off", systemImage: "zzz") {
                    grid.takeDayOff(habit, on: today, context: modelContext)
                }
            }
            Button("Edit Habit", systemImage: "pencil") {
                grid.habitToEdit = habit
            }
            Button("Reminders", systemImage: "bell") {
                router.path.append(HabitReminders(habit: habit))
            }
        }
        // One heading a habit, so the headings rotor goes from habit to habit, with today's actions on it.
        .accessibilityLabel(habit.name)
        .accessibilityValue(spoken(progress: progress, target: target, timeWindows: timeWindows))
        .accessibilityAddTraits(.isHeader)
        .accessibilityActions {
            if let today {
                // The same tap as today's cell, which takes a done-or-not habit's check-in back once it's done.
                let takesBack = habit.isDoneOrNot && row.hasCheckIn(today.offset)
                Button(takesBack ? "Remove Check-In" : "Check In") { grid.tap(habit, on: today, context: modelContext) }
                Button("Day Options") { grid.open(habit, on: today) }
                priorityButton(hasSymbol: false)
            }
            Button("Edit") { grid.habitToEdit = habit }
            Button("Reminders") { router.path.append(HabitReminders(habit: habit)) }
        }
    }

    /// Makes the habit one of today's priorities, or takes it off them, as today's options do.
    @ViewBuilder private func priorityButton(hasSymbol: Bool) -> some View {
        let isPriority = today.flatMap { row.priority($0.offset) } != nil
        let words = PriorityWords(isPriority: isPriority)
        let toggle = { grid.setPriority(!isPriority, for: habit, context: modelContext) }
        if hasSymbol {
            Button(words.button, systemImage: words.symbol, action: toggle)
        } else {
            Button(words.button, action: toggle)
        }
    }

    private func spoken(progress: Double, target: HabitTarget, timeWindows: [TimeWindow]) -> String {
        var parts: [String] = []
        if let today {
            parts.append("today \(row.cell(today.offset).spoken(isToday: true))")
            if row.priority(today.offset) != nil {
                parts.append("priority")
            }
        }
        parts.append("\(target.progress(progress)) in the last 7 days")
        if !timeWindows.isEmpty {
            parts.append(timeWindows.map(\.displayName).formatted(.list(type: .and)))
        }
        return parts.joined(separator: ", ")
    }
}

/// One day of a habit, on the grid and among its recent days on details. Its column's fill is behind it, drawn once for
/// the strip.
struct HabitGridCell: View {
    let cell: GridReport.Cell
    let priority: GridReport.Priority?
    /// Before the habit's first check-in, so it has the stripes.
    let isNotStarted: Bool
    let day: GridDay
    let isOpen: Bool
    /// What the habit's stars just did, to play on this cell.
    let effect: PriorityEffect?
    let metrics: GridMetrics
    let habit: Habit
    let habitName: String
    let grid: HabitGridModel

    var body: some View {
        // The cell takes its column whatever its day shows. A day before the habit's first check-in shows no mark,
        // and a frame around nothing takes no room, so the row's later days would slide left, out from under their
        // dates.
        Color.clear
            .frame(width: metrics.cellWidth, height: metrics.cellHeight)
            .overlay {
                HabitDayMark(cell: cell, asToday: day.isToday, priority: priority, effect: effect, metrics: metrics)
            }
            .background {
                if isNotStarted {
                    NotStartedStripes(column: day.offset).fill(.notStarted)
                }
            }
            .modifier(
                DayTaps(
                    cell: cell, priority: priority, day: day, isOpen: isOpen, habit: habit, habitName: habitName,
                    grid: grid)
            )
    }
}

/// What a day's mark does wherever a whole day is shown, on the grid and in a month on details: a tap and a hold are the
/// grid's, it shows when it's pressed and while its options are open, with a control's fill and a border in the tint,
/// and VoiceOver reads it as one button.
struct DayTaps: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @State private var isPressed = false

    let cell: GridReport.Cell
    let priority: GridReport.Priority?
    let day: GridDay
    let isOpen: Bool
    let habit: Habit
    let habitName: String
    let grid: HabitGridModel

    func body(content: Content) -> some View {
        content
            // A rectangle by name, as the column's fill is.
            .background(isPressed || isOpen ? Color.controlFill : .clear, in: .rect)
            // The fill alone is faint on a shaded day, so the border is what shows the press.
            .border(isPressed || isOpen ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), width: 2)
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
            .accessibilityLabel(
                "\(habitName), \(day.spoken), \(cell.spoken(isToday: day.isToday))\(priority == nil ? "" : ", priority")"
            )
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                grid.tap(habit, on: day, context: modelContext)
            }
            .accessibilityAction(named: "Day Options") {
                grid.open(habit, on: day)
            }
    }
}

/// What a cell shows for its day. Today's marks are filled, so today stands out by shape as well as by its column's
/// color; an empty today is a ring, and an empty past day a dot. Current Focus draws the day it shows as today, at the
/// end of each row. `HabitDayMark` adds a priority's stars.
struct HabitGridMark: View {
    let cell: GridReport.Cell
    /// Drawn as today is: filled, and a ring when empty.
    let asToday: Bool
    let metrics: GridMetrics

    var body: some View {
        switch cell {
        case .done(let count):
            counted(count) { check }
        case .missed(let count):
            counted(count) {
                if asToday {
                    disc(.missed) { symbol("xmark", in: metrics.disc * 0.68, color: .grid) }
                } else {
                    symbol("xmark", in: metrics.mark, color: .missed)
                }
            }
        case .grade(let letter) where !letter.isEmpty:
            if asToday {
                disc(.doneFilled) {
                    Text(letter)
                        .font(.system(size: metrics.disc * 0.6, weight: .bold))
                        .foregroundStyle(.onDoneFilled)
                }
            } else {
                Text(letter)
                    .font(.body)
                    .foregroundStyle(.text)
            }
        case .mood(let emoji) where !emoji.isEmpty:
            Text(emoji)
                .font(.title3)
        case .grade, .mood:
            // A value recorded without one, from before values were required.
            check
        case .number(let amount, _):
            number(Amount.short(amount))
        case .dayOff:
            symbol("zzz", in: metrics.mark, color: .dayOff)
        case .empty, .beforeStart:
            if asToday {
                Circle()
                    .strokeBorder(.ring, lineWidth: metrics.disc / 10)
                    .frame(width: metrics.disc, height: metrics.disc)
            } else if cell == .empty {
                Circle()
                    .fill(.dot)
                    .frame(width: metrics.dot, height: metrics.dot)
            }
        }
    }

    /// An amount: today's on a filled pill, as wide as it needs and as tall as today's disc, and a past day's as its
    /// number. One short of the habit's amount looks the same, as a low grade does.
    @ViewBuilder private func number(_ text: String) -> some View {
        if asToday {
            Text(text)
                .font(.system(size: metrics.disc * 0.48, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.onDoneFilled)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, metrics.disc * 0.22)
                .frame(minWidth: metrics.disc)
                .frame(height: metrics.disc)
                .background(.doneFilled, in: .capsule)
                // The pill hugs the number, which gets smaller before the pill outgrows the cell.
                .frame(maxWidth: metrics.cellWidth - 4)
        } else {
            Text(text)
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: metrics.cellWidth - 4)
        }
    }

    @ViewBuilder private var check: some View {
        if asToday {
            disc(.doneFilled) { symbol("checkmark", in: metrics.disc * 0.68, color: .onDoneFilled) }
        } else {
            symbol("checkmark", in: metrics.mark, color: .doneDrawn)
        }
    }

    /// A day checked in more than once has the count beside its mark, just past the mark's box: today's disc, or a
    /// past day's box.
    private func counted(_ count: Int, @ViewBuilder _ mark: () -> some View) -> some View {
        mark()
            .overlay(alignment: .leading) {
                if count > 1 {
                    Text("\(count)")
                        .font(.caption2.bold())
                        .monospacedDigit()
                        .foregroundStyle(.text)
                        .fixedSize()
                        .offset(x: (asToday ? metrics.disc : metrics.mark) + 1)
                }
            }
    }

    /// A filled disc the size of today's ring, with the mark on it.
    private func disc(_ fill: Color, @ViewBuilder _ mark: () -> some View) -> some View {
        Circle()
            .fill(fill)
            .frame(width: metrics.disc, height: metrics.disc)
            .overlay { mark() }
    }

    private func symbol(_ name: String, in size: CGFloat, color: Color) -> some View {
        MarkSymbol(name: name, size: size, color: color)
    }
}

/// A mark drawn in a box of `size`, at the weight that gives it a line about an eighth of the box: on the grid, and on
/// a tile in the day's options. What it means is in the label of what holds it.
struct MarkSymbol: View {
    let name: String
    let size: CGFloat
    let color: Color

    var body: some View {
        Image(systemName: name)
            .resizable()
            .scaledToFit()
            .fontWeight(.bold)
            .foregroundStyle(color)
            .frame(width: size * 0.62, height: size * 0.62)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
