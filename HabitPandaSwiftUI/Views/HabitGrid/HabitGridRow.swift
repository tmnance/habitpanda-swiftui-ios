import SwiftData
import SwiftUI

/// A habit's row: its line, with the picture, name, times of day, and progress, which stays in view while the days scroll
/// sideways, above a cell for each day, and a hairline under them. The columns' fills are behind the rows, so they show
/// through the line.
struct HabitGridRow: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let habit: Habit
    let row: GridReport.Row
    let days: [GridDay]
    /// The day whose options are open, if it's this habit's.
    let openDayOffset: Int?
    let metrics: GridMetrics
    /// With more than eight habits, each has a shorter line.
    let isCloser: Bool
    /// How wide the grid shows, which the habit's line keeps to.
    let visibleWidth: CGFloat
    /// What the habit's stars just did, to play on today.
    let effect: PriorityEffect?
    /// What a check-in just made in this row set off.
    let celebration: Celebration?
    let grid: HabitGridModel

    var body: some View {
        let name = habit.name
        // How far the line can follow the scroll before the row ends.
        let farthest = max(0, CGFloat(days.count) * metrics.cellWidth - visibleWidth)
        VStack(alignment: .leading, spacing: 0) {
            HabitGridLine(
                habit: habit, row: row, today: days.last, metrics: metrics, isCloser: isCloser,
                celebration: celebration, grid: grid
            )
            .frame(width: visibleWidth, alignment: .leading)
            .visualEffect { content, proxy in
                // The scroll view's left edge, from the line's own: the line moves there, within the row.
                let scrolled = proxy.bounds(of: .scrollView)?.minX ?? 0
                return content.offset(x: min(max(scrolled, 0), farthest))
            }
            // The week's badge can hang under a long name, over the days and whatever they show.
            .zIndex(2)
            HStack(spacing: 0) {
                ForEach(days) { day in
                    HabitGridCell(
                        cell: row.cell(day.offset), priority: row.priority(day.offset),
                        isNotStarted: row.isNotStarted(day.offset), day: day,
                        ring: day.isToday ? row.ring(day.offset) : nil, isLowMood: row.isLowMood(day.offset),
                        tapHint: day.isToday ? row.tapHint(day.offset) : nil, isOpen: day.offset == openDayOffset,
                        effect: day.isToday ? effect : nil, celebration: celebration?.on(day.day, in: .main),
                        place: .main, metrics: metrics, habit: habit, habitName: name, grid: grid)
                }
            }
            // Sparks fly over the hairline.
            .zIndex(1)
            GridRowDivider()
        }
        // The line's own fill, see-through, so the columns' fills carry on behind the name, faintly, and today's column
        // runs from top to bottom. Solid with Reduce Transparency. It's behind the whole row, and not the line's
        // background, which would be over the sparks that fly up into it.
        .background {
            VStack(spacing: 0) {
                Color.grid.opacity(reduceTransparency ? 1 : Theme.nameLineOpacity)
                Color.clear.frame(height: metrics.cellHeight + GridRowDivider.height)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

struct GridRowDivider: View {
    static let height: CGFloat = 1

    var body: some View {
        Rectangle()
            .fill(.hairline)
            .frame(height: Self.height)
    }
}

/// The habit's picture and name, with "New" until its first check-in, and its times of day and its progress at the end.
/// It opens the habit's details, and holding it opens what can be done with the habit; check-ins are the cells'. At the
/// accessibility sizes the times of day and progress go under the name.
private struct HabitGridLine: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// A time of day's emoji, a little larger than the words beside it.
    @ScaledMetric(relativeTo: .footnote) private var emojiSize: CGFloat = 14

    let habit: Habit
    let row: GridReport.Row
    let today: GridDay?
    let metrics: GridMetrics
    let isCloser: Bool
    /// What a check-in just made in this row set off, whichever its day: the badge says what it added.
    let celebration: Celebration?
    let grid: HabitGridModel

    var body: some View {
        let progress = row.progress
        let target = habit.target
        let timeWindows = habit.orderedTimeWindows
        let isStacked = dynamicTypeSize.isAccessibilitySize
        NavigationLink(value: habit) {
            Group {
                if isStacked {
                    VStack(alignment: .leading, spacing: 2) {
                        name(isStacked: true)
                        // One under the other once they don't fit side by side.
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 7) { details(progress: progress, target: target, timeWindows: timeWindows) }
                            VStack(alignment: .leading, spacing: 2) {
                                details(progress: progress, target: target, timeWindows: timeWindows)
                            }
                        }
                    }
                    .overlay(alignment: .bottomTrailing) { WeekBadge(celebration: celebration, size: .small) }
                } else {
                    GridLineLayout {
                        name(isStacked: false)
                        HStack(spacing: 7) { details(progress: progress, target: target, timeWindows: timeWindows) }
                            .fixedSize()
                        WeekBadge(celebration: celebration, size: .small)
                    }
                }
            }
            .padding(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 12))
            .frame(minHeight: metrics.lineHeight(isCloser: isCloser))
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

    /// The picture beside the name's first line at the accessibility sizes, where a name takes several.
    private func name(isStacked: Bool) -> some View {
        HStack(alignment: isStacked ? .firstTextBaseline : .center, spacing: 0) {
            HabitPictureMark(picture: row.picture, place: isCloser ? .gridCloser : .grid)
            Text(habit.name)
                .font(.body.weight(.semibold))
                .foregroundStyle(.text)
                .multilineTextAlignment(.leading)
            if row.isNew {
                NewTag()
                    .padding(.leading, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func details(progress: Double, target: HabitTarget, timeWindows: [TimeWindow]) -> some View {
        if !timeWindows.isEmpty {
            Text(timeWindows.map(\.displayEmoji).joined())
                .font(.system(size: emojiSize))
                .tracking(1)
        }
        Text("\(Text(Amount.text(progress)).fontWeight(.semibold).foregroundStyle(.text)) of \(target.goalWords)")
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(.smallText)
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
        if row.isNew {
            parts.append("new")
        }
        if let today {
            parts.append("today \(row.cell(today.offset).spokenToday(row.ring(today.offset)))")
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
    /// What today's ring says, while today is open.
    let ring: TodayRing?
    let isLowMood: Bool
    /// What a tap on today does, for VoiceOver.
    let tapHint: String?
    let isOpen: Bool
    /// What the habit's stars just did, to play on this cell.
    let effect: PriorityEffect?
    /// What the check-in just made in this cell set off.
    let celebration: Celebration?
    /// Whether it's a cell of the grid or one of the recent days on details.
    let place: Celebration.Place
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
                HabitDayMark(
                    cell: cell, asToday: day.isToday, priority: priority, ring: ring, isLowMood: isLowMood,
                    effect: effect, celebration: celebration, metrics: metrics)
            }
            .background {
                if isNotStarted {
                    NotStartedStripes(column: day.offset).fill(.notStarted)
                }
            }
            .modifier(
                DayTaps(
                    cell: cell, priority: priority, day: day, place: place, ring: ring, tapHint: tapHint,
                    isOpen: isOpen, habit: habit, habitName: habitName, grid: grid)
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
    /// Which of the day's marks this is, which a check-in made from it celebrates around.
    let place: Celebration.Place
    /// Today's ring, while today is open: how much of its share is done is read with the day.
    let ring: TodayRing?
    /// What a tap does, for today, which is what its ring says.
    let tapHint: String?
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
                grid.tap(habit, on: day, in: place, context: modelContext)
            }
            // Longer than the two-finger feedback hold (0.5 s), which cancels what its fingers rest on: a capture
            // must not open a day's options.
            .onLongPressGesture(minimumDuration: 0.6) {
                grid.open(habit, on: day, in: place)
            } onPressingChanged: { pressing in
                isPressed = pressing
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(habitName), \(day.spoken), \(spokenDay)\(priority == nil ? "" : ", priority")")
            .accessibilityHint(tapHint ?? "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                grid.tap(habit, on: day, in: place, context: modelContext)
            }
            .accessibilityAction(named: "Day Options") {
                grid.open(habit, on: day, in: place)
            }
    }

    private var spokenDay: String {
        day.isToday ? cell.spokenToday(ring) : cell.spoken(isToday: false)
    }
}
