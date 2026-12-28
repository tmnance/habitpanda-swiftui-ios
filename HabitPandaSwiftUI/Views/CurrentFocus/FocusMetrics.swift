import SwiftUI

/// Current Focus's sizes at a text size, as drawn in the theme guidelines, but for its marks', which are
/// `GridMetrics.onCurrentFocus`. A row's height grows from one drawn size to the next as the grid's sizes do, and the
/// stops with the body text, but no more than twice, so three of them stay in one row.
struct FocusMetrics: Hashable {
    /// Under the words of what's next, down to the panda's feet, so that they stay clear of the tips of the trees on the
    /// hills. More words go up from there.
    static let roomUnderNext: CGFloat = 64
    /// From the panda's feet to Finish Up.
    static let roomUnderPanda: CGFloat = 4
    /// From Finish Up to the tab bar's room.
    static let roomUnderFinishUp: CGFloat = 10

    /// A row's least height, and at the accessibility sizes the height of its first line, which has the picture and the
    /// ring over the name.
    let row: CGFloat
    /// How many times as large as drawn a stop's disc and sign are.
    let stopScale: CGFloat

    init(_ size: DynamicTypeSize) {
        row = GridMetrics.size(size, drawn: 64, 78, 102)
        stopScale = min(GridMetrics.bodySize(size) / GridMetrics.bodySize(.large), 2)
    }
}

/// How high Current Focus's page is, and how far above its foot the list's card ends.
nonisolated struct FocusRoom: Equatable {
    /// The page's coordinate space.
    static let space = "focusPage"

    var page: CGFloat = 0
    var underList: CGFloat = 0

    /// How far above Finish Up the card ends, with the page scrolled this far: less than 0 when it goes on under it.
    func overFinishUp(visibleHeight: CGFloat, scrolled: CGFloat) -> CGFloat {
        underList - max(page - visibleHeight - scrolled, 0)
    }
}

/// Where the stops stand on a line as wide as the screen, and the room each one's name has under it. The outer ones are
/// at the same place on every phone, 62 from the sides, whichever one the walk is at.
nonisolated struct StopPlaces: Equatable {
    /// Each stop's middle, from the leading side.
    let middles: [CGFloat]
    /// How far across each one's name may reach. They don't overlap.
    let rooms: [ClosedRange<CGFloat>]
    /// The line from each stop to the next, clear of both.
    let lines: [ClosedRange<CGFloat>]

    /// The outer stops' distance from the sides, and the least a name keeps.
    private static let side: CGFloat = 62
    private static let margin: CGFloat = 8
    /// Between a disc, or its halo, and the line.
    static let gap: CGFloat = 4

    /// - Parameters:
    ///   - radii: How far each stop reaches from its middle, its halo included.
    ///   - now: The one the walk is at, whose name is larger and has a count under it.
    init(width: CGFloat, radii: [CGFloat], now: Int?) {
        let middle = width / 2
        let last = width - Self.side
        switch radii.count {
        case 0: middles = []
        case 1: middles = [middle]
        case 2: middles = [Self.side, last]
        default: middles = [Self.side, middle, last]
        }
        lines = zip(middles.indices, middles.indices.dropFirst()).map { [middles] here, next in
            let start = middles[here] + radii[here] + Self.gap
            return start...max(start, middles[next] - radii[next] - Self.gap)
        }

        // Halfway to the next stop, but for the one the walk is at, which has all the room the others can spare.
        let spare = Self.side - Self.margin
        let edges = zip(middles.indices, middles.indices.dropFirst()).map { [middles] here, next in
            now == here
                ? middles[next] - spare : now == next ? middles[here] + spare : (middles[here] + middles[next]) / 2
        }
        rooms = middles.indices.map { index in
            let from = index == 0 ? Self.margin : edges[index - 1] + Self.gap
            let to = index == edges.count ? width - Self.margin : edges[index] - Self.gap
            return from...max(from, to)
        }
    }

    /// Where a name `width` wide starts: centered under its stop, or as near to that as its room allows.
    func start(ofName index: Int, width: CGFloat) -> CGFloat {
        let room = rooms[index]
        return max(room.lowerBound, min(middles[index] - width / 2, room.upperBound - width))
    }
}
