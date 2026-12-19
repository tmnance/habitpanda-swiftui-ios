//
//  HabitDetailsChartWrapperView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 12/5/25.
//

import SwiftData
import SwiftUI

/// What's inside the Last 7 Days card on habit details: the count against the target, the chart of the last 7 days
/// over 14 days, the way back and forward through them, and the target's key. The page draws the heading and the card.
struct HabitDetailsChartWrapperView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .footnote) private var keyLineWidth: CGFloat = 22

    private let habit: Habit
    private let progress: Int
    private let weekBefore: Int
    @State private var today: Date
    @State private var range: ChartRange

    @Query private var earliestCheckIn: [CheckIn]
    private var earliestCheckInDate: Date? {
        earliestCheckIn.first?.checkInDate.stripTime()
    }

    /// `progress` is the habit's count in the last 7 days, today included, and `weekBefore` its count in the 7 days
    /// before those.
    init(habit: Habit, progress: Int, weekBefore: Int) {
        let today = Date.today
        self.habit = habit
        self.progress = progress
        self.weekBefore = weekBefore
        _today = State(initialValue: today)
        _range = State(initialValue: .ending(today, calendar: .current))
        // The habit's earliest check-in that counts toward its target: one row.
        var earliest = FetchDescriptor<CheckIn>(
            predicate: CheckIn.countingTowardTarget(habitID: habit.persistentModelID),
            sortBy: [SortDescriptor(\.checkInDate)])
        earliest.fetchLimit = 1
        _earliestCheckIn = Query(earliest)
    }

    private var target: Int { Int(habit.frequencyPerWeek) }

    var body: some View {
        let hasCheckIns = earliestCheckInDate != nil
        let summary = ChartWords.summary(progress: progress, target: target, weekBefore: hasCheckIns ? weekBefore : nil)
        VStack(alignment: .leading, spacing: 12) {
            headline(showsWeekBefore: hasCheckIns)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(summary)

            if hasCheckIns {
                HabitDetailsChartView(
                    habit: habit,
                    range: range,
                    today: today,
                    earliestCheckInDate: earliestCheckInDate,
                    summary: summary
                )
                rangeRow
                key
            } else {
                Text("Nothing to show yet.")
                    .font(.subheadline)
                    .foregroundStyle(.smallText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onNewDay {
            today = Date.today
            range = .ending(today, calendar: calendar)
        }
    }

    /// "4 of 5", then "4 the week before" on its baseline, wrapping when it must, and under it at the accessibility
    /// sizes.
    @ViewBuilder private func headline(showsWeekBefore: Bool) -> some View {
        let count = Text(ChartWords.headline(progress: progress, target: target))
            .font(.title.bold())
            .monospacedDigit()
            .foregroundStyle(.text)
        if showsWeekBefore {
            let before = Text(ChartWords.weekBefore(weekBefore))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.smallText)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    count
                    before
                }
            } else {
                Text("\(count)  \(before)")
            }
        } else {
            count
        }
    }

    /// The range in words, then Earlier and Later, which go under it at the accessibility sizes.
    private var rangeRow: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
        return layout {
            Text(ChartWords.range(range, today: today, calendar: calendar, locale: locale))
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.smallText)
                .frame(maxWidth: isStacked ? nil : .infinity, alignment: .leading)
            HStack(spacing: 8) {
                Button("Earlier", systemImage: "chevron.left") {
                    range = range.earlier(calendar: calendar)
                }
                .disabled(!range.canGoEarlier(earliestCheckIn: earliestCheckInDate))
                Button("Later", systemImage: "chevron.right") {
                    range = range.later(today: today, calendar: calendar)
                }
                .disabled(!range.canGoLater(today: today))
            }
            .labelStyle(.iconOnly)
            .buttonStyle(RoundButtonStyle())
        }
    }

    /// A short dashed line, as the chart draws the target, and what it is.
    private var key: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // One line of the key's text, unseen, so the dash sits in the middle of its first line.
            Text(verbatim: "0")
                .font(.footnote)
                .hidden()
                .frame(width: keyLineWidth)
                .overlay {
                    HorizontalLine()
                        .stroke(.smallText, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 4]))
                        .frame(height: 1.5)
                }
                .accessibilityHidden(true)
            Text(ChartWords.key(target: target))
                .font(.footnote)
                .foregroundStyle(.smallText)
        }
    }
}

/// Earlier and Later: a chevron on a round control's fill, drawn about 34 round, with at least 44 square to touch.
private struct RoundButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        RoundButton(configuration: configuration)
    }
}

private struct RoundButton: View {
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .subheadline) private var scaledSize: CGFloat = 34

    let configuration: ButtonStyleConfiguration

    /// It grows with the text as far as 60, where it's in the same proportion to the theme's buttons, 88 high, as it
    /// is at the default size, beside 50.
    private var size: CGFloat { min(scaledSize, 60) }

    var body: some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.text)
            .frame(width: size, height: size)
            .background(.controlFill, in: .circle)
            .frame(minWidth: Constants.minTappableDimension, minHeight: Constants.minTappableDimension)
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? Theme.pressedOpacity : 1) : Theme.disabledOpacity)
    }
}

/// A line across the middle of its frame. Nonisolated: SwiftUI asks a shape for its path off the main actor.
nonisolated private struct HorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

// MARK: - Previews

/// In a card on the page, under its heading, as habit details draws it.
private func previewCard(_ habit: Habit, progress: Int, weekBefore: Int) -> some View {
    ScrollView {
        VStack(alignment: .leading, spacing: 8) {
            Text("Last 7 Days")
                .font(.body.weight(.semibold))
                .foregroundStyle(.text)
                .padding(.horizontal, 16)
            HabitDetailsChartWrapperView(habit: habit, progress: progress, weekBefore: weekBefore)
                .padding(16)
                .background(.card, in: .rect(cornerRadius: 26))
        }
        .padding()
    }
    .background(.page)
    .fontDesign(.rounded)
}

// The preview habit has 4 in the last 7 days, and 2 the week before.
#Preview("Light") {
    previewCard(PreviewData.habit, progress: 4, weekBefore: 2)
        .modelContainer(.preview)
}

#Preview("Dark") {
    previewCard(PreviewData.habit, progress: 4, weekBefore: 2)
        .modelContainer(.preview)
        .preferredColorScheme(.dark)
}

#Preview("Largest text") {
    previewCard(PreviewData.habit, progress: 4, weekBefore: 2)
        .modelContainer(.preview)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Never checked in") {
    // A store of its own, so the shared preview store keeps its habits.
    let container: ModelContainer = {
        do {
            return try ModelContainer.habitPanda(isInMemory: true)
        } catch {
            fatalError("The preview store didn't open: \(error)")
        }
    }()
    let habit = Habit(name: "Read")
    habit.frequencyPerWeek = 5
    container.mainContext.insert(habit)
    return previewCard(habit, progress: 0, weekBefore: 0)
        .modelContainer(container)
}
