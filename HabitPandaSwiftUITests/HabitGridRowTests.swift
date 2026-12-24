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
            isCloser: false, visibleWidth: 402, effect: nil, celebration: nil, grid: grid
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

    // MARK: - The week's badge

    /// Eight whole days, through March 30, which fill the owner's screen but for 2 points.
    var week: [GridDay] {
        GridDay.days(from: calendar.day(2026, 3, 23), through: calendar.day(2026, 3, 30), calendar: calendar)
    }

    /// A habit with a check-in yesterday, just made, and what it sets off: without the sparks, which fly and leave
    /// nothing, so what's drawn is the badge.
    func celebrated(
        _ name: String, after earlier: (Habit) -> Void = { _ in }
    ) throws -> (habit: Habit, celebration: Celebration) {
        let habit = store.makeHabit(name: name)
        earlier(habit)
        let yesterday = calendar.day(2026, 3, 29)
        store.makeCheckIn(for: habit, on: yesterday, type: .success, value: nil)
        try store.save()
        grid.load(habits: [habit], days: week, context: store.context)
        let celebration = Celebration(
            gain: 1, habit: habit.persistentModelID, day: Day(yesterday, calendar: calendar), today: Day(2026, 3, 30),
            hasOwnStars: true)
        return (habit, try #require(celebration))
    }

    func row(of habit: Habit, _ celebration: Celebration?) -> some View {
        HabitGridRow(
            habit: habit, row: grid.report.row(for: habit), days: week, openDayOffset: nil, metrics: metrics,
            isCloser: true, visibleWidth: 400, effect: nil, celebration: celebration, grid: grid
        )
        .environment(Router())
        .modelContext(store.context)
        .fontDesign(.rounded)
        .background(.grid)
    }

    /// The badge is on the habit's line, before its progress. Nothing else in the row changes.
    @Test func theBadgeIsBesideTheName() throws {
        let (habit, celebration) = try celebrated("Read")
        let without = try Picture(of: row(of: habit, nil), width: 400)
        let with = try Picture(of: row(of: habit, celebration), width: 400)
        let badge = try #require(with.difference(from: without))
        // Within the line, right of the middle, and left of "1 of 1" at the end of it.
        #expect(badge.minY >= 0 && badge.maxY <= metrics.lineHeight(isCloser: true))
        #expect(badge.minX > 200 && badge.maxX < 370)
        #expect((60...110).contains(badge.width) && (15...30).contains(badge.height), "\(badge)")
    }

    /// Beside a name too long for it the badge would cover the name's end, so it hangs under the name, over the top of the
    /// days, clear of their marks.
    @Test(arguments: [
        "Meditate for at least ten quiet minutes", "Take the vitamins with a full glass of water at breakfast",
    ])
    func theBadgeIsUnderALongName(name: String) throws {
        let (habit, celebration) = try celebrated(name)
        let without = try Picture(of: row(of: habit, nil), width: 400)
        let with = try Picture(of: row(of: habit, celebration), width: 400)
        let badge = try #require(with.difference(from: without))
        let line = CGFloat(without.height) / CGFloat(without.scale) - metrics.cellHeight - 1
        #expect(badge.minY > line - 12, "under the name")
        // A check is about 12 high, in the middle of its cell.
        #expect(badge.maxY < line + metrics.cellHeight / 2 - 6, "over the marks")
    }

    /// The days under a hanging badge don't show through its words: here one has the stripes of a day before the first
    /// check-in, and the same day of a habit that started earlier has none.
    @Test func theBadgesWordsAreOverTheDays() throws {
        let name = "Meditate for at least ten quiet minutes"
        let (striped, stripedCelebration) = try celebrated(name)
        let stripes = try Picture(of: row(of: striped, nil), width: 400)
        let overStripes = try Picture(of: row(of: striped, stripedCelebration), width: 400)
        let badge = try #require(overStripes.difference(from: stripes))

        let (started, celebration) = try celebrated(name) { habit in
            store.makeCheckIn(for: habit, on: calendar.day(2026, 3, 2), type: .success, value: nil)
        }
        let plain = try Picture(of: row(of: started, nil), width: 400)
        let overPlain = try Picture(of: row(of: started, celebration), width: 400)
        // Inside its edges, which are turned a little.
        let words = badge.insetBy(dx: 8, dy: 5)
        #expect(stripes.difference(from: plain, in: words) != nil, "the stripes are under it")
        #expect(overStripes.difference(from: overPlain, in: words) == nil)
    }

    /// A check-in moves nothing under a finger, whatever the name's length and the text size.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility3]) func theBadgeTakesNoRoom(
        size: DynamicTypeSize
    ) throws {
        for name in ["Read", "Take the vitamins with a full glass of water at breakfast"] {
            let (habit, celebration) = try celebrated(name)
            func height(_ celebration: Celebration?) -> CGFloat {
                let row = row(of: habit, celebration).dynamicTypeSize(size)
                return UIHostingController(rootView: row)
                    .sizeThatFits(in: CGSize(width: 400, height: CGFloat.greatestFiniteMagnitude)).height
            }
            #expect(height(celebration) == height(nil))
        }
    }

    /// The mark whose day was checked in, in the place it was tapped, is the only one the celebration is on.
    @Test func itsOnOneMark() throws {
        let (_, celebration) = try celebrated("Read")
        #expect(week.filter { celebration.on($0.day, in: .main) != nil }.map(\.day) == [Day(2026, 3, 29)])
        #expect(week.allSatisfy { celebration.on($0.day, in: .recentDays) == nil })
    }

    // MARK: - The badge after a row's progress, on Current Focus

    /// 8 after the words, or under them at the end of the room there is, and it takes none either way.
    @Test func theBadgeIsAfterTheWordsOrUnderThem() throws {
        func badge(room: CGFloat) throws -> CGRect {
            func picture(_ badge: Color) throws -> Picture {
                let line = BadgeAfterWords {
                    Color.text.frame(width: 100, height: 20)
                    badge.frame(width: 60, height: 18)
                }
                #expect(
                    UIHostingController(rootView: line).sizeThatFits(in: CGSize(width: room, height: 200)).height == 20)
                return try Picture(
                    of: line.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.page),
                    width: room, height: 60)
            }
            return try #require(try picture(.checkInToast).difference(from: picture(.clear)))
        }
        #expect(try badge(room: 200) == CGRect(x: 108, y: 1, width: 60, height: 18))
        #expect(try badge(room: 168) == CGRect(x: 108, y: 1, width: 60, height: 18))
        #expect(try badge(room: 150) == CGRect(x: 90, y: 20, width: 60, height: 18))
    }
}
