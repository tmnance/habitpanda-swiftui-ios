import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// Reorder Habits: what a drag and VoiceOver's moves do, when there's something to lose, and what's saved.
@Suite struct HabitOrderTests {
    let store = TestStore()

    /// Habits A, B, and so on, saved at these places.
    func makeHabits(in store: TestStore, at places: [Int32]) throws -> [Habit] {
        let habits = places.enumerated().map { index, place in
            let habit = store.makeHabit(name: String(UnicodeScalar(65 + UInt8(index))))
            habit.order = place
            return habit
        }
        try store.save()
        return habits
    }

    @Test func aDragMovesAHabitAndChangesNothingYet() throws {
        let habits = try makeHabits(in: store, at: [0, 1, 2, 3])
        var order = HabitOrder(habits)
        #expect(!order.isChanged)

        order.move(from: [3], to: 0)
        #expect(order.habits.map(\.name) == ["D", "A", "B", "C"])
        #expect(order.isChanged)
        #expect(habits.map(\.order) == [0, 1, 2, 3])
        #expect(!store.context.hasChanges)
    }

    @Test func aHabitPutBackIsNoChange() throws {
        var order = HabitOrder(try makeHabits(in: store, at: [0, 1, 2]))
        order.move(from: [0], to: 3)
        #expect(order.isChanged)
        order.move(from: [2], to: 0)
        #expect(!order.isChanged)
    }

    @Test func voiceOverMovesOnePlaceAndStopsAtTheEnds() throws {
        let habits = try makeHabits(in: store, at: [0, 1, 2])
        var order = HabitOrder(habits)
        #expect(!order.canMove(habits[0], by: -1))
        #expect(order.canMove(habits[0], by: 1))
        #expect(!order.canMove(habits[2], by: 1))

        #expect(order.move(habits[0], by: -1) == nil)
        #expect(!order.isChanged)
        #expect(order.move(habits[0], by: 1) == "2 of 3")
        #expect(order.move(habits[0], by: 1) == "3 of 3")
        #expect(order.move(habits[0], by: 1) == nil)
        #expect(order.habits.map(\.name) == ["B", "C", "A"])
        #expect(order.move(habits[0], by: -1) == "2 of 3")
        #expect(order.habits.map(\.name) == ["B", "A", "C"])
    }

    @Test func savingWritesTheOrderInOneSave() throws {
        var order = HabitOrder(try makeHabits(in: store, at: [0, 1, 2]))
        order.move(from: [2], to: 1)

        let saves = try store.saveCount { try order.save(context: store.context) }

        #expect(saves == 1)
        let saved = try Habit.getAll(context: store.context)
        #expect(saved.map(\.name) == ["A", "C", "B"])
        #expect(saved.map(\.order) == [0, 1, 2])
    }

    /// Deleted habits leave gaps, and an old store has ties.
    @Test func savingClosesGapsAndTies() throws {
        let order = HabitOrder(try makeHabits(in: store, at: [0, 4, 4, 9]))
        try order.save(context: store.context)
        #expect(try Habit.getAll(context: store.context).map(\.name) == ["A", "B", "C", "D"])
        #expect(try Habit.getAll(context: store.context).map(\.order) == [0, 1, 2, 3])
    }

    @Test func aFailedSaveKeepsTheChosenOrderAndChangesNothing() throws {
        let habits = try makeHabits(in: store, at: [0, 1, 2])
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        var order = HabitOrder(habits)
        order.move(from: [2], to: 0)
        // A new check-in whose habit is deleted in the same save, which fails it.
        store.makeCheckIn(for: doomed, on: Calendar.newYork.day(2026, 3, 10), type: .success, value: nil)
        store.context.delete(doomed)

        #expect(throws: (any Error).self) { try order.save(context: store.context) }

        #expect(order.habits.map(\.name) == ["C", "A", "B"])
        #expect(order.isChanged)
        #expect(!store.context.hasChanges)
        #expect(habits.map(\.order) == [0, 1, 2])
    }
}
