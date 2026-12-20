//
//  HabitDetailsChartViewModel.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 12/4/25.
//

import Foundation
import Observation

@Observable
final class HabitDetailsChartViewModel {
    private(set) var chartData = ChartData(rollingSumPoints: [], yMin: 0, yMax: 3)
    /// The days `chartData` is for, which the chart's axis follows, so the axis and the line move together. Nil until
    /// the first load.
    private(set) var range: ChartRange?
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    deinit { loadTask?.cancel() }

    struct RollingSumPoint: Identifiable, Equatable, Sendable {
        var id: Date { date }
        let date: Date
        let rollingSum: Int
    }
    struct ChartData: Equatable, Sendable {
        let rollingSumPoints: [RollingSumPoint]
        let yMin: Int
        let yMax: Int

        /// Nothing counted in these days, or in the window before each of them.
        var isEmpty: Bool { rollingSumPoints.allSatisfy { $0.rollingSum == 0 } }
    }

    func reset(range: ChartRange, target: Int) {
        loadTask?.cancel()
        self.chartData = ChartData(
            rollingSumPoints: [],
            yMin: 0,
            yMax: max(3, target + 1)
        )
        self.range = range
    }

    /// Loads `range`, with its points starting at `startDate`: the range's first day, or a later first check-in.
    func loadRange(
        _ range: ChartRange,
        startDate: Date,
        checkInDates: [Date],
        target: Int,
        rollingWindowDayCount: Int,
        calendar: Calendar
    ) {
        loadTask?.cancel()
        loadTask = Task {
            let chartData = await Self.computeChartData(
                startDate: startDate,
                endDate: range.end,
                checkInDates: checkInDates,
                target: target,
                rollingWindowDayCount: rollingWindowDayCount,
                calendar: calendar
            )
            guard !Task.isCancelled else { return }
            self.chartData = chartData
            self.range = range
        }
    }

    // Runs off the main actor: the view model's own methods are main-actor isolated by default.
    // Internal rather than private, like computeRollingSumPoints, so tests can call it.
    @concurrent
    nonisolated static func computeChartData(
        startDate: Date,
        endDate: Date,
        checkInDates: [Date],
        target: Int,
        rollingWindowDayCount: Int,
        calendar: Calendar
    ) async -> ChartData {
        let rollingSumPoints = computeRollingSumPoints(
            startDate: startDate,
            endDate: endDate,
            rollingWindowDayCount: rollingWindowDayCount,
            checkInDates: checkInDates,
            calendar: calendar
        )
        let rollingSumValues = rollingSumPoints.map { $0.rollingSum }
        return ChartData(
            rollingSumPoints: rollingSumPoints,
            yMin: max(0, min(target, rollingSumValues.min() ?? 0) - 1),
            yMax: max(target, rollingSumValues.max() ?? 0) + 1
        )
    }

    nonisolated static func computeRollingSumPoints(
        startDate: Date,
        endDate: Date,
        rollingWindowDayCount: Int,
        checkInDates: [Date],
        calendar: Calendar
    ) -> [RollingSumPoint] {
        let intervalDayCount =
            (calendar.dateComponents(
                [.day],
                from: startDate,
                to: endDate
            ).day ?? 0) + 1
        let startDateOffsetCheckInCountMap = getStartDateOffsetCheckInCountMap(
            startDate: startDate,
            checkInDates: checkInDates,
            calendar: calendar
        )

        var rollingSumPoints: [RollingSumPoint] = []
        var rollingSum = 0

        for startDateOffset in (1 - rollingWindowDayCount)..<intervalDayCount {
            if startDateOffset >= 1 {
                rollingSum -= startDateOffsetCheckInCountMap[startDateOffset - rollingWindowDayCount] ?? 0
            }
            rollingSum += startDateOffsetCheckInCountMap[startDateOffset] ?? 0
            // skip over negative
            if startDateOffset >= 0 {
                if let pointDate = calendar.date(byAdding: .day, value: startDateOffset, to: startDate) {
                    rollingSumPoints.append(
                        RollingSumPoint(
                            date: pointDate,
                            rollingSum: rollingSum
                        )
                    )
                }
            }
        }

        return rollingSumPoints
    }

    nonisolated private static func getStartDateOffsetCheckInCountMap(
        startDate: Date,
        checkInDates: [Date],
        calendar: Calendar
    ) -> [Int: Int] {
        var startDateOffsetCheckInCountMap: [Int: Int] = [:]

        for checkInDate in checkInDates {
            let startDateOffset =
                calendar.dateComponents(
                    [.day],
                    from: startDate,
                    to: checkInDate
                ).day ?? 0
            startDateOffsetCheckInCountMap[startDateOffset, default: 0] += 1
        }

        return startDateOffsetCheckInCountMap
    }
}

// MARK: - The days shown

