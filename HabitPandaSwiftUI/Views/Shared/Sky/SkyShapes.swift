import SwiftUI

/// The shapes a sky is made of, each around its own origin: a cloud's bottom left corner, the foot of a tree, and the
/// middle of the moon and a star.
///
/// The ridges and hills are drawn across 402 points, the width of the phone they were made on, with y down from the
/// top of the strip they lie in: 150 high for the peaks on the horizon, and 300 high for the land along the foot.
enum SkyShapes {
    static let width: CGFloat = 402
    static let horizonHeight: CGFloat = 150
    static let footHeight: CGFloat = 300

    typealias Line = [(x: CGFloat, y: CGFloat)]

    // MARK: - In the sky

    static let cloud = Path { path in
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: 62, y: 0))
        path.addArc(to: CGPoint(x: 63.5, y: -25.9), radius: 13)
        path.addArc(to: CGPoint(x: 27, y: -31.5), radius: 19)
        path.addArc(to: .zero, radius: 15.5)
        path.closeSubpath()
    }

    static let smallCloud = Path { path in
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: 40, y: 0))
        path.addArc(to: CGPoint(x: 40.5, y: -18), radius: 9)
        path.addArc(to: CGPoint(x: 15.5, y: -21.5), radius: 13)
        path.addArc(to: .zero, radius: 10.8)
        path.closeSubpath()
    }

    static let moon = Path { path in
        path.move(to: CGPoint(x: 5.5, y: -15.5))
        path.addArc(to: CGPoint(x: 16.5, y: 8.8), radius: 16.5, isLarge: true)
        path.addArc(to: CGPoint(x: 5.5, y: -15.5), radius: 13, isClockwise: true)
        path.closeSubpath()
    }

    /// How far around the moon's middle its halo goes.
    static let moonHalo: CGFloat = 27

    /// A star with four points.
    static let twinkle = Path { path in
        path.move(to: CGPoint(x: 0, y: -5))
        path.addCurve(
            to: CGPoint(x: 5, y: 0), control1: CGPoint(x: 0.5, y: -2), control2: CGPoint(x: 2, y: -0.5))
        path.addCurve(to: CGPoint(x: 0, y: 5), control1: CGPoint(x: 2, y: 0.5), control2: CGPoint(x: 0.5, y: 2))
        path.addCurve(to: CGPoint(x: -5, y: 0), control1: CGPoint(x: -0.5, y: 2), control2: CGPoint(x: -2, y: 0.5))
        path.addCurve(
            to: CGPoint(x: 0, y: -5), control1: CGPoint(x: -2, y: -0.5), control2: CGPoint(x: -0.5, y: -2))
        path.closeSubpath()
    }

    /// Two wings, to be stroked.
    static let bird = Path { path in
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: 7, y: 0), control: CGPoint(x: 3.5, y: -4))
        path.addQuadCurve(to: CGPoint(x: 14, y: 0), control: CGPoint(x: 10.5, y: -4))
    }

    // MARK: - On the land

    static let roundTree = Path { path in
        path.addRect(CGRect(x: -1, y: -6, width: 2, height: 6))
        path.addEllipse(in: CGRect(x: -7, y: -20.5, width: 14, height: 17))
    }

    static let fir = Path { path in
        path.addLines([
            CGPoint(x: 0, y: -22), CGPoint(x: 6, y: -13), CGPoint(x: 3, y: -13), CGPoint(x: 8, y: -5),
            CGPoint(x: -8, y: -5), CGPoint(x: -3, y: -13), CGPoint(x: -6, y: -13),
        ])
        path.closeSubpath()
        path.addRect(CGRect(x: -1, y: -5, width: 2, height: 5))
    }

    /// A fir on the tree line, 1 high, with no trunk to see.
    static let farFir = Path { path in
        path.addLines([
            CGPoint(x: 0, y: -1), CGPoint(x: 0.34, y: -0.38), CGPoint(x: 0.2, y: -0.38), CGPoint(x: 0.4, y: 0.04),
            CGPoint(x: -0.4, y: 0.04), CGPoint(x: -0.2, y: -0.38), CGPoint(x: -0.34, y: -0.38),
        ])
        path.closeSubpath()
    }

    /// Everything under a smooth line through the points, down to `base`. The larger the `stiffness`, the straighter
    /// the line runs from one point to the next, so a peak looks like rock and a hill doesn't.
    static func land(_ line: Line, base: CGFloat, stiffness: CGFloat = 6) -> Path {
        Path { path in
            let points = line.map { CGPoint(x: $0.x, y: $0.y) }
            path.move(to: points[0])
            for index in 1..<points.count {
                let start = points[index - 1]
                let end = points[index]
                let before = index > 1 ? points[index - 2] : start
                let after = index + 1 < points.count ? points[index + 1] : end
                path.addCurve(
                    to: end,
                    control1: CGPoint(
                        x: start.x + (end.x - before.x) / stiffness, y: start.y + (end.y - before.y) / stiffness),
                    control2: CGPoint(
                        x: end.x - (after.x - start.x) / stiffness, y: end.y - (after.y - start.y) / stiffness))
            }
            path.addLine(to: CGPoint(x: points[points.count - 1].x, y: base))
            path.addLine(to: CGPoint(x: points[0].x, y: base))
            path.closeSubpath()
        }
    }

    // MARK: - The peaks on the horizon

    static let farPeaks = land(
        [
            (-4, 127), (10, 121), (24, 106), (34, 99), (44, 109), (56, 123), (72, 130), (88, 121), (102, 109),
            (112, 104), (122, 113), (134, 125), (152, 132), (172, 134), (190, 128), (204, 115), (216, 107), (228, 113),
            (238, 124), (254, 132), (272, 135), (290, 128), (302, 114), (314, 101), (324, 94), (336, 100), (346, 113),
            (358, 123), (370, 117), (382, 109), (392, 112), (406, 120),
        ], base: horizonHeight, stiffness: 11)

    static let middlePeaks = land(
        [
            (-4, 137), (14, 133), (30, 125), (42, 119), (54, 126), (68, 136), (90, 141), (112, 139), (132, 130),
            (144, 125), (156, 131), (172, 140), (198, 143), (226, 140), (246, 132), (258, 127), (270, 133), (286, 141),
            (310, 140), (330, 132), (344, 125), (358, 130), (376, 138), (406, 135),
        ], base: horizonHeight, stiffness: 10)

    static let nearPeaks = land(
        [
            (-4, 141), (20, 136), (40, 133), (58, 138), (80, 143), (110, 146), (140, 144), (170, 147), (200, 148),
            (232, 146), (262, 147), (292, 143), (316, 138), (336, 134), (356, 133), (376, 138), (392, 136), (406, 138),
        ], base: horizonHeight)

    private static let treeLineCrest: Line = [
        (-4, 147), (40, 145), (90, 147.5), (150, 148.5), (210, 148), (260, 146.5), (310, 148), (360, 146), (406, 145),
    ]

    static let treeLine = land(treeLineCrest, base: horizonHeight)

    /// The firs along the tree line: where each stands, and how tall it is. They look scattered, and are the same
    /// every time.
    static let treeLineFirs: [(foot: CGPoint, height: CGFloat)] = {
        var seed: UInt32 = 7
        func next() -> CGFloat {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return CGFloat(seed) / 4_294_967_296
        }
        var firs: [(CGPoint, CGFloat)] = []
        var x = 4 + 9 * next()
        while x < width {
            firs.append((CGPoint(x: x, y: height(of: treeLineCrest, at: x) + 1), 4.5 + 3 * next()))
            x += 5 + 9 * next()
        }
        return firs
    }()

    private static func height(of line: Line, at x: CGFloat) -> CGFloat {
        guard let next = line.firstIndex(where: { $0.x >= x }), next > 0 else { return line[line.count - 1].y }
        let (start, end) = (line[next - 1], line[next])
        return start.y + (end.y - start.y) * (x - start.x) / (end.x - start.x)
    }

    // MARK: - The land along the foot

    /// The same peaks again, lower and farther: the first hill hides their feet.
    static let lowFarPeaks = land(
        lowered([
            (-4, 50), (14, 40), (30, 22), (42, 13), (54, 25), (68, 44), (88, 54), (108, 43), (124, 27), (136, 19),
            (150, 30), (166, 48), (190, 58), (214, 51), (232, 37), (246, 29), (260, 40), (280, 57), (300, 50),
            (316, 33), (330, 17), (342, 9), (356, 21), (370, 40), (386, 45), (398, 36), (406, 38),
        ]), base: footHeight, stiffness: 11)

    static let lowMiddlePeaks = land(
        lowered([
            (-4, 62), (20, 56), (40, 44), (52, 38), (66, 48), (84, 62), (112, 68), (140, 62), (160, 50), (172, 45),
            (186, 54), (206, 68), (236, 72), (262, 66), (280, 54), (292, 49), (306, 58), (324, 68), (350, 62),
            (370, 50), (384, 46), (406, 54),
        ]), base: footHeight, stiffness: 10)

    /// Seven tenths as high, so that what's next on Current Focus is written on the hill and the mist, not across
    /// their slopes.
    private static func lowered(_ line: Line) -> Line {
        line.map { ($0.x, 12 + ($0.y - 9) * 0.7) }
    }

    /// From the farthest to the nearest.
    static let hills = [
        hill(from: 78, (40, 60, 84, 52, 132, 64), (180, 76, 214, 96, 262, 88), (318, 78, 356, 54, 402, 46)),
        hill(from: 138, (52, 110, 104, 116, 152, 132), (206, 150, 250, 152, 300, 134), (340, 120, 372, 112, 402, 116)),
        hill(from: 196, (44, 176, 92, 168, 140, 182), (196, 198, 240, 214, 292, 204), (336, 196, 372, 178, 402, 172)),
        hill(from: 256, (60, 236, 118, 240, 176, 254), (236, 268, 300, 262, 402, 232)),
    ]

    /// A curve's two control points and its end.
    private typealias Curve = (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)

    private static func hill(from y: CGFloat, _ curves: Curve...) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: footHeight))
            path.addLine(to: CGPoint(x: 0, y: y))
            for curve in curves {
                path.addCurve(
                    to: CGPoint(x: curve.4, y: curve.5), control1: CGPoint(x: curve.0, y: curve.1),
                    control2: CGPoint(x: curve.2, y: curve.3))
            }
            path.addLine(to: CGPoint(x: width, y: footHeight))
            path.closeSubpath()
        }
    }
}

extension Path {
    /// The arc of a circle of `radius` from the current point to `end`, or half a circle when that radius is too
    /// small to reach. Of the four there are, the long way around or the short, one way or the other.
    fileprivate mutating func addArc(
        to end: CGPoint, radius: CGFloat, isLarge: Bool = false, isClockwise: Bool = false
    ) {
        guard let start = currentPoint, start != end else { return }
        let (dx, dy) = (end.x - start.x, end.y - start.y)
        let chord = hypot(dx, dy)
        let radius = max(radius, chord / 2)
        // From the chord's middle to the circle's center, on the side that makes it the arc asked for.
        let reach = max(radius * radius - chord * chord / 4, 0).squareRoot() * (isLarge == isClockwise ? -1 : 1)
        let center = CGPoint(
            x: (start.x + end.x) / 2 - dy / chord * reach, y: (start.y + end.y) / 2 + dx / chord * reach)
        // SwiftUI's clockwise is for y up, and here y is down.
        addArc(
            center: center, radius: radius, startAngle: .radians(atan2(start.y - center.y, start.x - center.x)),
            endAngle: .radians(atan2(end.y - center.y, end.x - center.x)), clockwise: !isClockwise)
    }
}
