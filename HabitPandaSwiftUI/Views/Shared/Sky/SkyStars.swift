import CoreGraphics

/// A star in the evening's sky: a dot, or one with four points.
///
/// The stars keep out from behind words, since even a dot spoils a letter: off the status bar's clock and signs, off a
/// screen's own words, and off the moon. A screen that has words where a star is goes without it. `SkyStarsTests` holds
/// every one to that, on every size of iPhone.
struct SkyStar {
    enum Kind {
        case dot(radius: CGFloat)
        /// `opacity` is in dark. In light they're solid.
        case fourPoints(scale: CGFloat, opacity: Double)
    }

    /// Across a drawing 402 wide.
    let x: CGFloat
    /// Down from the top of the phone, where the top bar ends 116 down. They hang from the bar and not from the horizon,
    /// so a taller name on a habit's page doesn't push them down into it.
    let y: CGFloat
    let kind: Kind
    var screens = SkyScreen.allCases

    /// From its middle to its farthest point.
    var reach: CGFloat {
        switch kind {
        case .dot(let radius): radius
        case .fourPoints(let scale, _): 5 * scale
        }
    }

    static func onScreen(_ screen: SkyScreen) -> [SkyStar] {
        all.filter { $0.screens.contains(screen) }
    }

    private static let all: [SkyStar] = [
        // Around the status bar's clock and signs, and at the sides.
        SkyStar(x: 16, y: 32, kind: .dot(radius: 0.9)), SkyStar(x: 36, y: 57, kind: .dot(radius: 1.1)),
        SkyStar(x: 120, y: 22, kind: .dot(radius: 0.9)), SkyStar(x: 152, y: 58, kind: .dot(radius: 0.8)),
        SkyStar(x: 226, y: 57, kind: .dot(radius: 1.1)), SkyStar(x: 274, y: 24, kind: .dot(radius: 1)),
        SkyStar(x: 376, y: 56, kind: .dot(radius: 1)), SkyStar(x: 8, y: 98, kind: .dot(radius: 0.8)),
        SkyStar(x: 392, y: 84, kind: .dot(radius: 1.2)),
        SkyStar(x: 392, y: 132, kind: .dot(radius: 0.9), screens: [.allHabits, .habit, .checkIns]),
        SkyStar(x: 118, y: 56, kind: .fourPoints(scale: 0.7, opacity: 0.8)),
        SkyStar(x: 276, y: 54, kind: .fourPoints(scale: 1, opacity: 0.9)),
        // Under the grid's top bar, over the peaks.
        SkyStar(x: 134, y: 113, kind: .dot(radius: 1), screens: [.allHabits]),
        SkyStar(x: 258, y: 111, kind: .fourPoints(scale: 0.7, opacity: 0.7), screens: [.allHabits, .habit, .checkIns]),
        // Between the top bar's title and what's under it.
        SkyStar(x: 92, y: 106, kind: .dot(radius: 1.2), screens: [.habit, .checkIns]),
        SkyStar(x: 146, y: 112, kind: .dot(radius: 1), screens: [.habit, .checkIns]),
        SkyStar(x: 204, y: 109, kind: .dot(radius: 0.9), screens: [.habit, .checkIns]),
        SkyStar(x: 312, y: 107, kind: .dot(radius: 0.7), screens: [.habit, .checkIns]),
        // Between Current Focus's stops, over and under the line.
        SkyStar(x: 106, y: 68, kind: .dot(radius: 0.8), screens: [.currentFocus]),
        SkyStar(x: 304, y: 70, kind: .dot(radius: 1), screens: [.currentFocus]),
        SkyStar(x: 110, y: 96, kind: .dot(radius: 0.8), screens: [.currentFocus]),
        SkyStar(x: 262, y: 96, kind: .dot(radius: 0.7), screens: [.currentFocus]),
    ]
}
