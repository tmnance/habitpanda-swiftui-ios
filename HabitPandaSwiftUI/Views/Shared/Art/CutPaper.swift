import SwiftUI

/// A drawing made of flat pieces, as if cut from paper: each a fill or a line in one color, the bottom one first, in a
/// box of the drawing's own units. The pieces' outlines are SVG path data, so one can go to a drawing tool and back.
/// The colors are apart from the pieces, so one drawing serves light, dark, and gray.
nonisolated struct CutPaper {
    enum Paper {
        case black, cream, blush, bird, confetti
    }

    struct Piece {
        var outline: Path
        let paper: Paper
        /// How thick the line is, or nil for a piece that is filled.
        var line: CGFloat?
        var opacity = 1.0
    }

    /// How far past its box a drawing may reach, in the box's units: an ear of a leaning head, and the round end of a
    /// line on the box's edge.
    static let overhang: CGFloat = 2

    let box: CGSize
    let pieces: [Piece]

    init(_ width: CGFloat, _ height: CGFloat, _ pieces: CutPieces...) {
        box = CGSize(width: width, height: height)
        self.pieces = pieces.flatMap(\.self)
    }
}

/// The colors a drawing is cut from.
enum CutPaperColors {
    /// The panda's own, with confetti in the color of a check-in.
    case panda
    /// The theme's grays for a mood that doesn't count. Solid, since a face covers its own ears.
    case gray

    func color(of paper: CutPaper.Paper) -> Color {
        switch (self, paper) {
        case (.panda, .black): .pandaBlack
        case (.panda, .cream): .pandaCream
        case (.panda, .blush): .pandaBlush
        case (.panda, .bird): .pandaBird
        case (.panda, .confetti): .doneDrawn
        case (.gray, .cream): .lowMoodFace
        case (.gray, .blush): .clear
        case (.gray, _): .lowMood
        }
    }
}

/// One group of a drawing's pieces.
typealias CutPieces = [CutPaper.Piece]

nonisolated extension CutPieces {
    /// A filled piece, with an edge in black when it has one.
    static func cut(_ paper: CutPaper.Paper, _ data: String, edge: CGFloat? = nil, opacity: Double = 1) -> Self {
        let fill = CutPaper.Piece(outline: Path(svg: data), paper: paper, opacity: opacity)
        return edge.map { [fill] + line(data, $0) } ?? [fill]
    }

    /// A line in black, with round ends.
    static func line(_ data: String, _ width: CGFloat) -> Self {
        [CutPaper.Piece(outline: Path(svg: data), paper: .black, line: width)]
    }

    /// An oval by its middle and how far it reaches each way, turned about its middle.
    static func oval(
        _ paper: CutPaper.Paper, _ x: CGFloat, _ y: CGFloat, _ across: CGFloat, _ down: CGFloat, turn: Double = 0,
        opacity: Double = 1
    ) -> Self {
        let outline = Path(ellipseIn: CGRect(x: x - across, y: y - down, width: 2 * across, height: 2 * down))
        let turned = outline.applying(CGAffineTransform.identity.turned(turn, aboutX: x, y: y))
        return [CutPaper.Piece(outline: turned, paper: paper, opacity: opacity)]
    }

    static func dot(
        _ paper: CutPaper.Paper, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, opacity: Double = 1
    ) -> Self {
        oval(paper, x, y, radius, radius, opacity: opacity)
    }

    /// Pieces moved, turned about a point of where they've moved from, and sized together, their lines with them.
    /// `mirrored` turns them to face the other way.
    static func group(
        _ x: CGFloat, _ y: CGFloat, turn: Double = 0, about middle: CGPoint = .zero, scale: CGFloat = 1,
        mirrored: Bool = false, _ pieces: Self...
    ) -> Self {
        let transform = CGAffineTransform(translationX: x, y: y)
            .turned(turn, aboutX: middle.x, y: middle.y)
            .scaledBy(x: mirrored ? -scale : scale, y: scale)
        return pieces.joined().map { piece in
            var piece = piece
            piece.outline = piece.outline.applying(transform)
            piece.line = piece.line.map { $0 * scale }
            return piece
        }
    }
}

nonisolated extension CGAffineTransform {
    /// Turned about a point, clockwise as drawn, in degrees.
    fileprivate func turned(_ degrees: Double, aboutX x: CGFloat, y: CGFloat) -> CGAffineTransform {
        translatedBy(x: x, y: y).rotated(by: degrees * .pi / 180).translatedBy(x: -x, y: -y)
    }
}

// MARK: - Drawing it

extension CutPaper {
    func height(atWidth width: CGFloat) -> CGFloat { width * box.height / box.width }

    /// The room a drawing gets past each side of its frame, for what reaches over its box's edge. In whole points, so
    /// the drawing stays on the pixels its frame is on.
    func margin(atWidth width: CGFloat) -> CGFloat { (Self.overhang * width / box.width).rounded(.up) }

    /// Draws every piece, in a picture with the margin around it.
    func draw(in context: inout GraphicsContext, width: CGFloat, colors: CutPaperColors) {
        let margin = margin(atWidth: width)
        let scale = width / box.width
        context.translateBy(x: margin, y: margin)
        context.scaleBy(x: scale, y: scale)
        for piece in pieces {
            let shading = GraphicsContext.Shading.color(colors.color(of: piece.paper).opacity(piece.opacity))
            if let line = piece.line {
                let style = StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round)
                context.stroke(piece.outline, with: shading, style: style)
            } else {
                context.fill(piece.outline, with: shading)
            }
        }
    }
}

