import SwiftUI

/// The grid's sizes and its day's options' at a text size, as drawn in the theme guidelines at the default, the
/// largest standard, and the largest accessibility size, and in proportion between them. No single text style grows the
/// way the drawn cells do, so each size follows the body text's point size from one drawn size to the next. Current Focus
/// and a month on habit details draw the same marks at sizes of their own.
struct GridMetrics: Hashable {
    /// A day's column, and a cell, wide by high. Never under 44 either way, the least a finger needs.
    private(set) var cellWidth: CGFloat
    private(set) var cellHeight: CGFloat
    /// The box a past day's mark is drawn in.
    private(set) var mark: CGFloat
    /// Today's ring, and the disc under today's mark.
    private(set) var disc: CGFloat
    /// How thick the ring's line is.
    private(set) var ringLine: CGFloat
    /// Whether the ring says what a tap does. Not in a month, where its letters would be too small to read.
    private(set) var ringSpeaks = true
    /// A mood's face, in a cell and on a tile.
    private(set) var face: CGFloat
    private(set) var dot: CGFloat
    /// How far out the sparks around a check-in just made end, 1 on the grid, and how large they are next to the ring.
    private(set) var sparkSpread: CGFloat = 1
    private var sparkShare: CGFloat = 1
    /// A habit's line at its least, and the same with more than eight habits.
    private let line: CGFloat
    private let closerLine: CGFloat
    /// A tile's least height in the day's options. At the accessibility sizes a tile is a row.
    let tile: CGFloat
    /// A row's least height, such as Day Off's under a grade or mood habit's values.
    let row: CGFloat

    private struct Drawn {
        let cellWidth, cellHeight, line, closerLine, mark, disc, face, dot, tile, row: CGFloat
    }

    /// At the default, the largest standard, and the largest accessibility text size.
    private static let drawn = [
        Drawn(
            cellWidth: 50, cellHeight: 44, line: 44, closerLine: 34, mark: 21, disc: 32, face: 28, dot: 5,
            tile: 86, row: 52),
        Drawn(
            cellWidth: 67, cellHeight: 54, line: 54, closerLine: 44, mark: 27, disc: 41, face: 36, dot: 6,
            tile: 104, row: 64),
        // A line's two lines of text are taller than either here.
        Drawn(
            cellWidth: 134, cellHeight: 88, line: 54, closerLine: 44, mark: 54, disc: 72, face: 72, dot: 10,
            tile: 88, row: 88),
    ]

    /// What's drawn at the default, the largest standard, and the largest accessibility text size, at any text size: in
    /// proportion to the body text from one drawn size to the next, in whole points. Below the default, the first two
    /// set the slope. Every size in the app that's drawn at the three goes through it.
    static func size(
        _ size: DynamicTypeSize, drawn standard: CGFloat, _ largestStandard: CGFloat, _ largest: CGFloat
    ) -> CGFloat {
        let body = bodySize(size)
        let bodies = (
            standard: bodySize(.large), largestStandard: bodySize(.xxxLarge), largest: bodySize(.accessibility5)
        )
        let isStandard = body <= bodies.largestStandard
        let (from, to) = isStandard ? (standard, largestStandard) : (largestStandard, largest)
        let share =
            isStandard
            ? (body - bodies.standard) / (bodies.largestStandard - bodies.standard)
            : (body - bodies.largestStandard) / (bodies.largest - bodies.largestStandard)
        return (from + share * (to - from)).rounded()
    }

    init(_ size: DynamicTypeSize) {
        func scaled(_ value: KeyPath<Drawn, CGFloat>) -> CGFloat {
            Self.size(
                size, drawn: Self.drawn[0][keyPath: value], Self.drawn[1][keyPath: value], Self.drawn[2][keyPath: value]
            )
        }
        cellWidth = max(44, scaled(\.cellWidth))
        cellHeight = max(44, scaled(\.cellHeight))
        mark = scaled(\.mark)
        disc = scaled(\.disc)
        ringLine = disc / 10
        face = scaled(\.face)
        line = max(44, scaled(\.line))
        closerLine = scaled(\.closerLine)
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
        metrics.ringLine = metrics.disc / 10
        metrics.face = (face * 0.85).rounded()
        metrics.ringSpeaks = false
        return metrics.onCard
    }

