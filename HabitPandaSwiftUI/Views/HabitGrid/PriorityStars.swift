import SwiftData
import SwiftUI

/// What a priority's stars just did, which plays once: they spring in as a habit is made a priority, and checking one in
/// throws stars out of its mark. `HabitGridModel` makes one for each, with an ID of its own, so the same thing done
/// twice plays twice.
nonisolated struct PriorityEffect: Equatable {
    enum Kind: Equatable {
        case made, done
    }

    /// How long the day's options take to slide away, in seconds. An effect set off in them waits that long, or it would
    /// play behind them.
    static let optionsClosing = 0.3

    let id = UUID()
    let kind: Kind
    let habit: PersistentIdentifier
    /// How long it waits before it plays.
    var wait: TimeInterval = 0
}

/// A day's mark, with its stars on a day the habit is or was one of its priorities: three in an arc over the shoulder of
/// today's ring, hollow until the day has its answer, or one in gray on a past day. The grid, a habit's recent days and
/// its month, Current Focus, and today on details draw it. The stars take no room: they're drawn over the mark's edge, in
/// a box the size of a grid cell. So are the sparks of a check-in just made in it, which fly past the box.
struct HabitDayMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let cell: GridReport.Cell
    /// Drawn as today is, as in `HabitGridMark`.
    let asToday: Bool
    let priority: GridReport.Priority?
    /// What today's ring says while the day is open: `GridReport.Row.ring(_:)`. Without it an open day's ring is empty.
    let ring: TodayRing?
    /// Whether the day's mood is too low to count, so its face is gray: `GridReport.Row.isLowMood(_:)`.
    let isLowMood: Bool
    /// What the stars just did, if it's to play here.
    let effect: PriorityEffect?
    /// What the check-in just made in this mark set off. Nil for every other mark.
    let celebration: Celebration?
    let metrics: GridMetrics

    var body: some View {
        marked
            .overlay { MarkSparks(celebration: celebration, metrics: metrics) }
    }

    @ViewBuilder private var marked: some View {
        if asToday {
            // It plays when the effect's ID changes, and not as the mark first shows.
            KeyframeAnimator(initialValue: StarMotion.length, trigger: effect?.id) { time in
                mark(StarMotion(effect?.kind, at: time, reduceMotion: reduceMotion))
            } keyframes: { _ in
                let wait = effect?.wait ?? 0
                MoveKeyframe(-wait)
                LinearKeyframe(StarMotion.length, duration: StarMotion.length + wait)
            }
            // Around the stars' motion, not in it, where it would stop at its first step.
            .modifier(MarkLanding(celebration: celebration))
        } else if priority != nil {
            mark(StarMotion(nil, at: StarMotion.length, reduceMotion: reduceMotion))
        } else {
            HabitGridMark(cell: cell, asToday: false, isLowMood: isLowMood, metrics: metrics)
        }
    }

    private func mark(_ motion: StarMotion) -> some View {
        ZStack {
            // The stars have their place beside a mark that's nothing, as before the first check-in.
            Color.clear
                .frame(width: metrics.disc, height: metrics.disc)
            HabitGridMark(cell: cell, asToday: asToday, ring: ring, isLowMood: isLowMood, metrics: metrics)
                .scaleEffect(motion.markScale)
        }
        .overlay {
            if let priority {
                PriorityStars(priority: priority, motion: motion, metrics: metrics)
            }
        }
        .overlay {
            if priority != nil, motion.sparksOpacity > 0 {
                Sparks(motion: motion, star: metrics.stars[1], scale: metrics.starScale)
                    .fill(.priority)
                    .stroke(.priorityEdge, lineWidth: 0.5 * metrics.starScale)
                    .opacity(motion.sparksOpacity)
                    .frame(width: metrics.cellWidth, height: metrics.cellHeight)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The stars alone, in a box the size of a grid cell, around the ring in its middle.
private struct PriorityStars: View {
    let priority: GridReport.Priority
    let motion: StarMotion
    let metrics: GridMetrics

    var body: some View {
        let scale = metrics.starScale
        Group {
            switch priority {
            case .toDo:
                stars.stroke(.priorityEdge, style: line(1.4 * scale))
            case .answered:
                stars.fill(.priority).stroke(.priorityEdge, style: line(1.1 * scale))
            case .past:
                stars.fill(.pastPriority)
            }
        }
        .opacity(motion.starsOpacity)
        .frame(width: metrics.cellWidth, height: metrics.cellHeight)
        .accessibilityHidden(true)
    }

    private var stars: Stars {
        Stars(places: priority == .past ? [metrics.pastStar] : metrics.stars, motion: motion)
    }

    private func line(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineJoin: .round)
    }
}

// MARK: - Where the stars go

/// A star's place: its middle, from the middle of the ring, and how far its points reach.
nonisolated struct StarPlace: Equatable {
    let x, y, radius: CGFloat
}

extension GridMetrics {
    /// The three, from the ring's side to its top, over its line, as drawn around a ring 32 across in a cell 44 high. The
    /// middle one is the largest.
    private static let drawnStars = [
        StarPlace(x: -20.6, y: -2.9, radius: 4.3), StarPlace(x: -16, y: -13.3, radius: 5.9),
        StarPlace(x: -5.4, y: -16.7, radius: 4.3),
    ]

    /// How much larger than drawn today's stars are: they grow with the ring, and keep to their column, which in a month
    /// doesn't grow with the text.
    var starScale: CGFloat { min(disc / 32, cellWidth / 50) }

    /// Today's stars at this text size. The ring grows faster than its cell's height, which holds how high they reach.
    var stars: [StarPlace] {
        Self.drawnStars.map { star in
            StarPlace(
                x: star.x * starScale, y: star.y * min(starScale, cellHeight / 44), radius: star.radius * starScale)
        }
    }

    /// The one star a past day keeps, up and to the left of its mark. It grows with the cell.
    var pastStar: StarPlace {
        let scale = min(cellWidth / 50, cellHeight / 44)
        return StarPlace(x: -16 * scale, y: -14 * scale, radius: 4.1 * scale)
    }
}

// MARK: - How they move

/// What an effect looks like at a moment: how large each star is, how far the sparks have flown, and how large the mark
/// is. With Reduce Motion the stars fade in and nothing flies. With no effect, and once one is over, everything is at
/// rest. Before it starts, when the time is below 0, stars about to spring in aren't there yet.
nonisolated struct StarMotion {
    /// How long an effect takes, in seconds. Shorter than the second a done habit stays on Current Focus.
    static let length = 0.8

    let kind: PriorityEffect.Kind?
    let time: TimeInterval
    let reduceMotion: Bool

    init(_ kind: PriorityEffect.Kind?, at time: TimeInterval, reduceMotion: Bool) {
        let isWaiting = time < 0 && kind == .done
        self.kind = time < Self.length && !isWaiting ? kind : nil
        self.time = time
        self.reduceMotion = reduceMotion
    }

    private var moves: Bool { kind != nil && !reduceMotion }

    /// A star springs in from nothing, past its size, and settles. They go one after another.
    func star(_ index: Int) -> (scale: CGFloat, turn: Angle) {
        guard moves else { return (1, .zero) }
        let part = Self.part(of: time - Double(index) * 0.05, in: 0.62)
        return part < 0.55
            ? (1.55 * Self.easeOut(part / 0.55), .degrees(-50 + 58 * Self.easeOut(part / 0.55)))
            : (
                1.55 - 0.55 * Self.easeInOut((part - 0.55) / 0.45),
                .degrees(8 - 8 * Self.easeInOut((part - 0.55) / 0.45))
            )
    }

    var starsOpacity: Double {
        kind == .made && reduceMotion ? Self.part(of: time, in: 0.3) : 1
    }

    /// The mark of a priority just done swells, and settles.
    var markScale: CGFloat {
        guard moves, kind == .done else { return 1 }
        let part = Self.part(of: time, in: 0.4)
        return part < 0.45
            ? 0.8 + 0.38 * Self.easeOut(part / 0.45) : 1.18 - 0.18 * Self.easeInOut((part - 0.45) / 0.55)
    }

    /// How far along the sparks are, from 0 to 1. Those of a star just made start a moment after it.
    private var flight: Double {
        kind == .made ? Self.part(of: time - 0.08, in: 0.7) : Self.part(of: time, in: Self.length)
    }

    var sparksOpacity: Double {
        guard moves, flight > 0 else { return 0 }
        return flight < 0.55 ? 1 : 1 - (flight - 0.55) / 0.45
    }

    /// A spark's share of the way out, its size, and its turn.
    var spark: (out: CGFloat, scale: CGFloat, turn: Angle) {
        guard flight >= 0.55 else {
            let part = Self.easeOut(flight / 0.55)
            return (0.85 * part, 0.2 + 1.05 * part, .zero)
        }
        let part = (flight - 0.55) / 0.45
        return (0.85 + 0.15 * part, 1.25 - 0.95 * part, .degrees(60 * part))
    }

    private static func part(of time: TimeInterval, in length: TimeInterval) -> Double {
        min(max(time / length, 0), 1)
    }

    private static func easeOut(_ part: Double) -> Double { 1 - (1 - part) * (1 - part) }
    private static func easeInOut(_ part: Double) -> Double { part * part * (3 - 2 * part) }
}

// MARK: - Shapes

nonisolated private struct Stars: Shape {
    let places: [StarPlace]
    let motion: StarMotion

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, place) in places.enumerated() {
            let (scale, turn) = motion.star(index)
            path.addStar(
                at: CGPoint(x: rect.midX + place.x, y: rect.midY + place.y), radius: place.radius * scale, turn: turn)
        }
        return path
    }
}

