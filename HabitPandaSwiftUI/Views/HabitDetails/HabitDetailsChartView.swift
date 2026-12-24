//
//  HabitDetailsChartView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/1/22.
//

import Accessibility
import Charts
import SwiftData
import SwiftUI

/// The Last 7 Days card's chart: for each day of the range, the check-ins that count in the 7 days to then, or for a
/// weekly total the amounts, under the target's dashed line, with the last day's value over its dot.
struct HabitDetailsChartView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The plot's height at any text size; the labels' room grows with the text, so the chart is 158 at the default.
    private static let plotHeight: CGFloat = 110
    @ScaledMetric(relativeTo: .caption) private var labelRoom: CGFloat = 48
    /// From the plot down to the days' labels.
    @ScaledMetric(relativeTo: .caption) private var overLabels: CGFloat = 10
    /// The target's dashed line, which its key under the chart draws too.
    static let targetLine = StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [5, 4])
    @ScaledMetric(relativeTo: .caption) private var scaledDot: CGFloat = 11
    /// The last day's dot grows with the text, to twice its size at the default.
    private var dotSize: CGFloat { min(scaledDot, 22) }
    /// How high the last day's value is, over its dot, and the plot, which its place next to the target is worked out in.
    @State private var valueHeight: CGFloat = 0
    @State private var shownPlotHeight: CGFloat = 0

    private struct ChartTaskKey: Equatable {
        let habitID: PersistentIdentifier
        let range: ChartRange
        let target: HabitTarget
        let checkInCount: Int
        let lastCheckInID: PersistentIdentifier?
    }

    @State private var vm = HabitDetailsChartViewModel()
    private let habit: Habit
    private let range: ChartRange
    private let today: Date
    private let earliestCheckInDate: Date?
    private let summary: String

    @Query private var checkInsForRangeIncludingWindow: [CheckIn]

    init(habit: Habit, range: ChartRange, today: Date, earliestCheckInDate: Date?, summary: String) {
        // The fetch includes the rolling window on both sides of the range.
        let window = ChartWords.windowDayCount
        let lookbackStart = Day(range.start, calendar: .current).adding(days: -window)
        let lookaheadEnd = Day(range.end, calendar: .current).adding(days: window)
        self.habit = habit
        self.range = range
        self.today = today
        self.earliestCheckInDate = earliestCheckInDate
        self.summary = summary
        _checkInsForRangeIncludingWindow = Query(
            filter: CheckIn.countingTowardTarget(
                habitID: habit.persistentModelID, whatCounts: habit.whatCounts, from: lookbackStart,
                through: lookaheadEnd),
            sort: [SortDescriptor(\.dayRaw)]
        )
    }

    private var target: HabitTarget { habit.target }

    var body: some View {
        let target = target
        let goal = target.goal
        // The axis follows the days loaded, so it moves with the line.
        let shown = vm.range ?? range
        let data = vm.chartData
        let points = data.rollingSumPoints
        let isLoaded = vm.range != nil
        let top = max(data.yMax, HabitDetailsChartViewModel.ChartData.top(over: goal))
        Chart {
            RuleMark(y: .value("Baseline", 0))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .foregroundStyle(.hairline)
                .accessibilityHidden(true)

            if isLoaded && !data.isEmpty {
                ForEach(points) { point in
                    AreaMark(
                        x: .value("Day", point.date),
                        yStart: .value("None", 0),
                        yEnd: .value("In the last 7 days", point.rollingSum)
                    )
                    .foregroundStyle(.chartFill)
                    .accessibilityHidden(true)

                    LineMark(
                        x: .value("Day", point.date),
                        y: .value("In the last 7 days", point.rollingSum)
                    )
                    .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(.doneDrawn)
                    .accessibilityLabel(dayLabel(point.date))
                    .accessibilityValue(ChartWords.dayValue(point.rollingSum, target: target))
                }
            }

            RuleMark(y: .value("Target", goal))
                .lineStyle(Self.targetLine)
                .foregroundStyle(.smallText)
                .accessibilityHidden(true)

            if isLoaded && !data.isEmpty, let last = points.last {
                PointMark(
                    x: .value("Day", last.date),
                    y: .value("In the last 7 days", last.rollingSum)
                )
                .symbol {
                    Circle()
                        .fill(.doneDrawn)
                        .stroke(.card, lineWidth: 2)
                        .frame(width: dotSize, height: dotSize)
                }
                // The dot's size, so its value sits above it.
                .symbolSize(CGSize(width: dotSize, height: dotSize))
                .annotation(
                    position: .top,
                    spacing: ChartValuePlace.overDot(
                        targetIsOver: (goal - last.rollingSum) / top * shownPlotHeight, valueHeight: valueHeight,
                        dotSize: dotSize),
                    overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                ) {
                    Text(Amount.text(last.rollingSum))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.text)
                        .padding(.horizontal, 3)
                        .background(.card, in: .capsule)
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            valueHeight = $0
                        }
                }
                .accessibilityHidden(true)
            }
        }
        .chartXScale(
            domain: shown.start...shown.end,
            range: .plotDimension(startPadding: 4, endPadding: dotSize)
        )
        .chartYScale(domain: 0...top)
        .chartPlotStyle { plot in
            plot.onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                shownPlotHeight = $0
            }
        }
        .chartXAxis {
            let days = shown.labeledDays(isCompact: dynamicTypeSize.isAccessibilitySize, calendar: calendar)
            AxisMarks(values: days) { value in
                if let day = value.as(Date.self) {
                    let edge = labelEdge(day, in: shown)
                    AxisValueLabel(
                        centered: false, anchor: edge == .trailing ? .topTrailing : .topLeading,
                        collisionResolution: .disabled, horizontalSpacing: 0, verticalSpacing: overLabels
                    ) {
                        Text(ChartWords.axisLabel(for: day, today: today, calendar: calendar, locale: locale))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.smallText)
                            // Charts doesn't center a label on its day with a top anchor, so it's moved by half
                            // its width.
                            .visualEffect { content, geometry in
                                content.offset(x: edge == nil ? -geometry.size.width / 2 : 0)
                            }
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: goal > 0 ? [0, goal] : [0]) { value in
                AxisValueLabel {
                    if let count = value.as(Double.self) {
                        Text(Amount.short(count))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.smallText)
                    }
                }
            }
        }
        .overlay {
            if isLoaded && data.isEmpty {
                Text(ChartWords.empty(whatCounts: habit.whatCounts))
                    .font(.subheadline)
                    .foregroundStyle(.smallText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                    .background(.card)
            }
        }
        .frame(height: Self.plotHeight + labelRoom)
        .accessibilityChartDescriptor(
            ChartDescriptor(
                summary: summary,
                days: points.map { dayLabel($0.date) },
                values: points.map(\.rollingSum),
                yMax: top,
                target: target)
        )
        .task(
            id: ChartTaskKey(
                habitID: habit.persistentModelID,
                range: range,
                target: target,
                checkInCount: checkInsForRangeIncludingWindow.count,
                lastCheckInID: checkInsForRangeIncludingWindow.last?.persistentModelID
            )
        ) {
            load()
        }
    }

    private func load() {
        let target = target
        let checkIns = checkInsForRangeIncludingWindow.map {
            HabitDetailsChartViewModel.CountedCheckIn(
                day: $0.day.start(in: calendar), amount: target.whatCounts.contribution($0.type, value: $0.value))
        }
        let checkInDates = checkIns.map(\.day)
        let hasCheckInsBeforeRange: Bool = {
            // No check-ins yet.
            guard let earliestCheckInDate else { return false }
            // Check-ins exist, but none in this range.
            guard let startOfRange = checkInDates.first else { return true }
            return earliestCheckInDate < startOfRange
        }()
        guard let earliestCheckInDate, earliestCheckInDate <= range.end else {  // no check-ins in range
            vm.reset(range: range, target: target.goal)
            return
        }
        // Before the first check-in, the line doesn't start.
        let startDate =
            hasCheckInsBeforeRange ? range.start : max(range.start, checkInDates.first ?? range.start)
        vm.loadRange(
            range,
            startDate: startDate,
            checkIns: checkIns,
            target: target.goal,
            rollingWindowDayCount: ChartWords.windowDayCount,
            calendar: calendar
        )
    }

    private func dayLabel(_ day: Date) -> String {
        ChartWords.dayLabel(for: day, today: today, calendar: calendar, locale: locale)
    }

    /// The first label starts at its day and the last ends at its day, so neither runs past the chart's edges. The
    /// others, with no edge, are centered on their days.
    private func labelEdge(_ day: Date, in range: ChartRange) -> HorizontalEdge? {
        if calendar.isDate(day, inSameDayAs: range.start) { return .leading }
        if calendar.isDate(day, inSameDayAs: range.end) { return .trailing }
        return nil
    }
}

