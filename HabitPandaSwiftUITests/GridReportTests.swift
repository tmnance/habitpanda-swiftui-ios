import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What the All Habits grid draws for each habit and shown day, built from rows already loaded.
@Suite struct GridReportTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Sunday, so shown day 0 is a Sunday and day 6 a Saturday.
    let start = Calendar.newYork.day(2026, 3, 1)

    func day(_ offset: Int, from start: Date? = nil) -> Date {
        calendar.adding(days: offset, to: start ?? self.start)
    }

    func report(_ habits: [Habit], days: Int = 7, from start: Date? = nil) -> GridReport {
        let start = start ?? self.start
        // The grid's fetch: from the first shown day on, newest first.
        let first = Day(start, calendar: calendar)
        let checkIns = try! CheckIn.forGrid(from: first, context: store.context)
        return GridReport(habits: habits, checkIns: checkIns, firstDay: first, dayCount: days)
    }

    @Test func checkInsLandOnTheirDayByTypeAndValue() {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(3), type: .letterGrade, value: "B")
        store.makeCheckIn(for: habit, on: day(5), type: .successOrFailure, value: "❌")

        let row = report([habit]).row(for: habit)

        #expect(row.day(0).isEmpty)
        #expect(row.day(1) == [.success: [nil]])
        #expect(row.day(3) == [.letterGrade: ["B"]])
        #expect(row.day(5) == [.successOrFailure: ["❌"]])
    }

    @Test func nothingShowsBeforeTheFirstCheckIn() {
        let startsInside = store.makeHabit(name: "Starts inside")
        store.makeCheckIn(for: startsInside, on: day(2), type: .success, value: nil)
        let startsBefore = store.makeHabit(name: "Starts before")
        startsBefore.firstCheckInDay = Day(day(-10), calendar: calendar)
        let neverCheckedIn = store.makeHabit(name: "Never checked in")

        let report = report([startsInside, startsBefore, neverCheckedIn])

        #expect(report.row(for: startsInside).isBeforeFirstCheckIn(1))
        #expect(!report.row(for: startsInside).isBeforeFirstCheckIn(2))
        #expect(!report.row(for: startsBefore).isBeforeFirstCheckIn(0))
        #expect((0..<7).allSatisfy(report.row(for: neverCheckedIn).isBeforeFirstCheckIn))
    }

    /// A habit added after the report was built is drawn as one with no check-ins until the next load.
    @Test func aHabitTheReportDoesNotKnowHasNotStarted() {
        let habit = store.makeHabit()
        habit.picture = "🎯"
        habit.checkInTypeRaw = CheckInType.letterGrade.rawValue
        let row = report([]).row(for: habit)
        #expect(row.day(0).isEmpty)
        #expect(row.isBeforeFirstCheckIn(6))
        #expect(row.picture == "🎯")
        #expect(row.isNew)
        #expect(row.tap == .grade)
    }

    /// A row has its habit's picture, and "New" until the habit's first check-in, a day off among them, whether or not
    /// that day still shows.
    @Test func aRowHasItsPictureAndIsNewUntilItsFirstCheckIn() {
        let water = store.makeHabit(name: "Drink water")
        water.picture = "💧"
        store.makeCheckIn(for: water, on: day(-40), type: .dayOff, value: nil)
        let inbox = store.makeHabit(name: "Inbox zero")

        let report = report([water, inbox])

        #expect(report.row(for: water).picture == "💧")
        #expect(!report.row(for: water).isNew)
        #expect(report.row(for: inbox).picture == nil)
        #expect(report.row(for: inbox).isNew)
    }

    /// A mood below the lowest the habit counts has a gray face, by the rule that leaves it out of the target. None has
    /// one when any mood counts, and a grade too low to count looks as any other does.
    @Test func aMoodTooLowToCountIsGray() {
        let moods = ["😄", "🙂", "😐", "😟", "😢"]
        let journal = store.makeHabit(name: "Journal")
        journal.checkInTypeRaw = CheckInType.sentimentEmoji.rawValue
        journal.lowestCounting = "😐"
        let anyMood = store.makeHabit(name: "Any mood")
        anyMood.checkInTypeRaw = CheckInType.sentimentEmoji.rawValue
        for (offset, mood) in moods.enumerated() {
            store.makeCheckIn(for: journal, on: day(offset), type: .sentimentEmoji, value: mood)
            store.makeCheckIn(for: anyMood, on: day(offset), type: .sentimentEmoji, value: mood)
        }
        let graded = store.makeHabit(name: "Graded")
        graded.checkInTypeRaw = CheckInType.letterGrade.rawValue
        graded.lowestCounting = "B"
        store.makeCheckIn(for: graded, on: day(0), type: .letterGrade, value: "F")

        let report = report([journal, anyMood, graded])

        #expect((0..<7).filter(report.row(for: journal).isLowMood) == [3, 4])
        #expect((0..<7).filter(report.row(for: anyMood).isLowMood).isEmpty)
        #expect((0..<7).filter(report.row(for: graded).isLowMood).isEmpty)
    }

    @Test func inactiveDaysAfterTheFirstCheckInAreDaysOff() {
        let weekdays = Array(1...5)
        let startsInside = store.makeHabit(name: "Starts Tuesday", activeDays: weekdays)
        store.makeCheckIn(for: startsInside, on: day(2), type: .success, value: nil)
        let startsBefore = store.makeHabit(name: "Starts before", activeDays: weekdays)
        startsBefore.firstCheckInDay = Day(day(-10), calendar: calendar)

        let report = report([startsInside, startsBefore], days: 14)
        func daysOff(_ habit: Habit) -> [Int] {
            (0..<14).filter { report.row(for: habit).day($0)[.dayOff] != nil }
        }

        // Saturdays and Sundays, but not the Sunday before the first check-in.
        #expect(daysOff(startsInside) == [6, 7, 13])
        #expect(daysOff(startsBefore) == [0, 6, 7, 13])
    }

    /// A habit that isn't due today has a day off today even before its first check-in, so today's rings agree with
    /// "left today". The days before today still show nothing.
    @Test func todayIsADayOffForAHabitNotYetStartedThatIsNotDue() {
        // Day 0 is a Sunday, and day 6, the last shown, a Saturday.
        let weekdays = store.makeHabit(name: "Weekdays", activeDays: Array(1...5))
        let everyDay = store.makeHabit(name: "Every day")

        let onSaturday = report([weekdays, everyDay])
        #expect(onSaturday.row(for: weekdays).cell(6) == .dayOff)
        #expect(onSaturday.row(for: weekdays).noDayOff(6) == .notOneOfItsDays)
        #expect((0..<6).allSatisfy { onSaturday.row(for: weekdays).cell($0) == .beforeStart })
        #expect(onSaturday.row(for: everyDay).cell(6) == .beforeStart)

        let onFriday = report([weekdays], days: 6)
        #expect((0..<6).allSatisfy { onFriday.row(for: weekdays).cell($0) == .beforeStart })
    }

    @Test func cooldownDaysFollowTheLatestCheckInThatIsNotADayOff() {
        let habit = store.makeHabit()
        habit.checkInCooldownDays = 2
        store.makeCheckIn(for: habit, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(3), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(5), type: .dayOff, value: nil)

        let row = report([habit]).row(for: habit)

        #expect(row.day(2)[.dayOff] == nil)
        #expect(row.day(4)[.dayOff] == [nil])
        #expect(row.day(5)[.dayOff] == [nil, nil])
        #expect(row.day(6)[.dayOff] == nil)
    }

    @Test func cooldownStopsAtTheLastDayShown() {
        let habit = store.makeHabit()
        habit.checkInCooldownDays = 3
        store.makeCheckIn(for: habit, on: day(5), type: .success, value: nil)

        let row = report([habit]).row(for: habit)

        #expect(row.days.count == 7)
        #expect(row.day(6)[.dayOff] == [nil])
    }

    /// 2026-03-08 is 23 hours long in New York; days are counted by the calendar, not by 24 hours.
    @Test func daysAreCalendarDaysAcrossDaylightSaving() {
        let start = calendar.day(2026, 3, 5)
        let habit = store.makeHabit()
        let ninth = calendar.day(2026, 3, 9)
        store.makeCheckIn(
            for: habit, on: calendar.date(byAdding: .hour, value: 9, to: ninth)!, type: .success, value: nil)

        let row = report([habit], from: start).row(for: habit)

        #expect(row.day(4) == [.success: [nil]])
        #expect(row.isBeforeFirstCheckIn(3))
        #expect(!row.isBeforeFirstCheckIn(4))
    }

    @Test func aCellShowsOneThing() {
        func cell(_ day: GridReport.DayValues, first: Int? = 0) -> GridReport.Cell {
            GridReport.Row(days: [[:], day], firstCheckInOffset: first).cell(1)
        }
        #expect(cell([.success: [nil, nil]]) == .done(2))
        // A pass hides that day's misses, and any check-in hides a day off.
        #expect(cell([.successOrFailure: ["❌", "✅"]]) == .done(1))
        #expect(cell([.successOrFailure: ["❌", "❌"], .dayOff: [nil]]) == .missed(2))
        #expect(cell([.letterGrade: ["A", "C"]]) == .grade("C"))
        #expect(cell([.sentimentEmoji: ["🙂"], .letterGrade: ["C"]]) == .mood("🙂"))
        #expect(cell([.letterGrade: [nil]]) == .grade(""))
        #expect(cell([.dayOff: [nil]]) == .dayOff)
        #expect(cell([:]) == .empty)
        #expect(cell([:], first: 2) == .beforeStart)
        #expect(cell([:], first: nil) == .beforeStart)
    }

    /// A weekday the habit skips and a cooldown day are off already, with no check-in stored for them.
    @Test func aDayOffCanBeTakenOnlyOnAnEmptyDay() {
        let habit = store.makeHabit(activeDays: Array(1...5))
        habit.checkInCooldownDays = 1
        store.makeCheckIn(for: habit, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(3), type: .dayOff, value: nil)

        let row = report([habit]).row(for: habit)

        // Day 0 is a Sunday before the first check-in, 2 follows the check-in, and 6 is a Saturday.
        #expect((0..<7).filter(row.canTakeDayOff) == [0, 4, 5])
    }

    /// The day's options say why Day Off can't be tapped. A day off taken by hand comes first, since the day's options
    /// list it with Remove, even on a day that would be off anyway.
    @Test func whyADayOffCanNotBeTaken() {
        let habit = store.makeHabit(name: "Weekdays", activeDays: Array(1...5))
        habit.checkInCooldownDays = 2
        store.makeCheckIn(for: habit, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(4), type: .dayOff, value: nil)
        let takenOnASkippedDay = store.makeHabit(name: "Taken on a Saturday", activeDays: Array(1...5))
        store.makeCheckIn(for: takenOnASkippedDay, on: day(1), type: .success, value: nil)
        store.makeCheckIn(for: takenOnASkippedDay, on: day(6), type: .dayOff, value: nil)

        let report = report([habit, takenOnASkippedDay])
        let row = report.row(for: habit)

        #expect(
            (0..<7).map(row.noDayOff) == [
                nil, .checkedIn, .coolingDown(dueAgain: 4), .coolingDown(dueAgain: 4), .taken, nil, .notOneOfItsDays,
            ])
        #expect(report.row(for: takenOnASkippedDay).noDayOff(6) == .taken)
    }

    @Test func whyADayOffCanNotBeTakenIsSaid() {
        func sentence(_ reason: GridReport.NoDayOff, _ offset: Int, isToday: Bool = false) -> String {
            reason.sentence(offset: offset, date: day(offset), isToday: isToday, calendar: calendar)
        }
        #expect(sentence(.checkedIn, 1) == "A day with a check-in can't be a day off.")
        #expect(sentence(.taken, 6, isToday: true) == "You took today off.")
        #expect(sentence(.taken, 4) == "This is already a day off. You took it.")
        // Day 6 is a Saturday, and day 4 a Thursday.
        #expect(sentence(.notOneOfItsDays, 6) == "Saturday isn't one of its days, so it's a day off.")
        #expect(sentence(.coolingDown(dueAgain: 4), 2) == "Cooling down until Thursday.")
        #expect(sentence(.coolingDown(dueAgain: 4), 3, isToday: true) == "Cooling down until tomorrow.")
        #expect(sentence(.coolingDown(dueAgain: 4), 2, isToday: true) == "Cooling down until Thursday.")
    }

    @Test func aCellIsSpoken() {
        #expect(GridReport.Cell.done(1).spoken(isToday: false) == "checked in")
        #expect(GridReport.Cell.done(2).spoken(isToday: false) == "checked in 2 times")
        #expect(GridReport.Cell.missed(1).spoken(isToday: false) == "missed")
        #expect(GridReport.Cell.grade("B").spoken(isToday: false) == "rated B")
        #expect(GridReport.Cell.mood("🙂").spoken(isToday: false) == "rated good")
        #expect(GridReport.Cell.mood("").spoken(isToday: false) == "checked in")
        #expect(GridReport.Cell.empty.spoken(isToday: false) == "not checked in")
    }

    /// The stripes go on every past day before the first check-in, and on every past day of a habit never checked in,
    /// but not on today, which keeps its ring, nor under a past priority's star.
    @Test func theStripesAreOnThePastDaysBeforeTheFirstCheckIn() {
        let empty = [GridReport.DayValues](repeating: [:], count: 7)
        let startsOnDay4 = GridReport.Row(days: empty, firstCheckInOffset: 4)
        #expect((0..<7).filter(startsOnDay4.isNotStarted) == [0, 1, 2, 3])

        let neverStarted = GridReport.Row(days: empty, firstCheckInOffset: nil)
        #expect((0..<7).filter(neverStarted.isNotStarted) == [0, 1, 2, 3, 4, 5])

        let wasAPriority = GridReport.Row(days: empty, firstCheckInOffset: nil, priorities: [2, 6])
        #expect((0..<7).filter(wasAPriority.isNotStarted) == [0, 1, 3, 4, 5])

        let startedBefore = GridReport.Row(days: empty, firstCheckInOffset: -3)
        #expect((0..<7).filter(startedBefore.isNotStarted).isEmpty)
    }

    /// Before the first check-in, a weekday the habit skips isn't a day off, so the stripes run on through it. Today's
    /// day off keeps its Z's.
    @Test func theStripesRunThroughTheDaysTheHabitSkips() {
        // Day 0 is a Sunday, and day 6, the last shown, a Saturday.
        let weekdays = store.makeHabit(name: "Weekdays", activeDays: Array(1...5))
        let row = report([weekdays]).row(for: weekdays)
        #expect((0..<7).filter(row.isNotStarted) == [0, 1, 2, 3, 4, 5])
        #expect(row.cell(6) == .dayOff)
    }

    /// A past day before the first check-in is spoken as its stripes show it, where it used to sound like a day missed.
    /// Today can still be checked in.
    @Test func aDayBeforeTheFirstCheckInIsNotStarted() {
        #expect(GridReport.Cell.beforeStart.spoken(isToday: false) == "not started")
        #expect(GridReport.Cell.beforeStart.spoken(isToday: true) == "not checked in")
    }

    /// Progress beside the target: every check-in of the last 7 days, today's included, but a day off and a miss.
    @Test func progressCountsTheLastSevenDays() {
        let habit = store.makeHabit()
        habit.checkInCooldownDays = 1
        store.makeCheckIn(for: habit, on: day(6), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(7), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(8), type: .successOrFailure, value: "✅")
        store.makeCheckIn(for: habit, on: day(9), type: .successOrFailure, value: "❌")
        store.makeCheckIn(for: habit, on: day(10), type: .dayOff, value: nil)
        store.makeCheckIn(for: habit, on: day(11), type: .letterGrade, value: "D")
        store.makeCheckIn(for: habit, on: day(12), type: .sentimentEmoji, value: "😢")
        store.makeCheckIn(for: habit, on: day(13), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(13), type: .success, value: nil)

        // Day 6 is before the last 7 of 14. The cooldown adds days off, which count for nothing either.
        #expect(report([habit], days: 14).row(for: habit).progress == 6)
    }

    /// Habit details holds the last 7 days against the 7 before them, counted the same way.
    @Test func theWeekBeforeCountsTheSevenDaysBeforeThose() {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: day(0), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(6), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(6), type: .success, value: nil)
        store.makeCheckIn(for: habit, on: day(7), type: .successOrFailure, value: "✅")
        store.makeCheckIn(for: habit, on: day(8), type: .successOrFailure, value: "❌")
        store.makeCheckIn(for: habit, on: day(9), type: .dayOff, value: nil)
        store.makeCheckIn(for: habit, on: day(10), type: .letterGrade, value: "C")
        store.makeCheckIn(for: habit, on: day(14), type: .success, value: nil)

        // Days 1 to 7 are the week before days 8 to 14; day 0 is before both.
        let row = report([habit], days: 15).row(for: habit)
        #expect(row.weekBefore == 3)
        #expect(row.progress == 2)
        // With only 7 days shown, there's no week before.
        #expect(report([habit], days: 7, from: day(8)).row(for: habit).weekBefore == 0)
    }

    @Test func aMarkSaysHowManyTimesWhenItsMoreThanOne() {
        #expect(GridReport.Cell.done(1).timesShown == nil)
        #expect(GridReport.Cell.done(2).timesShown == 2)
        #expect(GridReport.Cell.missed(1).timesShown == nil)
        #expect(GridReport.Cell.missed(3).timesShown == 3)
        #expect(GridReport.Cell.empty.timesShown == nil)
    }

    /// The grid's "left today" agrees with Current Focus: a habit is left when it's active today, nothing is recorded
    /// today, and it's out of its cooldown. Day 6 is a Saturday.
    @Test func leftTodayCountsAsCurrentFocusDoes() throws {
        let weekdays = Array(1...5)
        let open = store.makeHabit(name: "Open")
        let checkedIn = store.makeHabit(name: "Checked in")
        store.makeCheckIn(for: checkedIn, on: day(6), type: .success, value: nil)
        let missed = store.makeHabit(name: "Missed")
        store.makeCheckIn(for: missed, on: day(6), type: .successOrFailure, value: "❌")
        let dayOff = store.makeHabit(name: "Day off")
        store.makeCheckIn(for: dayOff, on: day(6), type: .dayOff, value: nil)
        let notStartedWeekdays = store.makeHabit(name: "Weekdays, never checked in", activeDays: weekdays)
        let startedWeekdays = store.makeHabit(name: "Weekdays", activeDays: weekdays)
        store.makeCheckIn(for: startedWeekdays, on: day(1), type: .success, value: nil)
        let coolingDown = store.makeHabit(name: "Cooling down")
        coolingDown.checkInCooldownDays = 2
        store.makeCheckIn(for: coolingDown, on: day(5), type: .success, value: nil)
        try store.save()

        let all = [open, checkedIn, missed, dayOff, notStartedWeekdays, startedWeekdays, coolingDown]
        #expect(report(all).leftToday == 1)
        #expect(report([checkedIn]).leftToday == 0)
        #expect(GridReport.empty.leftToday == 0)
    }
}
