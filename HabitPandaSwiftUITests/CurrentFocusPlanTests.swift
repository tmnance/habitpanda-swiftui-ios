import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What Current Focus shows, built from rows already loaded, when a time of day is done, and what's finished before one.
@Suite struct CurrentFocusPlanTests {
    let store: TestStore
    let calendar = Calendar.newYork
    /// A Wednesday, so yesterday is a Tuesday.
    let today = Calendar.newYork.day(2026, 3, 11)
    var yesterday: Date { calendar.adding(days: -1, to: today) }
    let morning: TimeWindow
    let afternoon: TimeWindow
    let evening: TimeWindow

    init() {
        let store = TestStore()
        self.store = store
        morning = store.makeTimeWindow(name: "Morning", order: 0)
        afternoon = store.makeTimeWindow(name: "Afternoon", order: 1)
        evening = store.makeTimeWindow(name: "Evening", order: 2)
    }

    var windows: [TimeWindow] { [morning, afternoon, evening] }

    func habit(_ name: String, in windows: [TimeWindow] = [], cooldown: Int = 0) -> Habit {
        let habit = store.makeHabit(name: name)
        habit.timeWindows = windows
        habit.checkInCooldownDays = Int32(cooldown)
        return habit
    }

    func entry(_ window: TimeWindow, on day: Date) -> MostRecentTimeWindowStore.Entry {
        MostRecentTimeWindowStore.Entry(date: day, timeWindowID: window.uuid!)
    }

    /// Builds the plan from the check-ins it needs, which Current Focus reads with the grid's fetch.
    func plan(_ habits: [Habit], lastFinished: MostRecentTimeWindowStore.Entry?) throws -> CurrentFocusPlan {
        try store.save()
        let start = CurrentFocusPlan.checkInsStart(habits: habits, today: today, calendar: calendar)
        return CurrentFocusPlan(
            timeWindows: windows,
            habits: habits,
            checkIns: try CheckIn.forGrid(from: Day(start, calendar: calendar), context: store.context),
            mostRecent: lastFinished,
            today: today,
            calendar: calendar
        )
    }

    /// The plan in words: "Morning: A, B", "yesterday, finishing Evening: A", or "done".
    func shown(_ plan: CurrentFocusPlan) -> String {
        func names(_ habits: [Habit]) -> String {
            habits.isEmpty ? "none" : habits.map(\.name).joined(separator: ", ")
        }
        switch plan.focus {
        case .wrapUpYesterday(let finishing, let habits):
            return "yesterday, finishing \(finishing.displayName): \(names(habits))"
        case .window(let window, let habits):
            return "\(window.displayName): \(names(habits))"
        case .done:
            return "done"
        }
    }

    // MARK: - Which window

    @Test func todayStartsAtItsFirstWindowOnceYesterdayIsFinished() throws {
        let habits = [habit("Anytime"), habit("Morning habit", in: [morning]), habit("Evening habit", in: [evening])]

        let plan = try plan(habits, lastFinished: entry(evening, on: yesterday))

        #expect(shown(plan) == "Morning: Anytime, Morning habit")
    }

