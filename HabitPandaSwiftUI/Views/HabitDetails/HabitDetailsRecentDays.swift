import SwiftUI

/// A habit's recent days on its details: the grid's dates and cells for this one habit, with the grid's taps. Today is
/// at the right edge, and the days before it are a swipe away. At the default text size the last 7 days show whole,
/// the ones its progress counts.
struct HabitDetailsRecentDays: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    let row: GridReport.Row
    /// The last of the days the row holds.
    let days: ArraySlice<GridDay>
    /// The day whose options are open, if it's one of these.
    let openDayOffset: Int?
    /// What the habit's stars just did, to play on today.
    let effect: PriorityEffect?
    /// What the habit's last check-in set off, to show here when it was one of these days that was tapped.
    let celebration: Celebration?
    let grid: HabitGridModel

    var body: some View {
        let metrics = GridMetrics(dynamicTypeSize).inRecentDays
        let name = habit.name
        ScrollView(.horizontal) {
            VStack(alignment: .leading, spacing: 0) {
                // With room for today's chip to clear the card's rounded corner.
                HabitGridHeader(
                    days: Array(days), metrics: metrics, openDayOffset: openDayOffset, base: .card, topRoom: 8)
                HStack(spacing: 0) {
                    ForEach(days) { day in
                        HabitGridCell(
                            cell: row.cell(day.offset), priority: row.priority(day.offset),
                            isNotStarted: row.isNotStarted(day.offset), day: day,
                            ring: day.isToday ? row.ring(day.offset) : nil, isLowMood: row.isLowMood(day.offset),
                            tapHint: day.isToday ? row.tapHint(day.offset) : nil,
                            isOpen: day.offset == openDayOffset, effect: day.isToday ? effect : nil,
                            celebration: celebration?.on(day.day, in: .recentDays), place: .recentDays,
                            metrics: metrics, habit: habit, habitName: name, grid: grid)
                    }
                }
                .background { GridColumnFills(days: Array(days), metrics: metrics) }
            }
        }
        .defaultScrollAnchor(.trailing)
        .scrollIndicators(.hidden)
        // The columns change width with the text: back to today.
        .id(metrics)
    }
}
