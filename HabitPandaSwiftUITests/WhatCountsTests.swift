import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// The lowest grade or mood that counts toward a habit's target (Q20, Q25): what the form offers, what it's called, and
/// what it leaves out of the count, on the grid and in the chart's query alike.
@Suite struct WhatCountsTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Sunday.
    let start = Calendar.newYork.day(2026, 3, 1)

    func makeHabit(_ type: CheckInType, lowest: String?) -> Habit {
        let habit = store.makeHabit(name: type.rawValue)
        habit.checkInTypeRaw = type.rawValue
        habit.lowestCounting = lowest
        return habit
    }

    // MARK: - The choices and their words

    @Test func theFormOffersAnyValueUpToOnlyTheBest() {
        #expect(
            WhatCounts.choices(for: .letterGrade).map(\.choiceName)
                == ["Any grade", "D or better", "C or better", "B or better", "Only A"])
        #expect(
            WhatCounts.choices(for: .sentimentEmoji).map(\.choiceName)
                == ["Any mood", "Bad or better", "Okay or better", "Good or better", "Only Great"])
        #expect(WhatCounts.choices(for: .success).isEmpty)
        #expect(WhatCounts.choices(for: .successOrFailure).isEmpty)
    }

    /// F or better is any grade, and a value of another type is left from before the habit's type changed.
    @Test func aLowestThatLeavesNothingOutIsAny() {
        #expect(WhatCounts(type: .letterGrade, lowest: "F") == WhatCounts(type: .letterGrade))
        #expect(WhatCounts(type: .sentimentEmoji, lowest: "B") == WhatCounts(type: .sentimentEmoji))
        #expect(WhatCounts(type: .success, lowest: "B") == WhatCounts(type: .success))
        #expect(WhatCounts(type: .letterGrade).words == nil)
        #expect(WhatCounts(type: .letterGrade, lowest: "B").tooLow == ["C", "D", "F"])
    }

    // MARK: - The count

    /// Every value of every type, and the awkward ones: no type, no value, and an empty value.
    static let everyCheckIn: [(CheckInType?, String?)] =
        [CheckInType.success, .successOrFailure, .letterGrade, .sentimentEmoji].flatMap { type in
            type.options.map { (type, $0) } + [(type, nil), (type, "")]
        } + [(.dayOff, nil), (nil, nil), (nil, "C")]

    nonisolated static let rules =
        WhatCounts.choices(for: .letterGrade) + WhatCounts.choices(for: .sentimentEmoji)

    /// The grid counts with `counts(_:value:)` and the chart with a query. Both must count the same check-ins, saved,
    /// where the query runs in SQL, or not, where it's matched in memory.
    @Test(arguments: rules, [true, false])
    func theChartsQueryCountsWhatTheGridDoes(rule: WhatCounts, saved: Bool) throws {
        let habit = makeHabit(rule.type, lowest: rule.lowest)
        let checkIns = Self.everyCheckIn.map { store.makeCheckIn(for: habit, on: start, type: $0, value: $1) }
        if saved { try store.save() }

        let matched = try store.context.fetch(
            FetchDescriptor(
                predicate: CheckIn.countingTowardTarget(
                    habitID: habit.persistentModelID, whatCounts: habit.whatCounts)))

        // The grid reads an empty value as none.
        let counted = checkIns.filter { habit.whatCounts.counts($0.type, value: $0.value) }
        #expect(Set(matched.compactMap(\.uuid)) == Set(counted.compactMap(\.uuid)))
        #expect(matched.count == counted.count)
        #expect(counted.count == checkIns.count - 2 - rule.tooLow.count)
    }

    @Test func aGradeTooLowIsLeftOutOfBothWeeks() throws {
        let habit = makeHabit(.letterGrade, lowest: "B")
        for (offset, grade) in ["A", "C", "B", "F", "D", "B", "A", "C", "A", "B"].enumerated() {
            store.makeCheckIn(
                for: habit, on: calendar.adding(days: offset, to: start), type: .letterGrade, value: grade)
        }
        let row = GridReport(
            habits: [habit], checkIns: try store.checkIns(), firstDay: Day(start, calendar: calendar), dayCount: 10
        ).row(for: habit)

        // B F D B | A C A B, with F on day 3 the first of the last 7 days.
        #expect(row.progress == 4)
        #expect(row.weekBefore == 2)
        // It has the same mark as any other grade (Q23).
        #expect(row.cell(7) == .grade("C"))
    }

    /// A value too low to count still answers the day: the habit isn't left today, on the grid or on Current Focus, and
    /// its reminders for today stop.
    @Test func aValueTooLowStillAnswersTheDay() throws {
        let habit = makeHabit(.sentimentEmoji, lowest: "🙂")
        // New today, so Current Focus has no yesterday to wrap up.
        habit.createdAt = start
        let window = store.makeTimeWindow(name: "Morning", order: 0)
        store.makeCheckIn(for: habit, on: start, type: .sentimentEmoji, value: "😢")
        let checkIns = try store.checkIns()

        let report = GridReport(
            habits: [habit], checkIns: checkIns, firstDay: Day(start, calendar: calendar), dayCount: 1)
        #expect(report.leftToday == 0)
        #expect(report.row(for: habit).progress == 0)
        let plan = CurrentFocusPlan(
            timeWindows: [window], habits: [habit], checkIns: checkIns, mostRecent: nil, today: start,
            calendar: calendar)
        #expect(plan.habits.isEmpty)
        #expect(ReminderSchedule.isSettled(habit, by: checkIns))
    }
}