/// What flies out: a few sparkles from the main star as it's set, or twelve stars and sparkles from the middle of the
/// ring once it's done. It draws past its frame, over the cells beside it.
nonisolated private struct Sparks: Shape {
    let motion: StarMotion
    /// Where they start: the main star.
    let star: StarPlace
    let scale: CGFloat

    /// Where each ends, from where they start, and its size, as drawn at the default text size.
    private static let made = [
        StarPlace(x: -13, y: -9, radius: 3), StarPlace(x: 2, y: -17, radius: 3.6), StarPlace(x: 15, y: -11, radius: 3),
        StarPlace(x: -15, y: 6, radius: 2.6), StarPlace(x: -4, y: 16, radius: 3),
    ]
    private static let done = (0..<12).map { index in
        let angle = Double(index) * .pi / 6 + 0.2
        let isStar = index.isMultiple(of: 2)
        let reach = isStar ? 41.0 : 30
        return StarPlace(x: cos(angle) * reach * 1.06, y: sin(angle) * reach * 0.86, radius: isStar ? 5 : 3.4)
    }

    func path(in rect: CGRect) -> Path {
        let isDone = motion.kind == .done
        let start = isDone ? StarPlace(x: 0, y: 0, radius: 0) : star
        let spark = motion.spark
        var path = Path()
        for (index, end) in (isDone ? Self.done : Self.made).enumerated() {
            let middle = CGPoint(
                x: rect.midX + start.x + end.x * scale * spark.out, y: rect.midY + start.y + end.y * scale * spark.out)
            let radius = end.radius * scale * spark.scale
            if isDone, index.isMultiple(of: 2) {
                path.addStar(at: middle, radius: radius, turn: spark.turn)
            } else {
                path.addSparkle(at: middle, radius: radius, turn: spark.turn)
            }
        }
        return path
    }
}

