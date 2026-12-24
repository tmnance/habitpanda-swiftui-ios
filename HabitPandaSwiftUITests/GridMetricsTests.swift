import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The grid's sizes at each text size: as drawn at the three sizes the guidelines draw, and touchable at all of them.
@Suite struct GridMetricsTests {
    /// The owner's screen, in points.
    let screenWidth: CGFloat = 402

    /// A cell wide and high, the mark's box, today's disc, a mood's face, and the dot.
    func sizes(_ size: DynamicTypeSize) -> [CGFloat] {
        let metrics = GridMetrics(size)
        return [metrics.cellWidth, metrics.cellHeight, metrics.mark, metrics.disc, metrics.face, metrics.dot]
    }

    @Test func theDrawnSizesAreKept() {
        #expect(sizes(.large) == [50, 44, 21, 32, 28, 5])
        #expect(sizes(.xxxLarge) == [67, 54, 27, 41, 36, 6])
        #expect(sizes(.accessibility5) == [134, 88, 54, 72, 72, 10])
        #expect(GridMetrics(.large).ringLine == 3.2)
        #expect(GridMetrics(.large).ringText == 11)
    }

    /// Up to eight habits a line is as high as a cell. From the ninth on every line is lower, and the cells aren't.
    @Test func theRowsAreCloserPastEightHabits() {
        #expect((0...8).allSatisfy { !GridMetrics.isCloser(habitCount: $0) })
        #expect([9, 10, 25].allSatisfy { GridMetrics.isCloser(habitCount: $0) })
        let metrics = GridMetrics(.large)
        #expect(metrics.lineHeight(isCloser: false) == 44)
        #expect(metrics.lineHeight(isCloser: true) == 34)
        for size in DynamicTypeSize.allCases {
            let metrics = GridMetrics(size)
            #expect(metrics.lineHeight(isCloser: true) < metrics.lineHeight(isCloser: false), "\(size)")
        }
    }

    /// Current Focus's ring is 38 across with a line of 3. A month's marks are smaller, and its rings say nothing. Beside a
    /// line of words, only a mood's face is smaller.
    @Test func theMarksOfTheOtherScreens() {
        let focus = GridMetrics(.large).onCurrentFocus
        #expect(focus.disc == 38)
        #expect(focus.ringLine == 3)
        #expect(focus.ringSpeaks)
        let month = GridMetrics(.large).inMonth
        #expect([month.disc, month.face, month.mark] == [27, 24, 18])
        #expect(!month.ringSpeaks)
        let beside = GridMetrics(.large).besideWords
        #expect([beside.disc, beside.face, beside.mark] == [32, 24, 21])
    }

    /// The sparks are as drawn on the grid, closer in on a card, and on Current Focus as large as the grid's and farther
    /// out. They grow with the text as the ring does.
    @Test func theSparksOnEachScreen() {
        let grid = GridMetrics(.large)
        #expect(grid.sparkSpread == 1 && grid.sparkScale == 1)
        #expect(grid.onCard.sparkSpread == 0.72 && grid.onCard.sparkScale == 1)
        #expect(grid.inMonth.sparkSpread == 0.72 && grid.inMonth.sparkScale < 1)
        let focus = grid.onCurrentFocus
        #expect(focus.sparkSpread == 1.2 && abs(focus.sparkScale - 1) < 0.001)
        #expect(GridMetrics(.xxxLarge).sparkScale == CGFloat(41) / 32)
    }

    /// The strip of recent days ends with its cells, so its card's foot would cut sparks that go below them.
    @Test(arguments: DynamicTypeSize.allCases) func theSparksFitInARecentDay(size: DynamicTypeSize) {
        let metrics = GridMetrics(size).inRecentDays
        #expect(CheckInSparks.depth(spread: 1) == 35)
        let below = CheckInSparks.depth(spread: metrics.sparkSpread) * metrics.sparkScale
        #expect(below <= metrics.cellHeight / 2 + 0.001, "\(below) in half of \(metrics.cellHeight)")
        #expect(metrics.sparkScale > 0.7 * GridMetrics(size).onCard.sparkScale, "and they still show")
    }

