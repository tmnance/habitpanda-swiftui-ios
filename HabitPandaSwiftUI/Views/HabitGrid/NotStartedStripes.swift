import SwiftUI

/// The stripes on a day before a habit's first check-in, which say it hadn't started, where a blank day would read as
/// a missed one. They rise to the right, 3.5 points wide every 8, and line up from cell to cell as one pattern: each
/// cell draws its part of a pattern laid over the whole strip, from its place in the strip.
nonisolated struct NotStartedStripes: Shape {
    /// The cell's place in its strip, in whole cells: its column from the left, and its row from the top, for a strip
    /// that has rows, such as a month's weeks. The cells of a strip are the same size.
    let column: Int
    var row: Int = 0

    static let width: CGFloat = 3.5
    /// From one stripe to the next, measured across them.
    static let spacing: CGFloat = 8

    func path(in rect: CGRect) -> Path {
        let phase = CGFloat(column) * rect.width + CGFloat(row) * rect.height
        // A stripe is a line on which x + y is the same, so it rises to the right. It runs past the cell's corners and is
        // cut to the cell.
        let overrun = Self.width
        var lines = Path()
        for sum in Self.sums(across: rect.width + rect.height, phase: phase) {
            lines.move(to: CGPoint(x: rect.minX + sum + overrun, y: rect.minY - overrun))
            lines.addLine(to: CGPoint(x: rect.minX + sum - rect.height - overrun, y: rect.maxY + overrun))
        }
        return lines.strokedPath(StrokeStyle(lineWidth: Self.width)).intersection(Path(rect))
    }

    /// The middle of each stripe that crosses a cell, as x + y from its top left corner, for a cell whose top left
    /// corner is `phase` along x + y from the strip's. `extent` is the cell's width plus its height.
    static func sums(across extent: CGFloat, phase: CGFloat) -> [CGFloat] {
        // Along x + y, stripes `spacing` apart across them are farther apart by the square root of 2.
        let period = spacing * 2.squareRoot()
        // Half a stripe's width, along x + y: a stripe whose middle is just off the cell still shows its edge.
        let margin = width / 2 * 2.squareRoot()
        let first = ((phase - margin) / period).rounded(.up)
        let last = ((phase + extent + margin) / period).rounded(.down)
        guard first <= last else { return [] }
        return stride(from: first, through: last, by: 1).map { $0 * period - phase }
    }
}