    /// The same marks on a habit's page, whose cards leave less room for the sparks than the grid does.
    var onCard: GridMetrics {
        var metrics = self
        metrics.sparkSpread = CheckInSparks.cardSpread
        return metrics
    }

    /// The same in the strip of recent days, which ends with its cells: the sparks are small enough that the card's foot
    /// doesn't cut them.
    var inRecentDays: GridMetrics {
        var metrics = onCard
        let below = CheckInSparks.depth(spread: metrics.sparkSpread) * metrics.sparkScale
        metrics.sparkShare = min(1, metrics.cellHeight / 2 / below)
        return metrics
    }

    /// The marks' sizes beside a line of words, where a mood's face is a little smaller than in a cell: 24 at the default
    /// text size.
    var besideWords: GridMetrics {
        var metrics = self
        metrics.face = (face * 24 / 28).rounded()
        return metrics
    }

    /// The marks' sizes on Current Focus, where today's ring is larger, 38 at the default text size, with a line of 3. The
    /// box its stars are drawn in grows with it. The sparks are as large as on the grid, and farther out.
    var onCurrentFocus: GridMetrics {
        let share: CGFloat = 38 / 32
        var metrics = self
        metrics.disc = (disc * share).rounded()
        metrics.ringLine = metrics.disc * 3 / 38
        metrics.cellWidth = cellWidth * share
        metrics.cellHeight = cellHeight * share
        metrics.sparkSpread = 1.2
        metrics.sparkShare = 1 / share
        return metrics
    }

    /// The marks' sizes in a row on a toast, where today's disc is 26 at the default text size. A ring there says nothing,
    /// since a tap on it does nothing.
    var onToast: GridMetrics {
        let share: CGFloat = 26 / 32
        var metrics = self
        metrics.disc = (disc * share).rounded()
        metrics.ringLine = metrics.disc / 10
        metrics.mark = (mark * share).rounded()
        metrics.face = (face * share).rounded()
        metrics.cellWidth = (cellWidth * share).rounded()
        metrics.ringSpeaks = false
        return metrics
    }

    /// How much larger the sparks are than drawn at the default text size: they grow with the ring.
    var sparkScale: CGFloat { disc / 32 * sparkShare }

    /// The sizes for a grid this wide. Where whole columns nearly fill it, as eight do on a phone 402 wide, they take
    /// what's left, at most a point each, so the first day in view starts at the side: a strip of the day before, too thin
    /// to read as a day, would show there.
    func filling(_ width: CGFloat) -> GridMetrics {
        let columns = (width / cellWidth).rounded(.down)
        let left = width - columns * cellWidth
        guard columns > 0, left <= columns else { return self }
        var metrics = self
        metrics.cellWidth = width / columns
        return metrics
    }

    // MARK: - How close the rows are

    /// The most habits the grid shows with room to spare. With more, each habit's line is shorter, so one more shows; its
    /// cells keep their height.
    static let mostRoomyHabits = 8

    static func isCloser(habitCount: Int) -> Bool { habitCount > mostRoomyHabits }

    /// A habit's line at its least. It grows with a name that takes two lines.
    func lineHeight(isCloser: Bool) -> CGFloat { isCloser ? closerLine : line }

    /// What's left of a cell at the side of today's disc, a point past it, where the count of a day done several times is.
    var roomBesideDisc: CGFloat { max((cellWidth - disc) / 2 - 1, 0) }

    /// The words in today's ring, a third of its width.
    var ringText: CGFloat { (disc / 3).rounded() }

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
