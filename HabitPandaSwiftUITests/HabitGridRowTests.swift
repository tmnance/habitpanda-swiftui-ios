import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// A habit's row on the grid, laid out by SwiftUI and measured.
@Suite struct HabitGridRowTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// Thirty days, as the grid shows.
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 3, 1), through: Calendar.newYork.day(2026, 3, 30), calendar: .newYork)
    let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})
    let metrics = GridMetrics(.large)

    /// The row's width at its own size, with the owner's screen width for its line.
    func width(of habit: Habit) throws -> CGFloat {
        try store.save()
        grid.load(habits: [habit], days: days, context: store.context)
        let row = HabitGridRow(
            habit: habit, row: grid.report.row(for: habit), days: days, openDayOffset: nil, metrics: metrics,
            isCloser: false, visibleWidth: 402, effect: nil, grid: grid
        )
        .environment(Router())
        .modelContext(store.context)
        let unbounded = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        return UIHostingController(rootView: row).sizeThatFits(in: unbounded).width
    }

    /// Every day takes its column, so a row's days sit under the header's dates. A day before the habit's first
    /// check-in shows nothing, and once took no room either.
    @Test func everyDayTakesItsColumn() throws {
        let started = store.makeHabit(name: "Started this week")
        store.makeCheckIn(for: started, on: calendar.day(2026, 3, 26), type: .success, value: nil)
        let notStarted = store.makeHabit(name: "No check-ins yet")

        let thirtyColumns = CGFloat(days.count) * metrics.cellWidth
        #expect(try width(of: started) == thirtyColumns)
        #expect(try width(of: notStarted) == thirtyColumns)
    }
}
