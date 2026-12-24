import SwiftUI

// What a `Celebration` draws on a screen, but for the panda, which is on the toast. Nothing here takes a tap or any room,
// and VoiceOver passes over all of it.

// MARK: - The sparks

/// The sparks out of a day's mark, over it: they fly once, as the celebration arrives, and leave nothing. With Reduce
/// Motion there are none.
struct MarkSparks: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let celebration: Celebration?
    let metrics: GridMetrics

    var body: some View {
        if let celebration, celebration.hasSparks, !reduceMotion {
            CheckInSparks(spread: metrics.sparkSpread, scale: metrics.sparkScale)
                // A transition plays as the sparks come in, and not when a row that has them already scrolls back.
                .transition(
                    SparksFlying().animation(.linear(duration: SparkFlight.length).delay(celebration.wait))
                )
                .id(celebration.id)
        }
    }
}

/// The sparks fly as they come in. Taken away on the way, they go on to the end, which is where nothing shows.
private struct SparksFlying: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        // 0 before they come in, 1 while they're there, and 2 once they're taken away.
        content.modifier(SparkFlight(progress: 1 + phase.value))
    }
}

/// The sparks at a moment: from the mark's middle out to their places, growing, and then fading. `progress` is how much of
/// their time has gone. Nothing shows at 0, before they start, or from 1 on.
struct SparkFlight: ViewModifier, Animatable {
    /// How long they take, in seconds.
    nonisolated static let length: TimeInterval = 0.8
    /// They have landed at this much of it, and fade from there to the end.
    nonisolated static let landing = 0.55
    /// How large they start.
    nonisolated static let start = 0.2

    nonisolated var progress: Double

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    /// How large they are, and how far out, as a share of where they end: fast out of the mark, then slower.
    nonisolated var scale: CGFloat {
        let left = 1 - min(max(progress / Self.landing, 0), 1)
        return Self.start + (1 - Self.start) * (1 - left * left * left)
    }

    nonisolated var opacity: Double {
        guard progress > 0, progress < 1 else { return 0 }
        return progress < Self.landing ? 1 : (1 - progress) / (1 - Self.landing)
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .opacity(opacity)
            // What moves is `progress`. The transition's animation would also run anew on these at each step of it, and
            // they would hardly change.
            .transaction { $0.animation = nil }
    }
}

// MARK: - The mark

/// How a mark looks as a check-in lands in it: it grows from 35 percent of its size to a little past full and settles, as
/// it fades in, the way a habit's picture does in the form.
nonisolated struct Landing {
    static let start = 0.35
    static let length: TimeInterval = 0.42
    /// Past full, and back.
    static let curve = UnitCurve.bezier(
        startControlPoint: UnitPoint(x: 0.3, y: 1.6), endControlPoint: UnitPoint(x: 0.5, y: 1))

    let scale: CGFloat
    let opacity: Double

    /// `time` is how long ago it started: below 0, it isn't there yet.
    init(at time: TimeInterval) {
        let landed = time < Self.length ? Self.curve.value(at: max(time, 0) / Self.length) : 1
        scale = Self.start + (1 - Self.start) * landed
        opacity = min(landed, 1)
    }
}

/// Today's mark, landing once for each check-in that's celebrated in it. With Reduce Motion it's simply there. A priority's
/// has a motion of its own, with its stars.
struct MarkLanding: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let celebration: Celebration?

    func body(content: Content) -> some View {
        let lands = celebration?.hasSparks == true && !reduceMotion
        // It plays when the celebration's ID changes, and not as the mark first shows. The change to none at the end
        // plays nothing.
        content.keyframeAnimator(initialValue: Landing.length, trigger: celebration?.id) { mark, time in
            let landing = Landing(at: lands ? time : Landing.length)
            mark.scaleEffect(landing.scale).opacity(landing.opacity)
        } keyframes: { _ in
            let wait = celebration?.wait ?? 0
            MoveKeyframe(-wait)
            LinearKeyframe(Landing.length, duration: Landing.length + wait)
        }
    }
}

// MARK: - The badge

/// What a check-in added to the week, "+1 this week", for as long as its message shows. It pops in a moment after the
/// mark, and fades with Reduce Motion. It grows with the text as far as the first accessibility size: past that it would
/// be as large as what it's beside.
struct WeekBadge: View {
    /// How long after the mark it comes, in seconds.
    private static let afterMark: TimeInterval = 0.1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let celebration: Celebration?
    let size: WeekTag.Size

    var body: some View {
        // Always one view, so what lays it out has it to place whether or not there's a badge.
        ZStack {
            if let celebration {
                WeekTag(celebration.badge, size: size)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .transition(arrival(after: celebration.wait))
                    .id(celebration.id)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func arrival(after wait: TimeInterval) -> AnyTransition {
        let fade = AnyTransition.opacity.animation(.easeInOut(duration: 0.2))
        return reduceMotion
            ? .asymmetric(insertion: .opacity.animation(.easeInOut.delay(wait)), removal: fade)
            : .asymmetric(
                insertion: .scale(scale: Landing.start).combined(with: .opacity)
                    .animation(
                        .timingCurve(Landing.curve, duration: Landing.length).delay(wait + Self.afterMark)),
                removal: fade)
    }
}

/// A habit's line on the grid: its name, which takes the room there is, what's at its end, and the week's badge, 7 before
/// that. The badge takes no room, so a check-in moves nothing under a finger. A name too long to
/// share its line with it keeps clear of it: the badge hangs under the name then, over the top of the days.
nonisolated struct GridLineLayout: Layout {
    static let spacing: CGFloat = 8
    static let beforeEnd: CGFloat = 7
    /// How far the badge goes into the room at the foot of a long name's last line, to stay clear of the days' marks.
    static let intoName: CGFloat = 2

    /// Three views: the name, the end, and the badge.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let end = subviews[1].sizeThatFits(.unspecified)
        let name = subviews[0].sizeThatFits(nameProposal(proposal, end: end))
        return CGSize(width: name.width + Self.spacing + end.width, height: max(name.height, end.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let end = subviews[1].sizeThatFits(.unspecified)
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: nameProposal(proposal, end: end))
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .unspecified)

        let badge = subviews[2].sizeThatFits(.unspecified)
        let right = bounds.maxX - end.width - Self.beforeEnd
        let nameEnd = bounds.minX + subviews[0].sizeThatFits(.unspecified).width
        let isBeside = nameEnd + Self.spacing <= right - badge.width
        subviews[2].place(
            at: CGPoint(x: right, y: isBeside ? bounds.midY : bounds.maxY - Self.intoName),
            anchor: isBeside ? .trailing : .topTrailing,
            proposal: .unspecified)
    }

    private func nameProposal(_ proposal: ProposedViewSize, end: CGSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { max($0 - end.width - Self.spacing, 0) }, height: proposal.height)
    }
}

/// Words with the week's badge after them, which takes no room: beside them, or where they leave too little for it, under
/// them at the end of the room there is.
nonisolated struct BadgeAfterWords: Layout {
    static let spacing: CGFloat = 8

    /// Two views: the words, and the badge.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[0].sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: proposal)
        let badge = subviews[1].sizeThatFits(.unspecified)
        let left = bounds.maxX + Self.spacing
        let farthest = bounds.minX + max(proposal.width ?? .infinity, bounds.width) - badge.width
        let isBeside = left <= farthest
        subviews[1].place(
            at: CGPoint(x: min(left, farthest), y: isBeside ? bounds.midY : bounds.maxY),
            anchor: isBeside ? .leading : .topLeading, proposal: .unspecified)
    }
}
