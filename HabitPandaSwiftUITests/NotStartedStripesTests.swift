import CoreGraphics
import Testing

@testable import HabitPandaSwiftUI

/// The stripes before a habit's first check-in are one pattern across a strip of days, so each cell's part meets its
/// neighbors' and they read as one block.
@Suite struct NotStartedStripesTests {
    let width: CGFloat = 50
    let height: CGFloat = 44

    /// Where the stripes cross a cell's edge, from the top: its right edge, at x = width, or its left, at x = 0.
    func crossings(column: Int, row: Int = 0, atRight: Bool) -> [CGFloat] {
        let phase = CGFloat(column) * width + CGFloat(row) * height
        let x: CGFloat = atRight ? width : 0
        return NotStartedStripes.sums(across: width + height, phase: phase)
            .map { $0 - x }
            .filter { $0 >= 0 && $0 <= height }
    }

    func same(_ a: [CGFloat], _ b: [CGFloat]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 0.001 }
    }

    @Test func aStripeCarriesOnIntoTheNextDay() {
        for column in [0, 1, 7, 29] {
            let right = crossings(column: column, atRight: true)
            #expect(!right.isEmpty)
            #expect(same(right, crossings(column: column + 1, atRight: false)), "after column \(column)")
        }
    }

    /// In a month, the weeks are rows, and a stripe leaving a day's bottom edge enters the top of the day under it.
    @Test func aStripeCarriesOnIntoTheWeekBelow() {
        let phase = { (row: Int) in CGFloat(3) * width + CGFloat(row) * height }
        let bottom = NotStartedStripes.sums(across: width + height, phase: phase(1))
            .map { $0 - height }
            .filter { $0 >= 0 && $0 <= width }
        let top = NotStartedStripes.sums(across: width + height, phase: phase(2))
            .filter { $0 >= 0 && $0 <= width }
        #expect(!bottom.isEmpty)
        #expect(same(bottom, top))
    }

    /// 8 points apart, measured across them, which is farther apart along an edge, and they rise to the right.
    @Test func theStripesAreEightPointsApart() {
        let sums = NotStartedStripes.sums(across: width + height, phase: 0)
        for (a, b) in zip(sums, sums.dropFirst()) {
            #expect(abs((b - a) / 2.squareRoot() - NotStartedStripes.spacing) < 0.001)
        }
        // Every stripe that shows in the cell is there, the edge of one whose middle is just outside included.
        #expect(sums.first! <= NotStartedStripes.width / 2 * 2.squareRoot())
        #expect(sums.last! >= width + height - 8 * 2.squareRoot())
    }
}