    @Test func yesterdaysOpenWindowsComeFirstUntilSomethingIsFinishedToday() throws {
        let habits = [habit("Anytime"), habit("Morning habit", in: [morning]), habit("Evening habit", in: [evening])]

        #expect(
            try shown(plan(habits, lastFinished: nil))
                == "yesterday, finishing Evening: Anytime, Morning habit, Evening habit")
        #expect(
            try shown(plan(habits, lastFinished: entry(morning, on: yesterday)))
                == "yesterday, finishing Evening: Anytime, Evening habit")
        #expect(try shown(plan(habits, lastFinished: entry(morning, on: today))) == "Afternoon: Anytime")
    }

    @Test func yesterdayIsSkippedWhenNothingIsOpenInIt() throws {
        let done = habit("Done yesterday")
        let snoozed = habit("Snoozed yesterday")
        store.makeCheckIn(for: done, on: yesterday, type: .success, value: nil)
        store.makeCheckIn(for: snoozed, on: yesterday, type: .dayOff, value: nil)

        #expect(try shown(plan([done, snoozed], lastFinished: nil)) == "Morning: Done yesterday, Snoozed yesterday")
    }

    @Test func eachFinishMovesTodayToTheNextWindowThenDone() throws {
        let habits = [habit("Anytime")]

        let afterMorning = try plan(habits, lastFinished: entry(morning, on: today))
        #expect(shown(afterMorning) == "Afternoon: Anytime")

        let afterEvening = try plan(habits, lastFinished: entry(evening, on: today))
        #expect(shown(afterEvening) == "done")
    }

    /// What Finish Up moves to, which "Nothing left" names: the next window today, none after the last, and today's
    /// first after yesterday's wrap-up.
    @Test func eachPlanKnowsWhereFinishUpGoesNext() throws {
        let habits = [habit("Anytime")]

        #expect(try plan(habits, lastFinished: entry(evening, on: yesterday)).next?.name == "Afternoon")
        #expect(try plan(habits, lastFinished: entry(afternoon, on: today)).next == nil)
        let wrapUp = try plan(habits, lastFinished: nil)
        #expect(wrapUp.isForYesterday)
        #expect(wrapUp.next?.name == "Morning")
        #expect(try plan(habits, lastFinished: entry(evening, on: today)).next == nil)
    }

    @Test func windowsInactiveTodayAreSkipped() throws {
        afternoon.applicableDayIndexes = [1, 2]  // Monday and Tuesday; today is a Wednesday
        let habits = [habit("Anytime")]

        #expect(try shown(plan(habits, lastFinished: entry(morning, on: today))) == "Evening: Anytime")
        // Yesterday, a Tuesday, still had its afternoon.
        #expect(
            try shown(plan(habits, lastFinished: entry(morning, on: yesterday)))
                == "yesterday, finishing Evening: Anytime")
    }

    @Test func noWindowActiveTodayIsDone() throws {
        for window in windows { window.applicableDayIndexes = [1, 2] }
        let habits = [habit("Anytime")]

        #expect(try shown(plan(habits, lastFinished: entry(evening, on: yesterday))) == "done")
    }

    @Test func aDeletedFinishedWindowStartsTodayOver() throws {
        let gone = MostRecentTimeWindowStore.Entry(date: today, timeWindowID: UUID())

        let plan = try plan([habit("Anytime")], lastFinished: gone)

        #expect(shown(plan) == "Morning: Anytime")
        #expect(!plan.stops.contains { $0.standing == .finished })
    }

    // MARK: - Which habits

    @Test func aCheckInOrADayOffThatDayTakesAHabitOff() throws {
        let checkedIn = habit("Checked in")
        let snoozed = habit("Snoozed")
        let open = habit("Open")
        store.makeCheckIn(for: checkedIn, on: today, type: .successOrFailure, value: "❌")
        store.makeCheckIn(for: snoozed, on: today, type: .dayOff, value: nil)

        #expect(
            try shown(plan([checkedIn, snoozed, open], lastFinished: entry(evening, on: yesterday))) == "Morning: Open")
    }

    /// From the grid or a reminder, with nothing finished today. One from before yesterday ends nothing.
    @Test(arguments: [CheckInType.success, .dayOff])
    func aCheckInOrDayOffTodayEndsYesterdaysWrapUp(type: CheckInType) throws {
        let done = habit("Done today")
        let open = habit("Open")
        store.makeCheckIn(for: done, on: calendar.adding(days: -1, to: yesterday), type: type, value: nil)
        #expect(
            try shown(plan([done, open], lastFinished: nil)) == "yesterday, finishing Evening: Done today, Open")

        store.makeCheckIn(for: done, on: today, type: type, value: nil)
        #expect(try shown(plan([done, open], lastFinished: nil)) == "Morning: Open")
        #expect(try shown(plan([done, open], lastFinished: entry(morning, on: yesterday))) == "Morning: Open")
    }

    @Test func aCooldownKeepsAHabitOffUntilItEnds() throws {
        let inCooldown = habit("In cooldown", cooldown: 2)
        let cooledDown = habit("Cooled down", cooldown: 2)
        let dayOffOnly = habit("Day off only", cooldown: 2)
        store.makeCheckIn(for: inCooldown, on: calendar.adding(days: -2, to: today), type: .success, value: nil)
        store.makeCheckIn(for: cooledDown, on: calendar.adding(days: -3, to: today), type: .success, value: nil)
        // A day off doesn't start a cooldown.
        store.makeCheckIn(for: dayOffOnly, on: calendar.adding(days: -2, to: today), type: .dayOff, value: nil)

        #expect(
            try shown(plan([inCooldown, cooledDown, dayOffOnly], lastFinished: entry(evening, on: yesterday)))
                == "Morning: Cooled down, Day off only")
    }

    @Test func aCooldownThatStartedBeforeYesterdayStillClosesYesterday() throws {
        let longCooldown = habit("Long cooldown", cooldown: 3)
        let other = habit("Other")
        store.makeCheckIn(for: longCooldown, on: calendar.adding(days: -3, to: yesterday), type: .success, value: nil)

        #expect(try shown(plan([longCooldown, other], lastFinished: nil)) == "yesterday, finishing Evening: Other")
        #expect(
            try shown(plan([longCooldown, other], lastFinished: entry(evening, on: yesterday)))
                == "Morning: Long cooldown, Other")
    }

    @Test func habitsCreatedLaterOrInactiveThatDayAreLeftOut() throws {
        let createdToday = habit("Created today")
        createdToday.createdAt = calendar.date(byAdding: .hour, value: 9, to: today)!
        let weekendsOnly = habit("Weekends only")
        weekendsOnly.applicableDayIndexes = [0, 6]
        let every = habit("Every day")

        #expect(
            try shown(plan([createdToday, weekendsOnly, every], lastFinished: nil))
                == "yesterday, finishing Evening: Every day")
        #expect(
            try shown(plan([createdToday, weekendsOnly, every], lastFinished: entry(evening, on: yesterday)))
                == "Morning: Created today, Every day")
    }

    /// Every habit of the time of day, with an answer or without, and only today's.
    @Test func theDueOnesAreThoseWithAnAnswerToo() throws {
        let habits = [habit("Anytime"), habit("Morning habit", in: [morning]), habit("Evening habit", in: [evening])]
        let resting = habit("Weekends only")
        resting.applicableDayIndexes = [0, 6]
        store.makeCheckIn(for: habits[1], on: today, type: .success, value: nil)

        let plan = try plan(habits + [resting], lastFinished: entry(evening, on: yesterday))

        #expect(plan.habits.map(\.name) == ["Anytime"])
        #expect(plan.due.map(\.name) == ["Anytime", "Morning habit"])
        #expect(try self.plan(habits, lastFinished: entry(evening, on: today)).due.isEmpty)
    }

    // MARK: - When a time of day is done

    @Test func theLastAnswerClearsATimeOfDay() throws {
        let habits = [habit("Read", in: [morning]), habit("Stretch", in: [morning]), habit("Walk", in: [evening])]
        let finished = entry(evening, on: yesterday)
        let open = try plan(habits, lastFinished: finished)
        store.makeCheckIn(for: habits[0], on: today, type: .success, value: nil)
        let oneLeft = try plan(habits, lastFinished: finished)
        #expect(!oneLeft.clears(open))
        store.makeCheckIn(for: habits[1], on: today, type: .dayOff, value: nil)
        let noneLeft = try plan(habits, lastFinished: finished)
        #expect(noneLeft.clears(oneLeft))

        // Done already, so another answer changes nothing.
        #expect(!noneLeft.clears(noneLeft))
        // Another time of day, with nothing in it as the walk comes to it.
        #expect(try !plan(habits, lastFinished: entry(morning, on: today)).clears(oneLeft))
        #expect(try !plan(habits, lastFinished: entry(evening, on: today)).clears(oneLeft))
    }

    @Test func yesterdayAndAnotherDayArentCleared() throws {
        let read = habit("Read", in: [evening])
        let yesterdays = try plan([read], lastFinished: nil)
        #expect(yesterdays.isForYesterday)
        store.makeCheckIn(for: read, on: yesterday, type: .success, value: nil)
        // Today's morning, which has nothing in it.
        let todays = try plan([read], lastFinished: nil)
        #expect(shown(todays) == "Morning: none")
        #expect(!todays.clears(yesterdays))
    }

    // MARK: - What's finished before a time of day

    /// "Afternoon on today", or "nothing".
    func finishedLast(before window: TimeWindow) -> String {
        guard
            let entry = CurrentFocusPlan.lastFinish(
                before: window, on: today, timeWindows: windows, calendar: calendar),
            let window = windows.first(where: { $0.uuid == entry.timeWindowID })
        else { return "nothing" }
        let day = entry.date
        return "\(window.displayName) on \(day == today ? "today" : day == yesterday ? "yesterday" : "\(day)")"
    }

    @Test func itsTheTimeOfDayBeforeItThatDay() {
        #expect(finishedLast(before: evening) == "Afternoon on today")
        #expect(finishedLast(before: afternoon) == "Morning on today")
        afternoon.applicableDayIndexes = [1, 2]  // not on Wednesdays
        #expect(finishedLast(before: evening) == "Morning on today")
    }

    @Test func beforeTheFirstItsTheDayBeforesLast() {
        #expect(finishedLast(before: morning) == "Evening on yesterday")
    }

    @Test func withNoneBeforeItItsNothing() {
        for window in windows { window.applicableDayIndexes = [3] }  // Wednesdays only

        #expect(finishedLast(before: morning) == "nothing")
    }

    /// A time of day is the one the walk is at with what's finished before it as the last.
    @Test func eachIsTheOneTheWalkIsAtAfterIt() throws {
        let habits = [habit("Anytime")]
        for window in windows {
            let last = CurrentFocusPlan.lastFinish(before: window, on: today, timeWindows: windows, calendar: calendar)
            #expect(try plan(habits, lastFinished: last).window?.name == window.name)
        }
    }
}