/// Where the last day's value is: 4 over its dot, or as far up as it takes to be over the target's dashed line, which would
/// go through it.
nonisolated enum ChartValuePlace {
    static let room: CGFloat = 4
    /// The least there is between the value and the line.
    static let overLine: CGFloat = 2

    /// From the dot up to the value. `targetIsOver` is how far the line is above the dot's middle.
    static func overDot(targetIsOver line: CGFloat, valueHeight: CGFloat, dotSize: CGFloat) -> CGFloat {
        let foot = dotSize / 2 + room
        guard line > foot - overLine, line < foot + valueHeight + overLine else { return room }
        return line + overLine - dotSize / 2
    }
}

/// The chart for VoiceOver's audio graph and its summary: the same sentence as the headline's.
private struct ChartDescriptor: AXChartDescriptorRepresentable {
    let summary: String
    let days: [String]
    let values: [Double]
    let yMax: Double
    let target: HabitTarget

    func makeChartDescriptor() -> AXChartDescriptor {
        let xAxis = AXCategoricalDataAxisDescriptor(title: "Day", categoryOrder: days)
        let yAxis = AXNumericDataAxisDescriptor(
            title: "In the 7 days to then", range: 0...yMax, gridlinePositions: []
        ) { [target] value in
            ChartWords.dayValue(value, target: target)
        }
        let series = AXDataSeriesDescriptor(
            name: "Last 7 days", isContinuous: true,
            dataPoints: zip(days, values).map { AXDataPoint(x: $0, y: $1) })
        return AXChartDescriptor(
            title: "Last 7 Days", summary: summary, xAxis: xAxis, yAxis: yAxis, additionalAxes: [], series: [series])
    }
}

