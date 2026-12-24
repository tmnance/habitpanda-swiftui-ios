import SwiftData
import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The All Habits grid as it's drawn.
@Suite struct HabitGridViewTests {
    let store = TestStore()

    /// The grid ends with the last habit, and its columns with it. With fewer habits than fill the screen, the sky shows
    /// under them, not the grid carried on to the bottom.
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
        // Well under the one habit: the room above the grid, the dates, and its row take about 180 points.
        let y = 450 * picture.scale
        let columns: [ColorResource] = [.grid, .weekend, .todayColumn]
        let filled = (0..<picture.width).filter { x in columns.contains { picture.shows($0, x: x, y: y) } }
        #expect(filled.isEmpty, "\(filled.count) pixels of the grid under the last habit")
        // And the grid is where it should be, across the screen, so the count above isn't of nothing.
        let row = 160 * picture.scale
        #expect((0..<picture.width).contains { picture.shows(.weekend, x: $0, y: row) })
    }

    /// On a phone 402 wide, eight whole days fill the grid, with no strip of the day before them at the left side. Here
    /// they're Monday to Monday, so that day would be a Sunday, with the weekend's fill.
    @Test func noStripOfAnotherDayShowsAtTheSide() throws {
        _ = store.makeHabit()
        try store.save()
        let picture = try Picture(
            of: HabitListCheckInGridView(
                startDate: Calendar.newYork.day(2026, 3, 1), endDate: Calendar.newYork.day(2026, 3, 30)
            )
            .modelContext(store.context)
            .environment(Router()),
            width: 402, height: 500)
        // Just over the dates, whose columns have the days' fills: Saturday's and Sunday's are the sixth and seventh.
        let y = 35 * picture.scale
        let weekend = (0..<picture.width).filter { picture.shows(.weekend, x: $0, y: y) }.map { $0 / picture.scale }
        #expect(weekend.first == 251)
        #expect(weekend.last == 351)
    }
}