// MARK: - SVG path data

/// What's wrong with an SVG path's data, and where.
nonisolated enum SVGPathError: Error, Equatable {
    /// The data is empty, starts with something other than M, or has a command the app's drawings don't use.
    case unknownCommand(String)
    /// A command without all of its numbers, or an arc's flag that isn't 0 or 1. `after` is the data read before it.
    case missingNumber(after: String)
    /// Numbers after Z, which takes none.
    case numbersAfterClose(String)
    /// An arc of an ellipse.
    case notACircle(String)
}

nonisolated extension Path {
    /// The outline that an SVG path's data draws. The data is the app's own, and `CutPaperTests` reads every drawing's,
    /// so data that can't be read is a mistake in the drawing, and stops the app there.
    init(svg data: String) {
        do {
            try self.init(readingSVG: data)
        } catch {
            preconditionFailure("\(error) in the path \(data)")
        }
    }

    /// The outline that an SVG path's data draws, for the commands the app's drawings use: M, L, H, V, C, Q, A, and Z, in
    /// capitals from the box's corner and in small letters from where the last one ended. An arc is part of a circle.
    init(readingSVG data: String) throws(SVGPathError) {
        self.init()
        let scanner = Scanner(string: data)
        scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,\n")
        var command = ""
        var isFromLast = false
        var here = CGPoint.zero
        var start = CGPoint.zero

        func soFar() -> String { String(data[..<scanner.currentIndex]) }
        func number() throws(SVGPathError) -> CGFloat {
            guard let number = scanner.scanDouble() else { throw .missingNumber(after: soFar()) }
            return number
        }
        func flag() throws(SVGPathError) -> Bool {
            switch scanner.scanCharacter() {
            case "0": return false
            case "1": return true
            default: throw .missingNumber(after: soFar())
            }
        }
        func along(_ origin: CGFloat) throws(SVGPathError) -> CGFloat { try number() + (isFromLast ? origin : 0) }
        func point() throws(SVGPathError) -> CGPoint {
            let x = try along(here.x)
            return CGPoint(x: x, y: try along(here.y))
        }

        // Every turn of the loop reads a letter or a number, or throws, so it ends.
        while !scanner.isAtEnd {
            let index = scanner.currentIndex
            if let letter = scanner.scanCharacter(), letter.isLetter {
                command = letter.uppercased()
                isFromLast = letter.isLowercase
                guard "MLHVCQAZ".contains(command), !isEmpty || command == "M" else {
                    throw .unknownCommand(soFar())
                }
            } else {
                // Numbers without a letter carry on with the last one, but for M's, which are lines after its first point.
                scanner.currentIndex = index
                switch command {
                case "": throw .unknownCommand(data)
                case "Z": throw .numbersAfterClose(soFar())
                case "M": command = "L"
                default: break
                }
            }
            switch command {
            case "M":
                here = try point()
                start = here
                move(to: here)
            case "L":
                here = try point()
                addLine(to: here)
            case "H":
                here.x = try along(here.x)
                addLine(to: here)
            case "V":
                here.y = try along(here.y)
                addLine(to: here)
            case "C":
                let (first, second, end) = (try point(), try point(), try point())
                addCurve(to: end, control1: first, control2: second)
                here = end
            case "Q":
                let (control, end) = (try point(), try point())
                addQuadCurve(to: end, control: control)
                here = end
            case "A":
                // Two radii, the same for a circle, and the turn of its axes, which a circle doesn't show.
                let (radius, other) = (try number(), try number())
                guard radius == other, radius > 0 else { throw .notACircle(soFar()) }
                _ = try number()
                let (isLarge, isClockwise) = (try flag(), try flag())
                let end = try point()
                addArc(from: here, to: end, radius: radius, isLarge: isLarge, isClockwise: isClockwise)
                here = end
            default:
                // Z, the one that's left.
                closeSubpath()
                here = start
            }
        }
        if isEmpty { throw .unknownCommand(data) }
    }

    /// The part of a circle between two points: the longer way around or the shorter, clockwise as drawn or not.
    private mutating func addArc(
        from start: CGPoint, to end: CGPoint, radius: CGFloat, isLarge: Bool, isClockwise: Bool
    ) {
        let (across, down) = (end.x - start.x, end.y - start.y)
        let chord = hypot(across, down)
        guard chord > 0 else { return }
        // A circle too small to reach is drawn as half of the smallest that does, as SVG says.
        let radius = max(radius, chord / 2)
        // The middle is off the chord's middle, square to it, on the side that makes the arc the one asked for.
        let height = max(radius * radius - chord * chord / 4, 0).squareRoot() / chord
        let side = isLarge == isClockwise ? -height : height
        let center = CGPoint(x: (start.x + end.x) / 2 - side * down, y: (start.y + end.y) / 2 + side * across)
        let from = atan2(start.y - center.y, start.x - center.x)
        var turn = atan2(end.y - center.y, end.x - center.x) - from
        if isClockwise, turn < 0 { turn += 2 * .pi }
        if !isClockwise, turn > 0 { turn -= 2 * .pi }
        addRelativeArc(center: center, radius: radius, startAngle: .radians(from), delta: .radians(turn))
    }
}
