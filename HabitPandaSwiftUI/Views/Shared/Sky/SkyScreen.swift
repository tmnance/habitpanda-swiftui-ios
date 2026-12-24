import CoreGraphics

/// The screens that have the sky behind them, and what differs from one to the next: how high its horizon is, where
/// the sun or moon stands so that it's clear of the words and buttons in front of it, and whether birds fly.
///
/// The day's options and the forms aren't among them: a sheet is drawn on the page's color, over the screen it came
/// from.
enum SkyScreen {
    case allHabits
    case currentFocus
    case habit

    /// The horizon is the foot of the far peaks, and the top edge of the grid or the first card stands on it. This is
    /// how far it is below the top bar at the default text size.
    var horizon: CGFloat {
        switch self {
        case .allHabits: 32
        case .currentFocus: 40
        case .habit: 70
        }
    }

    /// Current Focus's top has a sun and a moon of its own, so there the sky has only the sun's glow.
    var showsSun: Bool { self != .currentFocus }

    /// In the open sky under a habit's top bar. On the other screens there are words or peaks where they would fly.
    var showsBirds: Bool { self == .habit }

    /// The middle of the sun or moon: across a drawing 402 wide, and up from the horizon. In dark, words can't be read
    /// across it, so a long name on a habit's page has to end before it, 80 from the side.
    func sun(at hour: SkyHour) -> CGPoint {
        switch (self, hour) {
        case (.habit, _): CGPoint(x: 346, y: 40)
        case (_, .morning): CGPoint(x: 74, y: 44)
        case (.allHabits, .afternoon): CGPoint(x: 272, y: 34)
        case (.currentFocus, .afternoon): CGPoint(x: 300, y: 44)
        case (_, .evening): CGPoint(x: 82, y: 44)
        }
    }

    /// Where the horizon is in the drawing the clouds and stars were placed in, 402 by 874, from its top.
    var drawnHorizon: CGFloat {
        // The top bar ends 116 down.
        116 + horizon
    }
}
