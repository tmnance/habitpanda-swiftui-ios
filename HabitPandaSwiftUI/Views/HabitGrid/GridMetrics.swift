import SwiftUI

/// The grid's sizes and its day's options' at a text size, as drawn in the theme guidelines at the default, the
/// largest standard, and the largest accessibility size, and in proportion between them. No single text style grows the
/// way the drawn cells do, so each size follows the body text's point size from one drawn size to the next.
struct GridMetrics: Hashable {
    /// A day's column, and a cell, wide by high. Never under 44 either way, the least a finger needs.
    private(set) var cellWidth: CGFloat
    private(set) var cellHeight: CGFloat
    /// The box a past day's mark is drawn in.
    private(set) var mark: CGFloat
    /// Today's ring, and the disc under today's mark.
    private(set) var disc: CGFloat
    private(set) var dot: CGFloat
    /// A tile's least height in the day's options. At the accessibility sizes a tile is a row.
    let tile: CGFloat
    /// A row's least height, such as Day Off's under a grade or mood habit's values.
    let row: CGFloat

    /// The body text's size and the grid's, as drawn.
    private struct Drawn {
        let body, cellWidth, cellHeight, mark, disc, dot, tile, row: CGFloat
    }

    private static let drawn = [
        Drawn(body: 17, cellWidth: 50, cellHeight: 44, mark: 21, disc: 27, dot: 5, tile: 86, row: 52),
        Drawn(body: 23, cellWidth: 67, cellHeight: 54, mark: 27, disc: 35, dot: 6, tile: 104, row: 64),
        Drawn(body: 53, cellWidth: 134, cellHeight: 88, mark: 54, disc: 68, dot: 10, tile: 88, row: 88),
    ]

    init(_ size: DynamicTypeSize) {
        let body = Self.bodySize(size)
        // Below the default, the first two drawn sizes set the slope.
        let pair = body <= Self.drawn[1].body ? (Self.drawn[0], Self.drawn[1]) : (Self.drawn[1], Self.drawn[2])
        let share = (body - pair.0.body) / (pair.1.body - pair.0.body)
        func scaled(_ value: KeyPath<Drawn, CGFloat>) -> CGFloat {
            (pair.0[keyPath: value] + share * (pair.1[keyPath: value] - pair.0[keyPath: value])).rounded()
        }
        cellWidth = max(44, scaled(\.cellWidth))
        cellHeight = max(44, scaled(\.cellHeight))
        mark = scaled(\.mark)
        disc = scaled(\.disc)
        dot = scaled(\.dot)
        tile = scaled(\.tile)
        row = scaled(\.row)
    }

    /// The marks' sizes in a month on habit details, whose cells hold a number over the mark: a little smaller, and
    /// with a priority's stars inside a column a seventh of the card wide.
    var inMonth: GridMetrics {
        var metrics = self
        metrics.cellWidth = min(cellWidth * 0.85, 44)
        metrics.cellHeight = cellHeight * 0.85
        metrics.mark = (mark * 0.85).rounded()
        metrics.disc = (disc * 0.85).rounded()
        return metrics
    }

    /// The body text's point size at each text size, the iPhone's own.
    static func bodySize(_ size: DynamicTypeSize) -> CGFloat {
        switch size {
        case .xSmall: 14
        case .small: 15
        case .medium: 16
        case .large: 17
        case .xLarge: 19
        case .xxLarge: 21
        case .xxxLarge: 23
        case .accessibility1: 28
        case .accessibility2: 33
        case .accessibility3: 40
        case .accessibility4: 47
        case .accessibility5: 53
        @unknown default: 17
        }
    }
}
