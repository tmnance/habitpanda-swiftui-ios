import SwiftData
import SwiftUI
import Testing
import UIKit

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

    /// The grid's scroll ends right at the last habit's foot, so its days come clear of the tab bar. The grid is a lazy
    /// stack: until it has laid out every habit, its height is a guess, and at the default text size, whose columns are a
    /// quarter of a point wider than drawn, it once stayed one, 47 points short with fifteen habits.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5]) func theScrollEndsAtTheLastHabit(
        size: DynamicTypeSize
    ) async throws {
        for index in 0..<15 {
            // The last name takes two lines, or more.
            store.makeHabit(name: index < 14 ? "Habit \(index)" : "No phone or television for a whole hour before bed")
                .order = Int32(index)
        }
        try store.save()
        let start = Calendar.newYork.day(2026, 3, 1)
        let end = Calendar.newYork.day(2026, 3, 30)
        let host = UIHostingController(
            rootView: HabitListCheckInGridView(startDate: start, endDate: end)
                .modelContext(store.context)
                .environment(Router())
                .dynamicTypeSize(size))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        // It scrolls itself to today as it opens.
        try await Task.sleep(for: .milliseconds(300))
        // As swipes do, on and on, until a swipe goes no further. The grid lays out what's come into view a moment later.
        let scroll = try #require(Self.scrollView(in: host.view))
        var last = -CGFloat.infinity
        while scroll.contentOffset.y > last {
            last = scroll.contentOffset.y
            let farthest = scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height
            scroll.contentOffset.y = min(last + 300, farthest)
            try await Task.sleep(for: .milliseconds(50))
        }

        // The room above the grid, the dates, and every habit.
        let metrics = GridMetrics(size).filling(window.bounds.width)
        let days = GridDay.days(from: start, through: end, calendar: .newYork)
        let habits = try Habit.getAll(context: store.context)
        let grid = HabitGridModel(refreshReminders: {})
        grid.load(habits: habits, days: days, context: store.context)
        let whole = habits.reduce(32 + height(of: HabitGridHeader(days: days, metrics: metrics), at: size)) {
            $0
                + height(
                    of: HabitGridRow(
                        habit: $1, row: grid.report.row(for: $1), days: days, openDayOffset: nil, metrics: metrics,
                        isCloser: true, visibleWidth: window.bounds.width, effect: nil, celebration: nil, grid: grid),
                    at: size)
        }
        #expect(abs(scroll.contentSize.height - whole) <= 1, "\(scroll.contentSize.height), not \(whole)")
    }

    private func height(of view: some View, at size: DynamicTypeSize) -> CGFloat {
        let unbounded = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        let view = view.modelContext(store.context).environment(Router()).dynamicTypeSize(size)
        return UIHostingController(rootView: view).sizeThatFits(in: unbounded).height
    }

    private static func scrollView(in view: UIView) -> UIScrollView? {
        view as? UIScrollView ?? view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }
}
