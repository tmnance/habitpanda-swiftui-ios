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
    }

    func reset(target: Int) {
        loadTask?.cancel()
        self.chartData = ChartData(
            rollingSumPoints: [],
            yMin: 0,
            yMax: max(3, target + 1)
        )
    }

    func loadRange(
        startDate: Date,
        endDate: Date,
        checkInDates: [Date],
        target: Int,
        rollingWindowDayCount: Int,
        calendar: Calendar
    ) {
        loadTask?.cancel()
        loadTask = Task {
            let chartData = await Self.computeChartData(
                startDate: startDate,
                endDate: endDate,
                checkInDates: checkInDates,
                target: target,
                rollingWindowDayCount: rollingWindowDayCount,
                calendar: calendar
            )
            guard !Task.isCancelled else { return }
            self.chartData = chartData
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
