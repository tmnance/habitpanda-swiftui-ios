import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// What counts toward a habit's target and its rolling sum (decided 2026-12-09): a miss and a day off don't; every
/// other check-in does, whatever its grade, and so does one with no type or no value. Saved, the query runs in SQL,
/// where a comparison with NULL is never true, so the check-ins with nil fields are the ones that would go missing.
@Suite struct CheckInCountingTests {
    /// Unsaved, the store matches the new check-ins in memory instead of in SQL: both must agree. Another habit's
    /// check-ins are left out either way.
    @Test(arguments: [true, false])
    func missesAndDaysOffAreLeftOut(saved: Bool) throws {
        let store = TestStore()
        let habit = store.makeHabit()
        let day = Calendar.newYork.day(2026, 12, 7)
        let counted = [
            store.makeCheckIn(for: habit, on: day, type: .success, value: "✅"),
            store.makeCheckIn(for: habit, on: day, type: .success, value: nil),
            store.makeCheckIn(for: habit, on: day, type: .successOrFailure, value: "✅"),
            store.makeCheckIn(for: habit, on: day, type: .successOrFailure, value: nil),
            store.makeCheckIn(for: habit, on: day, type: .letterGrade, value: "F"),
            store.makeCheckIn(for: habit, on: day, type: .sentimentEmoji, value: "😢"),
            store.makeCheckIn(for: habit, on: day, type: nil, value: nil),
        ]
        store.makeCheckIn(for: habit, on: day, type: .successOrFailure, value: "❌")
        store.makeCheckIn(for: habit, on: day, type: .dayOff, value: nil)
        store.makeCheckIn(for: store.makeHabit(name: "Other"), on: day, type: .success, value: "✅")
        if saved {
            try store.save()
        }

        let matched = try store.context.fetch(
            FetchDescriptor(
                predicate: CheckIn.countingTowardTarget(
                    habitID: habit.persistentModelID, whatCounts: habit.whatCounts)))

        #expect(Set(matched.compactMap(\.uuid)) == Set(counted.compactMap(\.uuid)))
    }

    /// A habit with only grades too low to count has a chart, at 0, instead of "Nothing to show yet."
    @Test func aGradeTooLowStartsTheChart() throws {
        let store = TestStore()
        let habit = store.makeHabit()
        habit.checkInTypeRaw = CheckInType.letterGrade.rawValue
        habit.lowestCounting = "B"
        store.makeCheckIn(for: habit, on: Calendar.newYork.day(2026, 12, 1), type: .dayOff, value: nil)
        store.makeCheckIn(for: habit, on: Calendar.newYork.day(2026, 12, 2), type: .letterGrade, value: "C")
        try store.save()

        #expect(
            try store.context.fetch(CheckIn.startOfChart(of: habit)).map(\.checkInDate)
                == [Calendar.newYork.day(2026, 12, 2)])

        store.makeCheckIn(for: habit, on: Calendar.newYork.day(2026, 12, 5), type: .letterGrade, value: "A")
        try store.save()
        #expect(
            try store.context.fetch(CheckIn.startOfChart(of: habit)).map(\.valueRaw) == ["C"],
            "a better grade later doesn't move its start")
    }
}
