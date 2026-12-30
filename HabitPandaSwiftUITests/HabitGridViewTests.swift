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
                startDate: Calendar.newYork.day(2026, 3, 1), endDate: Calendar.newYork.day(2026, 3, 30),
                calendar: .newYork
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
                startDate: Calendar.newYork.day(2026, 3, 1), endDate: Calendar.newYork.day(2026, 3, 30),
                calendar: .newYork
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
    /// quarter of a point wider than drawn, it once stayed one, 47 points short with fifteen habits. With habits set aside,
    /// it ends at the line that says how many.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5], [0, 2]) func theScrollEndsAtTheLastHabit(
        size: DynamicTypeSize, setAside: Int
    ) async throws {
        for index in 0..<15 {
            // The last name takes two lines, or more.
            store.makeHabit(name: index < 14 ? "Habit \(index)" : "No phone or television for a whole hour before bed")
                .order = Int32(index)
        }
        for index in 0..<setAside {
            store.makeHabit(name: "Away \(index)").setAsideDayRaw = "2026-03-10"
        }
        try store.save()
        let start = Calendar.newYork.day(2026, 3, 1)
        let end = Calendar.newYork.day(2026, 3, 30)
        let window = try showGrid(from: start, through: end, at: size)
        defer { window.isHidden = true }
        // It scrolls itself to today as it opens.
        try await Task.sleep(for: .milliseconds(300))
        // As swipes do, on and on, until a swipe goes no further. The grid lays out what's come into view a moment later.
        let scroll = try #require(Self.scrollView(in: window))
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
        let habits = try Habit.onGrid(context: store.context)
        #expect(habits.count == 15)
        let grid = HabitGridModel(refreshReminders: {})
        grid.load(habits: habits, days: days, context: store.context)
        let line = SetAsideLine(count: setAside, visibleWidth: window.bounds.width, gridWidth: 2000)
        let foot = setAside > 0 ? height(of: line, at: size) : 0
        let whole = habits.reduce(32 + height(of: HabitGridHeader(days: days, metrics: metrics), at: size) + foot) {
            $0
                + height(
                    of: HabitGridRow(
                        habit: $1, row: grid.report.row(for: $1), days: days, openDayOffset: nil, metrics: metrics,
                        isCloser: true, visibleWidth: window.bounds.width, effect: nil, celebration: nil, grid: grid),
                    at: size)
        }
        #expect(abs(scroll.contentSize.height - whole) <= 1, "\(scroll.contentSize.height), not \(whole)")
    }

    /// The grid stops at its edges, on all four sides, whether its habits are more than fill the screen or fewer. It
    /// still does after habits come and go, and once it's back on screen, as after another tab.
    @Test(arguments: [(5, 15), (15, 5)]) func theScrollStopsAtTheEdges(count: Int, later: Int) async throws {
        var habits = (0..<count).map { store.makeHabit(name: "Habit \($0)") }
        try store.save()
        let window = try showGrid(
            from: Calendar.newYork.day(2026, 3, 1), through: Calendar.newYork.day(2026, 3, 30), at: .large)
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(300))
        func expectStops(_ moment: Comment) throws {
            let scroll = try #require(Self.scrollView(in: window))
            // The grid's own scroll view, which is far wider than the screen.
            #expect(scroll.contentSize.width > window.bounds.width * 2, moment)
            #expect(!scroll.bouncesHorizontally, moment)
            #expect(!scroll.bouncesVertically, moment)
        }
        try expectStops("as it opens")

        while habits.count < later { habits.append(store.makeHabit(name: "Habit \(habits.count)")) }
        while habits.count > later { store.context.delete(habits.removeLast()) }
        try store.save()
        try await Task.sleep(for: .milliseconds(300))
        try expectStops("with \(later) habits")

        let host = window.rootViewController
        window.rootViewController = UIViewController()
        try await Task.sleep(for: .milliseconds(100))
        window.rootViewController = host
        try await Task.sleep(for: .milliseconds(300))
        try expectStops("back on screen")
    }

    /// A tap on All Habits while the grid shows brings back today and the first habit, from wherever it was.
    @Test func aTapOnItsTabTakesTheGridToItsStart() async throws {
        for index in 0..<15 { store.makeHabit(name: "Habit \(index)").order = Int32(index) }
        try store.save()
        let router = Router()
        let window = try showGrid(
            from: Calendar.newYork.day(2026, 3, 1), through: Calendar.newYork.day(2026, 3, 30), at: .large,
            router: router)
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(300))
        let scroll = try #require(Self.scrollView(in: window))
        let start = scroll.contentOffset
        #expect(start.x > window.bounds.width)
        scroll.contentOffset = CGPoint(x: 100, y: start.y + 200)
        try await Task.sleep(for: .milliseconds(100))
        #expect(scroll.contentOffset != start)

        router.tabTapped(.allHabits)
        try await Task.sleep(for: .milliseconds(1000))
        #expect(abs(scroll.contentOffset.x - start.x) < 1)
        #expect(abs(scroll.contentOffset.y - start.y) < 1)
    }

    /// The grid in a window of its own, as large as the screen. Hide the window when done.
    private func showGrid(from start: Date, through end: Date, at size: DynamicTypeSize, router: Router = Router())
        throws -> UIWindow
    {
        let host = UIHostingController(
            rootView: HabitListCheckInGridView(startDate: start, endDate: end, calendar: .newYork)
                .modelContext(store.context)
                .environment(router)
                .dynamicTypeSize(size))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        return window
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
