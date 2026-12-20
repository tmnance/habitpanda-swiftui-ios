import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What the Last 7 Days card says, on screen and to VoiceOver.
@Suite struct ChartWordsTests {
    let any = WhatCounts(type: .success)

    /// With a lowest grade, the target says which ones count.
    @Test func theSummarySaysWhatCounts() {
        let counting = WhatCounts(type: .letterGrade, lowest: "B")
        #expect(
            ChartWords.summary(progress: 4, target: 5, whatCounts: counting, weekBefore: 3)
                == "4 in the last 7 days, target 5, B or better, up from 3 the week before")
        #expect(
            ChartWords.summary(progress: 0, target: 5, whatCounts: counting, weekBefore: nil)
                == "0 in the last 7 days, target 5, B or better")
        #expect(ChartWords.empty(whatCounts: counting) == "None that count in these days.")
        #expect(ChartWords.empty(whatCounts: any) == "None in these days.")
    }

    let calendar = Calendar.newYork
    let locale = Locale(identifier: "en_US")
    /// Friday 2026-12-18.
    let today = Calendar.newYork.day(2026, 12, 18)

    func range(_ start: (Int, Int, Int), _ end: (Int, Int, Int)) -> ChartRange {
        ChartRange(start: calendar.day(start.0, start.1, start.2), end: calendar.day(end.0, end.1, end.2))
    }

    func words(_ range: ChartRange) -> String {
        ChartWords.range(range, today: today, calendar: calendar, locale: locale)
    }

    @Test func theHeadlineCountsAgainstTheTarget() {
        #expect(ChartWords.headline(progress: 4, target: 5) == "4 of 5")
        #expect(ChartWords.weekBefore(3) == "3 the week before")
    }

    @Test func theSummarySaysWhichWayTheCountWent() {
        #expect(
            ChartWords.summary(progress: 4, target: 5, whatCounts: any, weekBefore: 3)
                == "4 in the last 7 days, target 5, up from 3 the week before")
        #expect(
            ChartWords.summary(progress: 4, target: 5, whatCounts: any, weekBefore: 6)
                == "4 in the last 7 days, target 5, down from 6 the week before")
        #expect(
            ChartWords.summary(progress: 4, target: 5, whatCounts: any, weekBefore: 4)
                == "4 in the last 7 days, target 5, the same as the week before")
    }

    /// A habit never checked in has no week before to compare with.
    @Test func theSummaryWithoutAWeekBeforeStopsAtTheTarget() {
        #expect(
            ChartWords.summary(progress: 0, target: 5, whatCounts: any, weekBefore: nil)
                == "0 in the last 7 days, target 5")
    }

    @Test func theKeyNamesTheTarget() {
        #expect(ChartWords.key(target: 5) == "Target, 5 a week")
    }

    @Test func aRangeInOneMonthSaysTheMonthOnce() {
        #expect(words(range((2026, 12, 2), (2026, 12, 15))) == "Dec 2 to 15")
    }

    @Test func aRangeAcrossMonthsSaysBoth() {
        #expect(words(range((2026, 11, 28), (2026, 12, 11))) == "Nov 28 to Dec 11")
    }

    @Test func aRangeInAnEarlierYearSaysItsYear() {
        #expect(words(range((2025, 12, 2), (2025, 12, 15))) == "Dec 2 to 15, 2025")
        #expect(words(range((2025, 11, 28), (2025, 12, 11))) == "Nov 28 to Dec 11, 2025")
    }

    @Test func aRangeAcrossYearsSaysTheEarlierYear() {
        #expect(words(range((2025, 12, 25), (2026, 1, 7))) == "Dec 25, 2025 to Jan 7")
        #expect(words(range((2024, 12, 25), (2025, 1, 7))) == "Dec 25, 2024 to Jan 7, 2025")
    }

    @Test func anAxisLabelIsADateOrToday() {
        let label = { ChartWords.axisLabel(for: $0, today: today, calendar: calendar, locale: locale) }
        #expect(label(calendar.day(2026, 12, 2)) == "12/2")
        #expect(label(today) == "Today")
        // Any time of today's.
        #expect(label(today.addingTimeInterval(15 * 60 * 60)) == "Today")
    }

    @Test func aPointIsReadAsItsDayAndItsCount() {
        let label = { ChartWords.dayLabel(for: $0, today: today, calendar: calendar, locale: locale) }
        #expect(label(calendar.day(2026, 12, 8)) == "Tuesday, December 8")
        #expect(label(today) == "Today")
        #expect(ChartWords.dayValue(4) == "4 in the 7 days to then")
    }
}

/// The chart's 14 days, and the way back and forward through them.
@Suite struct ChartRangeTests {
    let calendar = Calendar.newYork
    /// Friday 2026-12-18.
    let today = Calendar.newYork.day(2026, 12, 18)

    func day(_ offset: Int) -> Date {
        calendar.adding(days: offset, to: today)
    }

    @Test func aRangeIs14DaysEndingOnItsLastDay() {
        let range = ChartRange.ending(today, calendar: calendar)
        #expect(range.start == day(-13))
        #expect(range.end == today)
    }

    /// New York's clocks change on 2026-11-01, a 25-hour day, inside this range.
    @Test func aClockChangeKeeps14Days() {
        let end = calendar.day(2026, 11, 10)
        #expect(ChartRange.ending(end, calendar: calendar).start == calendar.day(2026, 10, 28))
    }

    @Test func earlierMoves14DaysBack() {
        let range = ChartRange.ending(today, calendar: calendar).earlier(calendar: calendar)
        #expect(range.start == day(-27))
        #expect(range.end == day(-14))
    }

    @Test func laterMoves14DaysForward() {
        let range = ChartRange.ending(day(-28), calendar: calendar).later(today: today, calendar: calendar)
        #expect(range.start == day(-27))
        #expect(range.end == day(-14))
    }

    @Test func laterNeverGoesPastToday() {
        let range = ChartRange.ending(day(-5), calendar: calendar).later(today: today, calendar: calendar)
        #expect(range == ChartRange.ending(today, calendar: calendar))
    }

    @Test func laterIsThereUntilTheRangeEndsToday() {
        #expect(ChartRange.ending(day(-1), calendar: calendar).canGoLater(today: today))
        #expect(!ChartRange.ending(today, calendar: calendar).canGoLater(today: today))
    }

    @Test func earlierIsThereWhileACheckInIsBeforeTheRange() {
        let range = ChartRange.ending(today, calendar: calendar)
        #expect(range.canGoEarlier(earliestCheckIn: day(-14)))
        #expect(!range.canGoEarlier(earliestCheckIn: day(-13)))
        #expect(!range.canGoEarlier(earliestCheckIn: nil))
    }

    @Test func theAxisLabelsTheEndsAndTwoDaysBetween() {
        let range = ChartRange.ending(today, calendar: calendar)
        #expect(range.labeledDays(isCompact: false, calendar: calendar) == [day(-13), day(-9), day(-4), today])
        #expect(range.labeledDays(isCompact: true, calendar: calendar) == [day(-13), today])
    }
}
