import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// The habit details chart: one point a day, each the number of check-ins in the window of days that ends that day, or
/// for a weekly total, their amounts.
@Suite struct RollingSumTests {
    let calendar = Calendar.newYork
    /// Sunday 2026-12-06 to Saturday 2026-12-12.
    let start = Calendar.newYork.day(2026, 12, 6)
    let end = Calendar.newYork.day(2026, 12, 12)

    func day(_ offset: Int) -> Date {
        calendar.adding(days: offset, to: start)
    }

    /// Check-ins that count, one each.
    func counted(_ days: [Date]) -> [HabitDetailsChartViewModel.CountedCheckIn] {
        days.map { HabitDetailsChartViewModel.CountedCheckIn(day: $0, amount: 1) }
    }

    func points(from start: Date, to end: Date, window: Int, checkIns: [Date])
        -> [HabitDetailsChartViewModel.RollingSumPoint]
    {
        HabitDetailsChartViewModel.computeRollingSumPoints(
            startDate: start,
            endDate: end,
            rollingWindowDayCount: window,
            checkIns: counted(checkIns),
            calendar: calendar
        )
    }

    func sums(window: Int, checkIns: [Date]) -> [Double] {
        points(from: start, to: end, window: window, checkIns: checkIns).map(\.rollingSum)
    }

    @Test func noCheckInsGiveAZeroForEachDay() {
        let points = points(from: start, to: end, window: 7, checkIns: [])
        #expect(points.map(\.rollingSum) == [0, 0, 0, 0, 0, 0, 0])
        #expect(points.map(\.date) == (0...6).map(day))
    }

    @Test func aCheckInCountsForTheWindowThenDropsOut() {
        #expect(sums(window: 3, checkIns: [day(1)]) == [0, 1, 1, 1, 0, 0, 0])
    }

    @Test func aCheckInBeforeTheRangeCountsUntilItLeavesTheWindow() {
        #expect(sums(window: 7, checkIns: [day(-3)]) == [1, 1, 1, 1, 0, 0, 0])
    }

    @Test func aCheckInOlderThanTheWindowIsLeftOut() {
        #expect(sums(window: 7, checkIns: [day(-7)]) == [0, 0, 0, 0, 0, 0, 0])
    }

    /// Several check-ins on one day are allowed, for targets above 7 a week (decided 2026-12-09).
    @Test func twoCheckInsOnOneDayBothCount() {
        #expect(sums(window: 2, checkIns: [day(2), day(2)]) == [0, 0, 2, 2, 0, 0, 0])
    }

    /// The chart fetches a window's worth of days past the range too; those never become points.
    @Test func aCheckInAfterTheRangeIsLeftOut() {
        #expect(sums(window: 7, checkIns: [day(7), day(9)]) == [0, 0, 0, 0, 0, 0, 0])
    }

    /// New York's clocks change on 2026-03-08 (a 23-hour day) and 2026-11-01 (a 25-hour day).
    @Test(arguments: [(2026, 3, 6), (2026, 10, 30)])
    func aClockChangeKeepsOnePointPerDay(year: Int, month: Int, day: Int) {
        let start = calendar.day(year, month, day)
        let end = calendar.adding(days: 4, to: start)
        let checkIn = calendar.adding(days: 3, to: start)
        let points = points(from: start, to: end, window: 2, checkIns: [checkIn])
        #expect(points.map(\.date) == (0...4).map { calendar.adding(days: $0, to: start) })
        #expect(points.map(\.rollingSum) == [0, 0, 0, 1, 1])
    }

    @Test func theYAxisLeavesRoomAroundTheTargetAndTheSums() async {
        // Window 7: the sums are 2 on the first day, then 5.
        let checkIns = [day(0), day(0), day(1), day(1), day(1)]
        let data = await HabitDetailsChartViewModel.computeChartData(
            startDate: start,
            endDate: end,
            checkIns: counted(checkIns),
            target: 3,
            rollingWindowDayCount: 7,
            calendar: calendar
        )
        #expect(data.rollingSumPoints.map(\.rollingSum) == [2, 5, 5, 5, 5, 5, 5])
        #expect(data.yMin == 1)
        #expect(data.yMax == 6)
    }

    @Test func theYAxisStopsAtZero() async {
        let data = await HabitDetailsChartViewModel.computeChartData(
            startDate: start,
            endDate: end,
            checkIns: [],
            target: 3,
            rollingWindowDayCount: 7,
            calendar: calendar
        )
        #expect(data.yMin == 0)
        #expect(data.yMax == 4)
    }

    /// A weekly total's amounts add up, tenths too, without a trace of rounding.
    @Test func amountsAddUpInTheWindow() {
        let checkIns = [(day(0), 7.5), (day(1), 0.1), (day(1), 0.2), (day(3), 6.0)].map {
            HabitDetailsChartViewModel.CountedCheckIn(day: $0.0, amount: $0.1)
        }
        let sums = HabitDetailsChartViewModel.computeRollingSumPoints(
            startDate: start, endDate: end, rollingWindowDayCount: 2, checkIns: checkIns, calendar: calendar
        ).map(\.rollingSum)
        #expect(sums == [7.5, 7.8, 0.3, 6, 6, 0, 0])
    }

    /// Room above a large total is a tenth of it, not one.
    @Test func theYAxisLeavesATenthAboveALargeTotal() async {
        let data = await HabitDetailsChartViewModel.computeChartData(
            startDate: start,
            endDate: end,
            checkIns: [HabitDetailsChartViewModel.CountedCheckIn(day: day(0), amount: 120)],
            target: 100,
            rollingWindowDayCount: 7,
            calendar: calendar
        )
        #expect(data.yMax == 132)
    }
}
