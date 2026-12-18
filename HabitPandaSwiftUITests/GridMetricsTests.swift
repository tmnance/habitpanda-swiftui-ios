import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The grid's sizes at each text size: as drawn at the three sizes the guidelines draw, and touchable at all of them.
@Suite struct GridMetricsTests {
    /// The owner's screen, in points.
    let screenWidth: CGFloat = 402

    /// A cell wide and high, the mark's box, today's disc, and the dot.
    func sizes(_ size: DynamicTypeSize) -> [CGFloat] {
        let metrics = GridMetrics(size)
        return [metrics.cellWidth, metrics.cellHeight, metrics.mark, metrics.disc, metrics.dot]
    }

    @Test func theDrawnSizesAreKept() {
        #expect(sizes(.large) == [50, 44, 21, 27, 5])
        #expect(sizes(.xxxLarge) == [67, 54, 27, 35, 6])
        #expect(sizes(.accessibility5) == [134, 88, 54, 68, 10])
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

    /// `docs/UX.md`: 8 days at the default size, about 6 at the largest standard size, and 3 at the largest
    /// accessibility size.
    @Test func theDaysThatShow() {
        func days(_ size: DynamicTypeSize) -> Int { Int(screenWidth / GridMetrics(size).cellWidth) }
        #expect(days(.large) == 8)
        #expect(days(.xxxLarge) == 6)
        #expect(days(.accessibility5) == 3)
    }
}