/// The days the chart shows, 14 to a range, and the way back and forward through them.
nonisolated struct ChartRange: Equatable, Sendable {
    static let dayCount = 14

    /// Midnight at the start of the first day and of the last.
    let start: Date
    let end: Date

    /// The 14 days that end on `end`, such as today.
    static func ending(_ end: Date, calendar: Calendar) -> ChartRange {
        ChartRange(start: calendar.date(byAdding: .day, value: 1 - dayCount, to: end) ?? end, end: end)
    }

    /// The 14 days before these: Earlier.
    func earlier(calendar: Calendar) -> ChartRange {
        .ending(calendar.date(byAdding: .day, value: -Self.dayCount, to: end) ?? end, calendar: calendar)
    }

    /// The 14 days after these, but never past today: Later.
    func later(today: Date, calendar: Calendar) -> ChartRange {
        let next = calendar.date(byAdding: .day, value: Self.dayCount, to: end) ?? end
        return .ending(min(next, today), calendar: calendar)
    }

    /// Earlier is there to tap while a check-in that counts is before these days.
    func canGoEarlier(earliestCheckIn: Date?) -> Bool {
        guard let earliestCheckIn else { return false }
        return earliestCheckIn < start
    }

    /// Later is there to tap until the range ends today.
    func canGoLater(today: Date) -> Bool {
        end < today
    }

    /// The days the x axis labels: the first, two between, and the last, or only the first and the last when the
    /// labels are large.
    func labeledDays(isCompact: Bool, calendar: Calendar) -> [Date] {
        let last = Self.dayCount - 1
        let offsets = isCompact ? [0, last] : (0...3).map { Int((Double($0 * last) / 3).rounded()) }
        return offsets.map { calendar.date(byAdding: .day, value: $0, to: start) ?? start }
    }
}

// MARK: - Words

/// What the Last 7 Days card says, on screen and to VoiceOver.
nonisolated enum ChartWords {
    /// The days each point counts, today's or that day's included.
    static let windowDayCount = 7

    /// The large count: "4 of 5".
    static func headline(progress: Int, target: Int) -> String {
        "\(progress) of \(target)"
    }

    /// Beside the count: "4 the week before".
    static func weekBefore(_ count: Int) -> String {
        "\(count) the week before"
    }

    /// The headline, and the chart's summary, as one sentence: "4 in the last 7 days, target 5, up from 3 the week
    /// before". After the target comes what counts, when not every grade or mood does: "target 5, B or better". Without
    /// a week before, for a habit never checked in, it stops there.
    static func summary(progress: Int, target: Int, whatCounts: WhatCounts, weekBefore: Int?) -> String {
        let counting = whatCounts.words.map { ", \($0)" } ?? ""
        let now = "\(progress) in the last \(windowDayCount) days, target \(target)\(counting)"
        guard let weekBefore else { return now }
        let change =
            if progress > weekBefore {
                "up from \(weekBefore) the week before"
            } else if progress < weekBefore {
                "down from \(weekBefore) the week before"
            } else {
                "the same as the week before"
            }
        return "\(now), \(change)"
    }

    /// On the chart when the days it shows have no check-ins that count. Ones too low to count may be there.
    static func empty(whatCounts: WhatCounts) -> String {
        whatCounts.lowest == nil ? "None in these days." : "None that count in these days."
    }

    /// Under the chart, beside its dashed line: "Target, 5 a week".
    static func key(target: Int) -> String {
        "Target, \(target) a week"
    }

    /// The range in words: "Dec 2 to 15", or "Nov 28 to Dec 11" across months. A day outside today's year has its
    /// year: "Dec 2 to 15, 2025", or "Dec 25, 2025 to Jan 7".
    static func range(_ range: ChartRange, today: Date, calendar: Calendar, locale: Locale) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        let thisYear = calendar.component(.year, from: today)
        func isThisYear(_ day: Date) -> Bool { calendar.component(.year, from: day) == thisYear }
        let sameYear = calendar.isDate(range.start, equalTo: range.end, toGranularity: .year)
        let sameMonth = calendar.isDate(range.start, equalTo: range.end, toGranularity: .month)

        // One year between them is said once, at the end.
        let startStyle = style.month(.abbreviated).day()
        let start = range.start.formatted(
            isThisYear(range.start) || sameYear ? startStyle : startStyle.year())
        let endStyle = sameMonth ? style.day() : style.month(.abbreviated).day()
        var end = range.end.formatted(endStyle)
        if !isThisYear(range.end) {
            end += ", " + range.end.formatted(style.year())
        }
        return "\(start) to \(end)"
    }

    /// A day under the chart: "12/2", or "Today".
    static func axisLabel(for day: Date, today: Date, calendar: Calendar, locale: Locale) -> String {
        if calendar.isDate(day, inSameDayAs: today) { return "Today" }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        return day.formatted(style.month(.defaultDigits).day())
    }

    /// A point's day, to VoiceOver: "Tuesday, December 8", or "Today".
    static func dayLabel(for day: Date, today: Date, calendar: Calendar, locale: Locale) -> String {
        if calendar.isDate(day, inSameDayAs: today) { return "Today" }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        return day.formatted(style.weekday(.wide).month(.wide).day())
    }

    /// A point's value, to VoiceOver: "4 in the 7 days to then".
    static func dayValue(_ count: Int) -> String {
        "\(count) in the \(windowDayCount) days to then"
    }
}
