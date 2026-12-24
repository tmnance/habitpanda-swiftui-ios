import SwiftData
import SwiftUI

/// Today, at the top of a habit's details: today's mark and what today holds, in words, then the buttons its type
/// needs. A plain habit has Check In and Day Options, and one that's done or not has Remove Check-In in place of Check
/// In once today is done; a pass or fail habit has them until today has its answer, then Change; a grade or mood habit
/// has its five values, today's marked, so one tap records one, and Day Options under them. The values are in rows
/// when the owner wrote what they mean. A number habit has its quick amounts, today's marked, then Other Amount, which
/// opens the day's options on their field, and Day Options.
struct HabitDetailsToday: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    let row: GridReport.Row
    let today: GridDay
    /// What the habit's stars just did, to play on today's mark.
    let effect: PriorityEffect?
    /// What a check-in just made here set off, to show around today's mark.
    let celebration: Celebration?
    let grid: HabitGridModel

    var body: some View {
        let metrics = GridMetrics(dynamicTypeSize).onCard
        let cell = row.cell(today.offset)
        let priority = row.priority(today.offset)
        let status = TodayStatus(habit: habit, row: row, today: today, calendar: .current)
        // The values are as close to the mark's line as they are to each other.
        VStack(alignment: .leading, spacing: status.buttons == .values ? 9 : 14) {
            HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: 12) {
                // The words say what it shows: VoiceOver would read a letter or a count twice.
                HabitDayMark(
                    cell: cell, asToday: true, priority: priority, ring: row.ring(today.offset),
                    isLowMood: row.isLowMood(today.offset), effect: effect, celebration: celebration, metrics: metrics
                )
                // As wide as the mark is: a number's pill is wider than the disc.
                .fixedSize(horizontal: true, vertical: false)
                .frame(height: markHeight(metrics))
                // The stars reach past the mark, and at the accessibility sizes past the card's edge too.
                .padding(.leading, priority == nil ? 0 : max((metrics.cellWidth - metrics.disc) / 2 - 16, 0))
                // So does the count of a day done several times.
                .padding(.trailing, cell.timesShown == nil ? 0 : metrics.roomBesideDisc)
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

    /// The mark's line is a little lower than the mark, which reaches into the room over and under it. At the
    /// accessibility sizes the mark is beside the first of several lines, and has its whole height.
    private func markHeight(_ metrics: GridMetrics) -> CGFloat {
        dynamicTypeSize.isAccessibilitySize ? metrics.disc : metrics.disc * 27 / 32
    }

    @ViewBuilder
    private func buttons(_ status: TodayStatus, _ metrics: GridMetrics) -> some View {
        switch status.buttons {
        case .checkInAndDayOptions:
            ButtonPair(isStacked: dynamicTypeSize.isAccessibilitySize) {
                Button {
                    grid.checkIn(habit, on: today, value: habit.checkInType.doneValue, context: modelContext)
                } label: {
                    Text("Check In").frame(maxWidth: .infinity)
                }
                .buttonStyle(.main)
                dayOptions("Day Options")
            }
        case .removeAndDayOptions:
            ButtonPair(isStacked: dynamicTypeSize.isAccessibilitySize) {
                Button {
                    grid.takeBack(habit, on: today, context: modelContext)
                } label: {
                    Text("Remove Check-In").frame(maxWidth: .infinity)
                }
                .buttonStyle(.second)
                dayOptions("Day Options")
            }
        case .change:
            dayOptions("Change")
        case .values:
            VStack(spacing: 13) {
                if habit.hasMeanings {
                    ValueRows(habit: habit, answers: Set([status.answer].compactMap(\.self)), metrics: metrics) {
                        grid.checkIn(habit, on: today, value: $0, context: modelContext)
                    }
                } else {
                    values(answer: status.answer, metrics)
                }
                dayOptions("Day Options")
            }
        case .amounts:
            VStack(spacing: 12) {
                let quick = habit.quickAmountList
                if !quick.isEmpty {
                    amounts(quick, answer: Amount.read(status.answer), metrics)
                }
                ButtonPair(isStacked: dynamicTypeSize.isAccessibilitySize) {
                    let enter = Button {
                        grid.open(habit, on: today, entersAmount: true)
                    } label: {
                        Text(quick.isEmpty ? "Enter Amount" : "Other Amount").frame(maxWidth: .infinity)
                    }
                    if quick.isEmpty {
                        enter.buttonStyle(.main)
                    } else {
                        enter.buttonStyle(.second)
                    }
                    dayOptions("Day Options")
                }
            }
        }
    }

    /// A number habit's quick amounts in a row, or at the accessibility sizes two to a row, each with its unit under it.
    private func amounts(_ amounts: [Double], answer: Double?, _ metrics: GridMetrics) -> some View {
        let perRow = dynamicTypeSize.isAccessibilitySize ? 2 : amounts.count
        let rows = stride(from: 0, to: amounts.count, by: perRow).map {
            Array(amounts[$0..<min($0 + perRow, amounts.count)])
        }
        return VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { amount in
                        amountButton(amount, isAnswer: amount == answer, metrics)
                    }
                    ForEach(row.count..<perRow, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func amountButton(_ amount: Double, isAnswer: Bool, _ metrics: GridMetrics) -> some View {
        Button {
            grid.checkIn(habit, on: today, value: Amount.stored(amount), context: modelContext)
        } label: {
            VStack(spacing: 2) {
                Text(Amount.text(amount))
                    .font(.title3.bold())
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let unit = habit.unit, !unit.isEmpty {
                    Text(unit)
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: metrics.row, maxHeight: .infinity)
        }
        .buttonStyle(ValueButtonStyle(isAnswer: isAnswer))
        .accessibilityLabel(Amount.text(amount, unit: habit.unit))
        .accessibilityAddTraits(isAnswer ? .isSelected : [])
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

    /// A grade's letter, or a mood's face with its word under it, which is what VoiceOver reads. No face is gray for not
    /// counting: here that would look like one that can't be chosen.
    private func valueButton(_ value: String, of type: CheckInType, isAnswer: Bool, _ metrics: GridMetrics)
        -> some View
    {
        let word = type == .sentimentEmoji ? CheckInType.moodWords[value] : nil
        return Button {
            grid.checkIn(habit, on: today, value: value, context: modelContext)
        } label: {
            VStack(spacing: 2) {
                if let mood = MoodFace.Mood(rawValue: value) {
                    MoodFace(mood, size: metrics.face)
                } else {
                    Text(value)
                        .font(.title2.bold())
                }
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
        .buttonStyle(ValueButtonStyle(isAnswer: isAnswer))
        .accessibilityLabel(word ?? value)
        .accessibilityAddTraits(isAnswer ? .isSelected : [])
    }
}

/// Two buttons in a row, as tall as each other, with their words on one line: each half the row, or where one's words need
/// more than that, each as wide as its words with what's left shared out. One goes under the other when even that doesn't
/// fit, and always at the accessibility text sizes.
nonisolated struct ButtonPair: Layout {
    static let spacing: CGFloat = 10

    let isStacked: Bool

    /// Each button's width in the row, from the widths their words need, or nil when they don't fit in it.
    static func widths(in width: CGFloat, needing needed: (CGFloat, CGFloat)) -> (CGFloat, CGFloat)? {
        let room = width - spacing
        let half = room / 2
        if max(needed.0, needed.1) <= half { return (half, half) }
        let left = room - needed.0 - needed.1
        return left < 0 ? nil : (needed.0 + left / 2, needed.1 + left / 2)
    }

    private func frames(in width: CGFloat?, _ subviews: Subviews) -> [CGRect] {
        let needed = subviews.map { $0.sizeThatFits(.unspecified).width }
        let width = width ?? needed.reduce(Self.spacing, +)
        if !isStacked, let widths = Self.widths(in: width, needing: (needed[0], needed[1])) {
            let columns = [widths.0, widths.1]
            let height =
                zip(subviews, columns).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
                .max() ?? 0
            return [
                CGRect(x: 0, y: 0, width: columns[0], height: height),
                CGRect(x: columns[0] + Self.spacing, y: 0, width: columns[1], height: height),
            ]
        }
        var y: CGFloat = 0
        return subviews.map { button in
            let height = button.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            defer { y += height + Self.spacing }
            return CGRect(x: 0, y: y, width: width, height: height)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = frames(in: proposal.width, subviews)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (button, frame) in zip(subviews, frames(in: bounds.width, subviews)) {
            button.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size))
        }
    }
}

/// One of the answers offered on the page itself, a grade, a mood, or a quick amount: a rounded rectangle with a
/// control border, or for today's answer, filled with done, filled. The words in it take its color.
private struct ValueButtonStyle: ButtonStyle {
    let isAnswer: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        configuration.label
            .foregroundStyle(isAnswer ? Color.onDoneFilled : Color.text)
            .background(isAnswer ? Color.doneFilled : Color.clear, in: shape)
            .overlay {
                if configuration.isPressed {
                    shape.fill(.controlFill)
                }
            }
            .overlay {
                if !isAnswer {
                    shape.strokeBorder(.controlBorder, lineWidth: 1.5)
                }
            }
            .contentShape(shape)
    }
}