    /// A tile in the day's options, and a row there. At the accessibility sizes a tile is a row, so it's lower than at
    /// the largest standard size.
    @Test func theDayOptionsKeepTheirDrawnSizes() {
        func sizes(_ size: DynamicTypeSize) -> [CGFloat] { [GridMetrics(size).tile, GridMetrics(size).row] }
        #expect(sizes(.large) == [86, 52])
        #expect(sizes(.xxxLarge) == [104, 64])
        #expect(sizes(.accessibility5) == [88, 88])
        #expect(DynamicTypeSize.allCases.allSatisfy { GridMetrics($0).row >= 44 })
    }

    @Test func everyCellCanBeTouched() {
        for size in DynamicTypeSize.allCases {
            let metrics = GridMetrics(size)
            #expect(metrics.cellWidth >= 44 && metrics.cellHeight >= 44, "\(size)")
        }
    }

    @Test func everySizeGrowsWithTheText() {
        let all = DynamicTypeSize.allCases.sorted().map(sizes)
        for (smaller, larger) in zip(all, all.dropFirst()) {
            #expect(zip(smaller, larger).allSatisfy { $0 <= $1 }, "\(smaller) to \(larger)")
        }
    }

    /// `docs/UX.md`: from nine habits on, 7 whole rows show above the tab bar on the owner's screen, and 8 once the room
    /// above the grid has folded away. Up to eight habits, 6 do, and then 7.
    @Test func theRowsThatShow() {
        let metrics = GridMetrics(.large)
        // The top bar ends at 116, the dates are 44 high, and the tab bar starts at 792, all on a screen 874 high.
        func rows(_ habits: Int, room: CGFloat) -> Int {
            let row = metrics.lineHeight(isCloser: GridMetrics.isCloser(habitCount: habits)) + metrics.cellHeight + 1
            return Int((792 - 116 - 44 - room) / row)
        }
        #expect(rows(9, room: 32) == 7)
        #expect(rows(9, room: 0) == 8)
        #expect(rows(8, room: 32) == 6)
        #expect(rows(8, room: 0) == 7)
    }

    /// Eight columns of 50 leave 2 points on a phone 402 wide, where a strip of the day before showed at the left. They
    /// take it, so the first day starts at the side. On the other widths part of a day shows, and the columns are as drawn.
    @Test func columnsThatNearlyFillTheGridFillIt() {
        let drawn = GridMetrics(.large)
        #expect(drawn.filling(402).cellWidth == 50.25)
        for width: CGFloat in [375, 390, 393, 420, 440, 466, 669] {
            #expect(drawn.filling(width) == drawn, "\(width)")
        }
        // These already fill it.
        for size in [DynamicTypeSize.xxxLarge, .accessibility5] {
            #expect(GridMetrics(size).filling(402) == GridMetrics(size), "\(size)")
        }
        // Before the grid has a width.
        #expect(drawn.filling(0) == drawn)
        // Nothing else changes, and today's count has its room at the side of the phone on every width.
        #expect(drawn.filling(402).cellHeight == drawn.cellHeight)
        #expect(drawn.roomBesideDisc == 8)
        #expect(drawn.filling(402).roomBesideDisc == 8.125)
    }

    /// `docs/UX.md`: 8 days at the default size, about 6 at the largest standard size, and 3 at the largest
    /// accessibility size.
    @Test func theDaysThatShow() {
        func days(_ size: DynamicTypeSize) -> Int { Int(screenWidth / GridMetrics(size).cellWidth) }
        #expect(days(.large) == 8)
        #expect(days(.xxxLarge) == 6)
        #expect(days(.accessibility5) == 3)
    }
}
