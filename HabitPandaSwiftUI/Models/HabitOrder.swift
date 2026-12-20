import SwiftData
import SwiftUI

/// What Reorder Habits holds: the habits in the order chosen so far. The habits themselves change only in
/// `save(context:)`, so closing the sheet leaves the order as it was.
struct HabitOrder {
    private(set) var habits: [Habit]
    private let original: [PersistentIdentifier]

    /// Starts from the order the grid shows.
    init(_ habits: [Habit]) {
        self.habits = habits
        original = habits.map(\.persistentModelID)
    }

    /// Whether closing the sheet would lose something. A habit moved and put back is no change.
    var isChanged: Bool { habits.map(\.persistentModelID) != original }

    /// A drag by the handles.
    mutating func move(from places: IndexSet, to place: Int) {
        habits.move(fromOffsets: places, toOffset: place)
    }

    func canMove(_ habit: Habit, by step: Int) -> Bool {
        habits.firstIndex(of: habit).map { habits.indices.contains($0 + step) } ?? false
    }

    /// One place up or down, for VoiceOver. Returns where the habit is now, "2 of 10", or nil at an end.
    mutating func move(_ habit: Habit, by step: Int) -> String? {
        guard canMove(habit, by: step), let place = habits.firstIndex(of: habit) else { return nil }
        habits.swapAt(place, place + step)
        return "\(place + step + 1) of \(habits.count)"
    }

    /// Saves the order in one save, changing only the habits whose place did. A save that fails leaves the order
    /// chosen here as it was, to try again.
    func save(context: ModelContext) throws {
        for (place, habit) in habits.enumerated() where habit.order != Int32(place) {
            habit.order = Int32(place)
        }
        try context.saveAction()
    }
}
