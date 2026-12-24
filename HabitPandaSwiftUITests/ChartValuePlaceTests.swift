import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// Where the last day's value is on the Last 7 Days chart, next to the target's dashed line.
@Suite struct ChartValuePlaceTests {
    /// Wherever the line is, it doesn't go through the value, which stays 4 over its dot when the line is clear of it.
    /// The value's height and the dot's size are those at the default text size and at the largest.
    @Test(arguments: [(15, 11), (51, 22)] as [(CGFloat, CGFloat)]) func theTargetsLineDoesntCrossTheValue(
        value: CGFloat, dot: CGFloat
    ) {
        for line in stride(from: CGFloat(-60), through: 120, by: 0.5) {
            let spacing = ChartValuePlace.overDot(targetIsOver: line, valueHeight: value, dotSize: dot)
            let foot = dot / 2 + spacing
            #expect(line <= foot - 2 || line >= foot + value + 2, "\(line)")
            #expect(spacing >= 4 && foot <= dot / 2 + 4 + value + 4, "\(line)")
        }
    }

    @Test func itsFourOverTheDotAwayFromTheLine() {
        // On the target, over it, and well under it.
        for line: CGFloat in [0, -30, 60] {
            #expect(ChartValuePlace.overDot(targetIsOver: line, valueHeight: 15, dotSize: 11) == 4)
        }
        // 75 of 90 minutes, on a plot 110 high with 99 at its top: the line is 17 over the dot's middle.
        #expect(ChartValuePlace.overDot(targetIsOver: 17, valueHeight: 15, dotSize: 11) == 13.5)
    }
}
