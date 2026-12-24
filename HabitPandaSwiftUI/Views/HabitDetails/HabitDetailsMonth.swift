import SwiftData
import SwiftUI

/// What's inside the By Month card on habit details: a calendar month in the grid's marks, with how many count in each
/// week at its end, and the way to the months before and after. A day has the grid's taps, so one from long ago is fixed
/// here as it is there. At the accessibility sizes a month is a row a week, the latest first, and a row opens its days.
struct HabitDetailsMonth: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var scaledWeekWidth: CGFloat = 40
    /// The weeks whose days are open, at the accessibility sizes, by their first day.
    @State private var openWeeks: Set<Date> = []

    let habit: Habit
    let row: GridReport.Row
    let month: HabitMonth
    /// The days the row holds, the last of them today.
    let days: [GridDay]
    /// The day whose options are open, if it's one of these.
    let openDayOffset: Int?
    /// What the habit's stars just did, to play on today.
    let effect: PriorityEffect?
    /// What the habit's last check-in set off, to show here when it was one of these days that was tapped.
    let celebration: Celebration?
    let grid: HabitGridModel
    /// Shows another month, whose days have to be read first.
    let show: (HabitMonth) -> Void

    var body: some View {
        if let first = days.first, let today = days.last {
            let weeks = month.weeks(row: row, rowStart: first.date, calendar: calendar)
            VStack(alignment: .leading, spacing: 0) {
                header(today: today.date)
                if dynamicTypeSize.isAccessibilitySize {
                    ForEach(weeks.filter { $0.count != nil }.reversed()) { week in
                        weekRow(week, today: today.date)
                    }
                } else {
                    VStack(spacing: 0) {
                        weekdays
                        ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in
                            weekLine(week, row: index, today: today.date)
                        }
                    }
                    .padding(.horizontal, 4)
                }
                Text(HabitMonth.footer(target: habit.target))
                    .font(.footnote)
                    .foregroundStyle(.smallText)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
            }
        }
    }

    // MARK: - The month's name, and the way to the others

    /// The buttons go under the name at the accessibility sizes.
    private func header(today: Date) -> some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
        return layout {
            Text(month.title(calendar: calendar, locale: locale))
                .titleStyle(.sheet)
                .foregroundStyle(.text)
                .frame(maxWidth: isStacked ? nil : .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                Button("Previous Month", systemImage: "chevron.left") {
                    show(month.earlier(calendar: calendar))
                }
                .disabled(!month.canGoEarlier(firstCheckIn: habit.firstCheckInDay?.start(in: calendar)))
                Button("Next Month", systemImage: "chevron.right") {
                    show(month.later(calendar: calendar))
                }
                .disabled(!month.canGoLater(today: today, calendar: calendar))
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.round)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, isStacked ? 12 : 6)
    }

    // MARK: - Seven columns, and the week's count

    /// As wide as "Week" over it, and no wider than leaves a day its 44.
    private var weekWidth: CGFloat { min(scaledWeekWidth, 46) }

    private var weekdays: some View {
        HStack(spacing: 0) {
            // By place, since two of the letters are often the same.
            ForEach(Array(HabitMonth.weekdayLetters(calendar: calendar).enumerated()), id: \.offset) { _, letter in
                Text(letter)
                    .frame(maxWidth: .infinity)
            }
            Text("Week")
                .fixedSize()
                .frame(width: weekWidth)
        }
        .font(.caption)
        .foregroundStyle(.smallText)
        .padding(.bottom, 4)
        // Each day says its weekday, and each count its week.
        .accessibilityHidden(true)
    }

    /// `row` is the week's place in the month, which the stripes before a first check-in take theirs from.
    private func weekLine(_ week: HabitMonth.Week, row weekIndex: Int, today: Date) -> some View {
        let metrics = GridMetrics(dynamicTypeSize).inMonth
        let name = habit.name
        return HStack(spacing: 0) {
            ForEach(Array(week.days.enumerated()), id: \.element.id) { column, day in
                if let offset = day.offset {
                    MonthDay(
                        day: day, cell: row.cell(offset), priority: row.priority(offset),
                        isNotStarted: row.isNotStarted(offset), place: (column, weekIndex), gridDay: days[offset],
                        ring: days[offset].isToday ? row.ring(offset) : nil, isLowMood: row.isLowMood(offset),
                        tapHint: days[offset].isToday ? row.tapHint(offset) : nil,
                        isOpen: offset == openDayOffset, effect: days[offset].isToday ? effect : nil,
                        celebration: celebration?.on(days[offset].day, in: .month), metrics: metrics, habit: habit,
                        habitName: name, grid: grid)
                } else {
                    MonthDayNumber(day: day, isToday: false, metrics: metrics) {}
                        .accessibilityHidden(true)
                }
            }
            weekCount(week, today: today)
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) { GridRowDivider() }
    }

    @ViewBuilder private func weekCount(_ week: HabitMonth.Week, today: Date) -> some View {
        if let count = week.count {
            Text(Amount.short(count))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.text)
                .frame(width: weekWidth)
                .accessibilityLabel(
                    "\(HabitMonth.name(of: week, today: today, calendar: calendar, locale: locale)), "
                        + habit.target.progress(count))
        } else {
            Color.clear
                .frame(width: weekWidth, height: 1)
        }
    }

    // MARK: - A row a week, at the accessibility sizes

    private func weekRow(_ week: HabitMonth.Week, today: Date) -> some View {
        let isOpen = openWeeks.contains(week.start)
        let metrics = GridMetrics(dynamicTypeSize).onCard
        return VStack(alignment: .leading, spacing: 0) {
            GridRowDivider()
            Button {
                withAnimation(reduceMotion ? nil : .snappy) {
                    openWeeks.formSymmetricDifference([week.start])
                }
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(HabitMonth.name(of: week, today: today, calendar: calendar, locale: locale))
                            .foregroundStyle(.text)
                        Text(habit.target.progress(week.count ?? 0))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(.smallText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.smallText)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: metrics.row)
            }
            .buttonStyle(.row)
            .accessibilityHint(isOpen ? "Closes its days" : "Opens its days")
            if isOpen {
                ForEach(Array(week.days.reversed().enumerated()), id: \.element.id) { index, day in
                    if let offset = day.offset {
                        WeekDay(
                            cell: row.cell(offset), priority: row.priority(offset),
                            isNotStarted: row.isNotStarted(offset), place: index, day: days[offset],
                            ring: days[offset].isToday ? row.ring(offset) : nil, isLowMood: row.isLowMood(offset),
                            tapHint: days[offset].isToday ? row.tapHint(offset) : nil,
                            isOpen: offset == openDayOffset, effect: days[offset].isToday ? effect : nil,
                            celebration: celebration?.on(days[offset].day, in: .month), metrics: metrics, habit: habit,
                            grid: grid)
                    }
                }
            }
        }
    }
}

