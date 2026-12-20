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
            ChartWords.summary(progress: 4, target: HabitTarget(whatCounts: counting, timesAWeek: 5), weekBefore: 3)
                == "4 in the last 7 days, target 5, B or better, up from 3 the week before")
        #expect(
            ChartWords.summary(progress: 0, target: HabitTarget(whatCounts: counting, timesAWeek: 5), weekBefore: nil)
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
        let five = HabitTarget(whatCounts: any, timesAWeek: 5)
        #expect(ChartWords.headline(progress: 4, target: five) == "4 of 5")
        #expect(ChartWords.weekBefore(3, target: five) == "3 the week before")
    }

    @Test func theSummarySaysWhichWayTheCountWent() {
        #expect(
            ChartWords.summary(progress: 4, target: HabitTarget(whatCounts: any, timesAWeek: 5), weekBefore: 3)
                == "4 in the last 7 days, target 5, up from 3 the week before")
        #expect(
            ChartWords.summary(progress: 4, target: HabitTarget(whatCounts: any, timesAWeek: 5), weekBefore: 6)
                == "4 in the last 7 days, target 5, down from 6 the week before")
        #expect(
            ChartWords.summary(progress: 4, target: HabitTarget(whatCounts: any, timesAWeek: 5), weekBefore: 4)
                == "4 in the last 7 days, target 5, the same as the week before")
    }

    /// A habit never checked in has no week before to compare with.
    @Test func theSummaryWithoutAWeekBeforeStopsAtTheTarget() {
        #expect(
            ChartWords.summary(progress: 0, target: HabitTarget(whatCounts: any, timesAWeek: 5), weekBefore: nil)
                == "0 in the last 7 days, target 5")
    }

    @Test func theKeyNamesTheTarget() {
        #expect(ChartWords.key(target: HabitTarget(whatCounts: any, timesAWeek: 5)) == "Target, 5 a week")
    }

    /// A weekly total counts in its unit, and its key says the total.
    @Test func aWeeklyTotalSaysItsAmountsInItsUnit() {
        let total = HabitTarget(
            whatCounts: WhatCounts(number: .init(amount: 100, rule: .weeklyTotal, unit: "pages")), timesAWeek: 3)
        #expect(ChartWords.headline(progress: 95, target: total) == "95 of 100 pages")
        #expect(ChartWords.weekBefore(80.5, target: total) == "80.5 pages the week before")
        #expect(
            ChartWords.summary(progress: 95, target: total, weekBefore: 80)
                == "95 pages in the last 7 days, target 100 pages, up from 80 pages the week before")
        #expect(ChartWords.key(target: total) == "Target, 100 pages a week")
        #expect(ChartWords.dayValue(95, target: total) == "95 pages in the 7 days to then")
        #expect(ChartWords.empty(whatCounts: total.whatCounts) == "None in these days.")
    }

    /// An amount on some days counts days, as a grade does, and says what a day needs.
    @Test func anAmountADaySaysWhatADayNeeds() {
        let sleep = HabitTarget(
            whatCounts: WhatCounts(number: .init(amount: 7, rule: .orMore, unit: "hours")), timesAWeek: 5)
        #expect(ChartWords.headline(progress: 4, target: sleep) == "4 of 5")
        #expect(
            ChartWords.summary(progress: 4, target: sleep, weekBefore: nil)
                == "4 in the last 7 days, target 5, 7 hours or more")
        #expect(ChartWords.key(target: sleep) == "Target, 5 a week")
        #expect(ChartWords.empty(whatCounts: sleep.whatCounts) == "None that count in these days.")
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
        #expect(
            ChartWords.dayValue(4, target: HabitTarget(whatCounts: any, timesAWeek: 5)) == "4 in the 7 days to then")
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
