import SwiftData
import SwiftUI

/// Today, at the top of a habit's details: today's mark and what today holds, in words, then the buttons its type
/// needs. A plain habit has Check In and Day Options; a pass or fail habit has them until today has its answer, then
/// Change; a grade or mood habit has its five values, today's marked, so one tap records one, and Day Options under them.
/// The values are in rows when the owner wrote what they mean.
struct HabitDetailsToday: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    let row: GridReport.Row
    let today: GridDay
    /// What the habit's stars just did, to play on today's mark.
    let effect: PriorityEffect?
    let grid: HabitGridModel

    var body: some View {
        let metrics = GridMetrics(dynamicTypeSize)
        let priority = row.priority(today.offset)
        let status = TodayStatus(type: habit.checkInType, row: row, today: today, calendar: .current)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: 12) {
                // The words say what it shows: VoiceOver would read a letter or a count twice.
                HabitDayMark(
                    cell: row.cell(today.offset), asToday: true, priority: priority, effect: effect, metrics: metrics
                )
                .frame(width: metrics.disc, height: metrics.disc)
                // The stars reach past the mark, and at the accessibility sizes past the card's edge too.
                .padding(.leading, priority == nil ? 0 : max((metrics.cellWidth - metrics.disc) / 2 - 16, 0))
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(status.words)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.text)
                    if let why = status.why {
                        Text(why)
                            .font(.subheadline)
                            .foregroundStyle(.smallText)
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(priority == nil ? "" : "Priority")
            buttons(status, metrics)
        }
    }

    @ViewBuilder
    private func buttons(_ status: TodayStatus, _ metrics: GridMetrics) -> some View {
        switch status.buttons {
        case .checkInAndDayOptions:
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
            layout {
                Button {
                    grid.checkIn(habit, on: today, value: habit.checkInType.doneValue, context: modelContext)
                } label: {
                    Text("Check In").frame(maxWidth: .infinity)
                }
                .buttonStyle(.main)
                dayOptions("Day Options")
            }
            .fixedSize(horizontal: false, vertical: true)
        case .change:
            dayOptions("Change")
        case .values:
            VStack(spacing: 12) {
                if habit.hasMeanings {
                    ValueRows(habit: habit, answers: Set([status.answer].compactMap(\.self)), metrics: metrics) {
                        grid.checkIn(habit, on: today, value: $0, context: modelContext)
                    }
                } else {
                    values(answer: status.answer, metrics)
                }
                dayOptions("Day Options")
            }
        }
    }

    private func dayOptions(_ name: String) -> some View {
        Button {
            grid.open(habit, on: today)
        } label: {
            Text(name).frame(maxWidth: .infinity)
        }
        .buttonStyle(.second)
    }

    /// The five values in a row, or at the accessibility sizes in two rows of three and two, each as wide as the
    /// others.
    private func values(answer: String?, _ metrics: GridMetrics) -> some View {
        let type = habit.checkInType
        let options = type.options
        let rows =
            dynamicTypeSize.isAccessibilitySize ? [Array(options.prefix(3)), Array(options.dropFirst(3))] : [options]
        let perRow = rows.map(\.count).max() ?? 0
        return VStack(spacing: 10) {
            ForEach(rows, id: \.self) { values in
                HStack(spacing: 8) {
                    ForEach(values, id: \.self) { value in
                        valueButton(value, of: type, isAnswer: value == answer, metrics)
                    }
                    // The short row's buttons stay as wide as the long row's.
                    ForEach(values.count..<perRow, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A grade's letter, or a mood's face with its word under it, which is what VoiceOver reads.
    private func valueButton(_ value: String, of type: CheckInType, isAnswer: Bool, _ metrics: GridMetrics)
        -> some View
    {
        let word = type == .sentimentEmoji ? CheckInType.moodWords[value] : nil
        return Button {
            grid.checkIn(habit, on: today, value: value, context: modelContext)
        } label: {
            VStack(spacing: 2) {
                Text(value)
                    .font(.title3.bold())
                if let word {
                    Text(word)
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: metrics.row, maxHeight: .infinity)
        }
        .buttonStyle(.tile(isAnswer: isAnswer))
        .accessibilityLabel(word ?? value)
        .accessibilityAddTraits(isAnswer ? .isSelected : [])
    }
}
