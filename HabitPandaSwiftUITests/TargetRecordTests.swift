import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A habit's target history: a record for each target it has had, written as the form saves and read by day.
@Suite struct TargetRecordTests {
    let store = TestStore()
    let monday = Day(2026, 3, 9)
    let tuesday = Day(2026, 3, 10)
    let friday = Day(2026, 3, 13)

    /// A habit made in the form on a day.
    func makeHabit(target: Int = 5, on day: Day) throws -> Habit {
        var form = HabitForm()
        form.values.name = "Meditate"
        form.target = target
        return try form.save(on: day, context: store.context)
    }

    /// Changes the habit in the form, and saves it on a day.
    func edit(_ habit: Habit, on day: Day, _ change: (inout HabitForm) -> Void) throws {
        var form = HabitForm(habit: habit)
        change(&form)
        try form.save(on: day, context: store.context)
    }

    /// Each record of the habit, as "2026-03-10: 5 a week", with "start" for no day.
    func history(of habit: Habit) throws -> [String] {
        try TargetRecord.all(of: habit, context: store.context).map {
            "\($0.day?.stored ?? "start"): \($0.target.perWeekWithWhatCounts)"
        }
    }

    // MARK: - As the form saves

    @Test func aNewHabitsTargetStartsTheDayItsSaved() throws {
        var form = HabitForm()
        form.values.name = "Read"
        form.type = .number
        form.isWeeklyTotal = true
        form.values.amount = "100"
        form.values.unit = "pages"

        var habit: Habit?
        let saves = try store.saveCount { habit = try form.save(on: tuesday, context: store.context) }

        #expect(saves == 1)
        #expect(try history(of: #require(habit)) == ["2026-03-10: 100 pages a week"])
    }

    @Test func aChangedTargetIsKeptFromTheDayItChanged() throws {
        let habit = try makeHabit(target: 5, on: monday)

        let saves = try store.saveCount { try edit(habit, on: friday) { $0.target = 3 } }

        #expect(saves == 1)
        #expect(try history(of: habit) == ["2026-03-09: 5 a week", "2026-03-13: 3 a week"])
    }

