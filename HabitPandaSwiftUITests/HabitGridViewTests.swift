import SwiftData
import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The All Habits grid as it's drawn.
@Suite struct HabitGridViewTests {
    let store = TestStore()

    /// The columns' fills end with the last habit. With fewer habits than fill the screen, the space under them is the
    /// grid's own color, not the columns carried on to the bottom.
    @Test func theColumnsEndWithTheLastHabit() throws {
        _ = store.makeHabit()
        try store.save()
        let picture = try Picture(
            of: HabitListCheckInGridView(
                startDate: Calendar.newYork.day(2026, 3, 1), endDate: Calendar.newYork.day(2026, 3, 30)
            )
            .modelContext(store.context)
            .environment(Router()),
            width: 402, height: 500)
        // Well under the one habit: the dates and its row take about 150 points.
        let y = 450 * picture.scale
        let filled = (0..<picture.width).filter { !picture.shows(.grid, x: $0, y: y) }
        #expect(filled.isEmpty, "\(filled.count) pixels of the columns under the last habit")
    }
}
