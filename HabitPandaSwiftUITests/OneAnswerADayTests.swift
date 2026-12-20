import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A grade, a sentiment, a pass or a miss, or an amount is its day's one answer: a new one replaces what the day has, in one
/// save, and Undo brings that back. A plain habit's check-ins add up.
@Suite struct OneAnswerADayTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let day = Calendar.newYork.day(2026, 3, 10)

    struct Row: Equatable {
        let day: Date
        let value: String?
    }

    func makeHabit(_ type: CheckInType, name: String = "Habit") -> Habit {
        let habit = store.makeHabit(name: name)
        habit.checkInTypeRaw = type.rawValue
        return habit
    }

    /// The habit's check-ins as the store holds them, by day, then in the order they were added.
    func rows(of habit: Habit) throws -> [Row] {
        try store.checkIns(of: habit, sortBy: [SortDescriptor(\.checkInDate), SortDescriptor(\.createdAt)])
            .map { Row(day: $0.checkInDate, value: $0.typeRaw == "dayOff" ? "day off" : $0.value) }
    }

    func morning(of day: Date) -> Date {
        calendar.date(byAdding: .hour, value: 9, to: day)!
    }

    nonisolated static let answers: [(CheckInType, String, String)] = [
        (.letterGrade, "C", "B"), (.sentimentEmoji, "😐", "🙂"), (.successOrFailure, "✅", "❌"),
        (.successOrFailure, "❌", "✅"), (.number, "7", "7.5"),
    ]

    @Test(arguments: answers)
    func aNewAnswerReplacesTheDaysInOneSave(type: CheckInType, old: String, new: String) throws {
        let habit = makeHabit(type)
        let other = makeHabit(type, name: "Other")
        let yesterday = calendar.adding(days: -1, to: day)
        store.makeCheckIn(for: habit, on: yesterday, type: type, value: old)
        store.makeCheckIn(for: habit, on: day, type: type, value: old)
        store.makeCheckIn(for: other, on: day, type: type, value: old)
        try store.save()

        let saves = try store.saveCount {
            try habit.addCheckIn(forDate: morning(of: day), value: new, calendar: calendar, context: store.context)
        }

        #expect(saves == 1)
        #expect(!store.context.hasChanges)
        #expect(try rows(of: habit) == [Row(day: yesterday, value: old), Row(day: day, value: new)])
        #expect(try rows(of: other) == [Row(day: day, value: old)])
    }

    @Test(arguments: answers)
    func undoBringsBackTheAnswerItReplaced(type: CheckInType, old: String, new: String) throws {
        let habit = makeHabit(type)
        let replaced = store.makeCheckIn(for: habit, on: day, type: type, value: old)
        replaced.createdAt = morning(of: day)
        let uuid = replaced.uuid
        try store.save()
        let added = try habit.addCheckIn(forDate: day, value: new, calendar: calendar, context: store.context)
        #expect(added.replacedAny)

        let saves = try store.saveCount { try habit.undo(added, context: store.context) }

        #expect(saves == 1)
        let restored = try #require(try store.checkIns(of: habit).only)
        #expect(restored.value == old)
        #expect(restored.typeRaw == type.rawValue)
        #expect(restored.uuid == uuid)
        #expect(restored.createdAt == morning(of: day))
    }

    /// No migration: a day from before a day held one answer keeps all of them until a new one is picked.
    @Test func aDayHoldingSeveralKeepsThemUntilANewAnswerReplacesThemAll() throws {
        let habit = makeHabit(.letterGrade)
        for (hour, value) in [(8, "C"), (12, "B")] {
            let checkIn = store.makeCheckIn(for: habit, on: day, type: .letterGrade, value: value)
            checkIn.createdAt = calendar.date(byAdding: .hour, value: hour, to: day)!
        }
        let dayOff = store.makeCheckIn(for: habit, on: day, type: .dayOff, value: nil)
        dayOff.createdAt = calendar.date(byAdding: .hour, value: 7, to: day)!
        try store.save()
        let before = try rows(of: habit)
        #expect(before.map(\.value) == ["day off", "C", "B"])

        let added = try habit.addCheckIn(forDate: day, value: "A", calendar: calendar, context: store.context)
        #expect(try rows(of: habit) == [Row(day: day, value: "A")])

        try habit.undo(added, context: store.context)
        #expect(try rows(of: habit) == before)
    }

    @Test func aPlainHabitsCheckInsAddUp() throws {
        let habit = makeHabit(.success)
        try store.save()

        try habit.addCheckIn(forDate: day, calendar: calendar, context: store.context)
        let added = try habit.addCheckIn(forDate: morning(of: day), calendar: calendar, context: store.context)

        #expect(!added.replacedAny)
        #expect(try rows(of: habit) == [Row(day: day, value: nil), Row(day: day, value: nil)])
    }

    /// The replaced answer, saved at another hour of the day (in another time zone), was the habit's first.
    @Test func theFirstCheckInDateStaysRight() throws {
        let habit = makeHabit(.letterGrade)
        let oneAM = calendar.date(byAdding: .hour, value: 1, to: day)!
        store.makeCheckIn(for: habit, on: oneAM, type: .letterGrade, value: "C")
        store.makeCheckIn(for: habit, on: calendar.adding(days: 2, to: day), type: .letterGrade, value: "A")
        try store.save()
        #expect(habit.firstCheckInDate == oneAM)

        let added = try habit.addCheckIn(forDate: day, value: "B", calendar: calendar, context: store.context)
        #expect(habit.firstCheckInDate == day)

        try habit.undo(added, context: store.context)
        #expect(habit.firstCheckInDate == oneAM)
    }

    // MARK: - The type's rules

    @Test func onlyAPlainHabitHoldsSeveralADay() {
        #expect(!CheckInType.success.holdsOneAnswerADay)
        #expect(CheckInType.successOrFailure.holdsOneAnswerADay)
        #expect(CheckInType.letterGrade.holdsOneAnswerADay)
        #expect(CheckInType.sentimentEmoji.holdsOneAnswerADay)
    }

    @Test func theTargetIsAtMostSevenForATypeHoldingOneAnswerADay() {
        #expect(CheckInType.letterGrade.allowedTarget(12) == 7)
        #expect(CheckInType.successOrFailure.allowedTarget(8) == 7)
        #expect(CheckInType.sentimentEmoji.allowedTarget(5) == 5)
        #expect(CheckInType.success.allowedTarget(12) == 12)
    }

    /// What the day's options mark: a pass or fail check-in with no value is a pass.
    @Test func theDaysAnswersAreItsValuesOfTheType() throws {
        let habit = makeHabit(.successOrFailure)
        let checkIns = [
            store.makeCheckIn(for: habit, on: day, type: .successOrFailure, value: nil),
            store.makeCheckIn(for: habit, on: day, type: .dayOff, value: nil),
            store.makeCheckIn(for: habit, on: day, type: .letterGrade, value: "B"),
        ]

        #expect(CheckInType.successOrFailure.answers(in: checkIns) == ["✅"])
        #expect(CheckInType.letterGrade.answers(in: checkIns) == ["B"])
        #expect(CheckInType.sentimentEmoji.answers(in: checkIns).isEmpty)
    }
}

extension Collection {
    /// The one element, or nil when there are none or several.
    fileprivate var only: Element? {
        count == 1 ? first : nil
    }
}