    /// One of each change that decides what counts, or how much is enough.
    @Test func everyPartOfATargetIsKept() throws {
        let habit = try makeHabit(target: 5, on: Day(2026, 3, 1))
        try edit(habit, on: Day(2026, 3, 2)) { $0.type = .letterGrade }
        try edit(habit, on: Day(2026, 3, 3)) { $0.whatCounts = WhatCounts(type: .letterGrade, lowest: "B") }
        try edit(habit, on: Day(2026, 3, 4)) {
            $0.type = .number
            $0.values.amount = "7"
        }
        try edit(habit, on: Day(2026, 3, 5)) { $0.values.amount = "7.5" }
        try edit(habit, on: Day(2026, 3, 6)) { $0.values.amountRule = .orFewer }
        try edit(habit, on: Day(2026, 3, 7)) { $0.isWeeklyTotal = true }
        try edit(habit, on: Day(2026, 3, 8)) { $0.values.unit = "hours" }

        #expect(
            try history(of: habit) == [
                "2026-03-01: 5 a week", "2026-03-02: 5 a week", "2026-03-03: 5 a week, B or better",
                "2026-03-04: 5 a week, 7 or more", "2026-03-05: 5 a week, 7.5 or more",
                "2026-03-06: 5 a week, 7.5 or fewer", "2026-03-07: 7.5 a week", "2026-03-08: 7.5 hours a week",
            ])
        // A plain habit's 5 and a grade habit's read the same in words.
        #expect(try habit.target(on: Day(2026, 3, 1), context: store.context).whatCounts.type == .success)
        #expect(try habit.target(on: Day(2026, 3, 2), context: store.context).whatCounts.type == .letterGrade)
    }

    /// The days of the week a habit is for change no count, and are kept as a target is: a week looked back on is read
    /// with the days it had.
    @Test func aChangeOfDaysIsKeptFromTheDayItChanged() throws {
        let habit = try makeHabit(target: 5, on: monday)
        func days() throws -> [String: [Int]] {
            let records = try TargetRecord.all(of: habit, context: store.context)
            return Dictionary(uniqueKeysWithValues: records.map { ($0.day?.stored ?? "start", $0.targetDays) })
        }
        let everyDay = Array(0...6)
        #expect(try days() == ["2026-03-09": everyDay])

        let saves = try store.saveCount { try edit(habit, on: friday) { $0.values.days = [.mon, .fri] } }

        #expect(saves == 1)
        #expect(try days() == ["2026-03-09": everyDay, "2026-03-13": [1, 5]])
        #expect(try history(of: habit) == ["2026-03-09: 5 a week", "2026-03-13: 5 a week"])

        // A day holds one of them, its last, and none when it ends as it began.
        try edit(habit, on: friday) { $0.values.days = [.sat] }
        #expect(try days() == ["2026-03-09": everyDay, "2026-03-13": [6]])
        try edit(habit, on: friday) { $0.values.days = Set(DayOfWeek.Day.allCases) }
        #expect(try days() == ["2026-03-09": everyDay])
    }

    /// Everything else in the form, saved on later days.
    @Test func anEditThatLeavesTheTargetAddsNothing() throws {
        let habit = try makeHabit(on: monday)
        let evening = store.makeTimeWindow(name: "Evening", order: 0)
        try store.save()

        try edit(habit, on: tuesday) { _ in }
        try edit(habit, on: friday) {
            $0.values.name = "Meditate twice"
            $0.picture.choose("🪷")
            $0.values.cooldownDays = 1
            $0.values.timeWindows = [evening]
            $0.values[meaningOf: "A"] = "On time"
            // A number habit's, which mean nothing to a plain one.
            $0.values.amount = "20"
            $0.values.unit = "pages"
        }

        #expect(habit.name == "Meditate twice" && habit.amount == 20)
        #expect(try history(of: habit) == ["2026-03-09: 5 a week"])
    }

    /// A habit made and changed on one day never had the first target for a day, and nor did one changed twice.
    @Test func aDaysLastTargetIsTheOneKept() throws {
        let habit = try makeHabit(target: 1, on: monday)
        try edit(habit, on: monday) { $0.target = 5 }
        #expect(try history(of: habit) == ["2026-03-09: 5 a week"])

        try edit(habit, on: friday) { $0.target = 4 }
        try edit(habit, on: friday) { $0.target = 3 }
        #expect(try history(of: habit) == ["2026-03-09: 5 a week", "2026-03-13: 3 a week"])
        // Back to what it was before that day, so nothing changed on it.
        try edit(habit, on: friday) { $0.target = 5 }
        #expect(try history(of: habit) == ["2026-03-09: 5 a week"])
    }

    /// Changed on a Friday in Tokyo, then on what is still Thursday in New York. The last change is the target it has, so
    /// no record may start after it.
    @Test func aChangeAfterATripWestIsStillTheLast() throws {
        let habit = try makeHabit(target: 5, on: monday)
        try edit(habit, on: friday) { $0.target = 4 }

        try edit(habit, on: friday.adding(days: -1)) { $0.target = 3 }

        #expect(try history(of: habit) == ["2026-03-09: 5 a week", "2026-03-12: 3 a week"])
        #expect(try habit.target(on: friday, context: store.context) == habit.target)
    }

    /// The same trip, and an edit that leaves the target alone: Friday's record stays on Friday.
    @Test func anUnchangedTargetAfterATripWestMovesNothing() throws {
        let habit = try makeHabit(target: 5, on: monday)
        try edit(habit, on: friday) { $0.target = 4 }

        try edit(habit, on: friday.adding(days: -1)) { $0.values.name = "Meditate twice" }

        #expect(try history(of: habit) == ["2026-03-09: 5 a week", "2026-03-13: 4 a week"])
    }

    /// A habit from before targets were kept has one with no day, which every change comes after. If the migration was cut
    /// short it has none, and the first edit keeps the target it had.
    @Test(arguments: [true, false]) func theFirstTargetOfAnOldHabitStays(migrated: Bool) throws {
        let habit = store.makeHabit()
        habit.frequencyPerWeek = 5
        if migrated { store.context.insert(TargetRecord(of: habit, from: nil)) }
        try store.save()
        #expect(try habit.target(on: monday, context: store.context).goal == 5)

        try edit(habit, on: friday) { $0.target = 3 }

        #expect(try history(of: habit) == ["start: 5 a week", "2026-03-13: 3 a week"])
    }

    @Test func aFailedSaveKeepsTheHistoryAsItWas() throws {
        let habit = try makeHabit(target: 5, on: monday)
        try edit(habit, on: friday) { $0.target = 4 }
        // A new check-in whose habit is deleted in the same save makes it fail.
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        store.context.insert(CheckIn(day: friday, habit: doomed, typeRaw: nil, valueRaw: nil))
        store.context.delete(doomed)

        // It would have taken Friday's place.
        #expect(throws: (any Error).self) { try edit(habit, on: friday) { $0.target = 3 } }

        #expect(!store.context.hasChanges)
        #expect(habit.frequencyPerWeek == 4)
        #expect(try history(of: habit) == ["2026-03-09: 5 a week", "2026-03-13: 4 a week"])
    }

    // MARK: - By day

    @Test func aDaysTargetIsTheOneItHadThen() throws {
        let habit = try makeHabit(target: 5, on: monday)
        try edit(habit, on: friday) { $0.target = 3 }
        let other = try makeHabit(target: 7, on: tuesday)

        func goal(_ habit: Habit, on day: Day) throws -> Double {
            try habit.target(on: day, context: store.context).goal
        }
        #expect(try goal(habit, on: monday) == 5)
        #expect(try goal(habit, on: Day(2026, 3, 12)) == 5)
        // From the day of the change, and on.
        #expect(try goal(habit, on: friday) == 3)
        #expect(try goal(habit, on: Day(2027, 1, 1)) == 3)
        // A check-in can be added for a day before the habit was made.
        #expect(try goal(habit, on: Day(2026, 3, 1)) == 5)
        #expect(try goal(other, on: friday) == 7)
    }

    /// Its columns are the habit's as they were, so what counted then is read as it was.
    @Test func whatCountedIsReadAsItWas() throws {
        let habit = try makeHabit(target: 5, on: monday)
        try edit(habit, on: tuesday) {
            $0.type = .letterGrade
            $0.whatCounts = WhatCounts(type: .letterGrade, lowest: "B")
        }
        try edit(habit, on: friday) { $0.whatCounts = WhatCounts(type: .letterGrade) }

        let then = try habit.target(on: tuesday, context: store.context).whatCounts
        #expect(!then.counts(.letterGrade, value: "C"))
        #expect(habit.whatCounts.counts(.letterGrade, value: "C"))
    }

    @Test func aHistoryThatCantBeReadThrows() throws {
        let store = TestStore(onDisk: true)
        let habit = store.makeHabit()
        store.context.insert(TargetRecord(of: habit, from: nil))
        try store.save()
        try store.breakFile()

        #expect(throws: (any Error).self) { try habit.target(on: monday, context: store.context) }
        var form = HabitForm(habit: habit)
        form.target = 3
        #expect(throws: (any Error).self) { try form.save(on: monday, context: store.context) }
        #expect(!store.context.hasChanges)
    }

    // MARK: - Deleting

    @Test func deletingAHabitTakesItsHistoryInTheSameSave() throws {
        let doomed = try makeHabit(target: 5, on: monday)
        try edit(doomed, on: friday) { $0.target = 3 }
        let kept = try makeHabit(target: 7, on: tuesday)

        let saves = try store.saveCount { try Habit.delete(doomed, context: store.context) }

        #expect(saves == 1)
        #expect(try store.context.fetch(FetchDescriptor<TargetRecord>()).map(\.habit) == [kept])
        #expect(try history(of: kept) == ["2026-03-10: 7 a week"])
    }
}