/// A day in a month's week: its number over the grid's mark, smaller. Today's cell has today's fill and a bold number,
/// the days of the months beside this one have their number in the small text color, and the days before the habit's
/// first check-in have its stripes, lined up across the weeks.
private struct MonthDay: View {
    let day: HabitMonth.Day
    let cell: GridReport.Cell
    let priority: GridReport.Priority?
    let isNotStarted: Bool
    /// The day's column in its week, and its week's row in the month.
    let place: (column: Int, row: Int)
    let gridDay: GridDay
    let ring: TodayRing?
    let isLowMood: Bool
    let tapHint: String?
    let isOpen: Bool
    let effect: PriorityEffect?
    let celebration: Celebration?
    let metrics: GridMetrics
    let habit: Habit
    let habitName: String
    let grid: HabitGridModel

    var body: some View {
        MonthDayNumber(day: day, isToday: gridDay.isToday, metrics: metrics) {
            HabitDayMark(
                cell: cell, asToday: gridDay.isToday, priority: priority, ring: ring, isLowMood: isLowMood,
                effect: effect, celebration: celebration, metrics: metrics)
        }
        .background {
            if isNotStarted {
                NotStartedStripes(column: place.column, row: place.row).fill(.notStarted)
            }
        }
        .modifier(
            DayTaps(
                cell: cell, priority: priority, day: gridDay, place: .month, ring: ring, tapHint: tapHint,
                isOpen: isOpen, habit: habit, habitName: habitName, grid: grid)
        )
        .background(
            gridDay.isToday ? Color.todayColumn : .clear, in: .rect(bottomLeadingRadius: 8, bottomTrailingRadius: 8))
    }
}

private struct MonthDayNumber<Mark: View>: View {
    let day: HabitMonth.Day
    let isToday: Bool
    let metrics: GridMetrics
    @ViewBuilder let mark: Mark

    var body: some View {
        // Room for the topmost of a priority's stars, which reaches over the ring.
        VStack(spacing: 7 * metrics.starScale) {
            Text(day.number)
                .font(.caption.weight(isToday ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(day.isInMonth ? .text : .smallText)
            Color.clear
                .frame(height: metrics.disc)
                .overlay { mark }
        }
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension)
    }
}

/// A day of an open week, as a row at the accessibility sizes: the day in words, and its mark at the end.
private struct WeekDay: View {
    let cell: GridReport.Cell
    let priority: GridReport.Priority?
    let isNotStarted: Bool
    /// The row's place among its week's, from the top, which its stripes line up by.
    let place: Int
    let day: GridDay
    let ring: TodayRing?
    let isLowMood: Bool
    let tapHint: String?
    let isOpen: Bool
    let effect: PriorityEffect?
    let celebration: Celebration?
    let metrics: GridMetrics
    let habit: Habit
    let grid: HabitGridModel

    var body: some View {
        HStack(spacing: 8) {
            Text("\(day.date.formatted(.dateTime.weekday(.abbreviated))) \(day.number)")
                .fontWeight(day.isToday ? .bold : .regular)
                .monospacedDigit()
                .foregroundStyle(.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            HabitDayMark(
                cell: cell, asToday: day.isToday, priority: priority, ring: ring, isLowMood: isLowMood,
                effect: effect, celebration: celebration, metrics: metrics
            )
            .frame(width: metrics.cellWidth)
        }
        .padding(.leading, 16)
        .frame(minHeight: metrics.cellHeight)
        .background {
            if isNotStarted {
                NotStartedStripes(column: 0, row: place).fill(.notStarted)
            }
        }
        .modifier(
            DayTaps(
                cell: cell, priority: priority, day: day, place: .month, ring: ring, tapHint: tapHint,
                isOpen: isOpen, habit: habit, habitName: habit.name, grid: grid)
        )
        .background(day.isToday ? Color.todayColumn : .clear, in: .rect)
    }
}

// MARK: - Previews

#Preview("Light") { detailsPreview() }
#Preview("Largest standard text") { detailsPreview().dynamicTypeSize(.xxxLarge) }
#Preview("Largest text") { detailsPreview().dynamicTypeSize(.accessibility5) }

private func detailsPreview() -> some View {
    NavigationStack {
        HabitDetailsView(habit: PreviewData.habit)
    }
    .modelContainer(.preview)
    .environment(Router())
    .fontDesign(.rounded)
}