nonisolated extension Path {
    /// Five points, one of them up, with the inner corners a little under half as far out.
    fileprivate mutating func addStar(at middle: CGPoint, radius: CGFloat, turn: Angle) {
        guard radius > 0 else { return }
        addLines(
            (0..<10).map { corner in
                let angle = turn.radians - .pi / 2 + Double(corner) * .pi / 5
                let reach = corner.isMultiple(of: 2) ? radius : radius * 0.47
                return CGPoint(x: middle.x + reach * cos(angle), y: middle.y + reach * sin(angle))
            })
        closeSubpath()
    }

    /// Four points, with sides that curve in.
    fileprivate mutating func addSparkle(at middle: CGPoint, radius: CGFloat, turn: Angle) {
        guard radius > 0 else { return }
        func point(_ quarters: Double, _ reach: CGFloat) -> CGPoint {
            let angle = turn.radians - .pi / 2 + quarters * .pi / 2
            return CGPoint(x: middle.x + reach * cos(angle), y: middle.y + reach * sin(angle))
        }
        move(to: point(0, radius))
        for quarter in 1...4 {
            addQuadCurve(to: point(Double(quarter), radius), control: point(Double(quarter) - 0.5, radius * 0.28))
        }
        closeSubpath()
    }
}

#Preview("The marks, and a priority's stars") {
    MarksPreview()
}

#Preview("The same, in dark") {
    MarksPreview()
        .preferredColorScheme(.dark)
}

private struct MarksPreview: View {
    private let today: [(tap: TapOnToday, cell: GridReport.Cell, priority: GridReport.Priority?)] = [
        (.doneOrNot, .empty, .toDo), (.addsUp(share: 2), .empty, nil), (.addsUp(share: 2), .done(1), .answered),
        (.addsUp(share: 2), .done(2), nil), (.grade, .empty, .toDo), (.grade, .grade("B"), .answered),
        (.mood, .beforeStart, nil), (.mood, .mood("🙂"), .answered), (.passOrFail, .missed(1), nil),
        (.number(unit: "minutes"), .empty, .toDo), (.number(unit: "pages"), .empty, nil),
        (.number(unit: "pages"), .number(12000, unit: "pages"), .answered), (.doneOrNot, .dayOff, .toDo),
    ]
    private let past: [GridReport.Cell] = [
        .done(1), .done(2), .missed(1), .grade("C"), .mood("😄"), .mood("🙂"), .mood("😐"), .mood("😟"), .mood("😢"),
        .number(7.5, unit: nil), .dayOff, .empty,
    ]

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 20) {
                ForEach([DynamicTypeSize.large, .xxxLarge, .accessibility5], id: \.self) { size in
                    let metrics = GridMetrics(size)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 0) {
                            ForEach(today.indices, id: \.self) { index in
                                let day = today[index]
                                HabitDayMark(
                                    cell: day.cell, asToday: true, priority: day.priority,
                                    ring: TodayRing(day.tap, cell: day.cell), isLowMood: false, effect: nil,
                                    celebration: nil, metrics: metrics
                                )
                                .frame(width: metrics.cellWidth, height: metrics.cellHeight)
                                .background(.todayColumn)
                            }
                        }
                        HStack(spacing: 0) {
                            ForEach(past.indices, id: \.self) { index in
                                HabitDayMark(
                                    cell: past[index], asToday: false, priority: index < 6 ? .past : nil, ring: nil,
                                    isLowMood: past[index] == .mood("😟") || past[index] == .mood("😢"), effect: nil,
                                    celebration: nil, metrics: metrics
                                )
                                .frame(width: metrics.cellWidth, height: metrics.cellHeight)
                            }
                        }
                    }
                    .dynamicTypeSize(size)
                }
            }
        }
        .background(.grid)
        .fontDesign(.rounded)
    }
}