// MARK: - Previews

/// In a card on the page, as habit details draws it, for the 14 days that end `daysAgo`.
private func previewCard(_ habit: Habit, endingDaysAgo daysAgo: Int = 0) -> some View {
    let today = Date.today
    let end = Calendar.current.date(byAdding: .day, value: -daysAgo, to: today) ?? today
    // The preview habit has 4 in the last 7 days, and 2 the week before.
    return HabitDetailsChartView(
        habit: habit,
        range: .ending(end, calendar: .current),
        today: today,
        earliestCheckInDate: habit.firstCheckInDay?.start(in: .current),
        summary: ChartWords.summary(progress: 4, target: habit.target, weekBefore: 2)
    )
    .padding(16)
    .onCard()
    .padding()
    .frame(maxHeight: .infinity, alignment: .top)
    .background(.page)
    .fontDesign(.rounded)
    .modelContainer(.preview)
}

#Preview("Light") {
    previewCard(PreviewData.habit)
}

#Preview("Dark") {
    previewCard(PreviewData.habit)
        .preferredColorScheme(.dark)
}

#Preview("Largest text") {
    previewCard(PreviewData.habit)
        .dynamicTypeSize(.accessibility5)
}

// The preview habit's first check-in is 15 days ago.
#Preview("None in these days") {
    previewCard(PreviewData.habit, endingDaysAgo: 16)
}
