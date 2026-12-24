import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The drawings are SVG path data, read by the app: what a letter and its numbers mean, and that each drawing stays in the
/// room its view gives it.
@Suite struct CutPaperTests {
    @Test func smallLettersGoOnFromTheLastPoint() {
        let fromTheCorner = Path(svg: "M4 4H10V2L7 3C8 4 9 5 6 6Q5 5 4 7Z")
        let fromTheLast = Path(svg: "m4 4h6v-2l-3 1c1 1 2 2-1 3q-1-1-2 1z")
        #expect(fromTheCorner == fromTheLast)
        var path = Path()
        path.move(to: CGPoint(x: 4, y: 4))
        path.addLine(to: CGPoint(x: 10, y: 4))
        path.addLine(to: CGPoint(x: 10, y: 2))
        path.addLine(to: CGPoint(x: 7, y: 3))
        path.addCurve(to: CGPoint(x: 6, y: 6), control1: CGPoint(x: 8, y: 4), control2: CGPoint(x: 9, y: 5))
        path.addQuadCurve(to: CGPoint(x: 4, y: 7), control: CGPoint(x: 5, y: 5))
        path.closeSubpath()
        #expect(fromTheCorner == path)
    }

    /// Numbers can run together, and a letter counts for every group of numbers after it. After Z, a small letter goes
    /// on from where the closed part began.
    @Test func numbersNeedNoLettersOrSpacesBetweenThem() {
        #expect(Path(svg: "M1 1c1 0 1 .5 2-.5 1 0 1 1 2 1") == Path(svg: "M1 1C2 1 2 1.5 3 0.5C4 0.5 4 1.5 5 1.5"))
        #expect(Path(svg: "M1 2h3v3zl2 2") == Path(svg: "M1 2H4V5ZL3 4"))
    }

    /// After M's own point, more numbers are lines from it, as SVG has it.
    @Test func numbersAfterMAreLines() {
        #expect(Path(svg: "M1 1 4 1 4 5Z") == Path(svg: "M1 1L4 1L4 5Z"))
        #expect(Path(svg: "m1 1 3 0 0 4z") == Path(svg: "M1 1L4 1L4 5Z"))
    }

    /// Data that can't be read says what's wrong with it. A number after Z has nothing to be read as, and a reader that
    /// waits for something to read it would never end.
    @Test(
        arguments: [
            ("M1 1L4 4Z 5", SVGPathError.numbersAfterClose("M1 1L4 4Z")),
            ("M1 1L4 4 5", .missingNumber(after: "M1 1L4 4 5")),
            ("M1 1L4 4#", .missingNumber(after: "M1 1L4 4")),
            ("M1 1Lx4 4", .missingNumber(after: "M1 1L")),
            ("M1 1A2 2 0 2 1 3 3", .missingNumber(after: "M1 1A2 2 0 2")),
            ("M1 1A2 3 0 0 1 3 3", .notACircle("M1 1A2 3")),
            ("M1 1S2 2 3 3", .unknownCommand("M1 1S")),
            ("L4 4", .unknownCommand("L")),
            ("4 4", .unknownCommand("4 4")),
            ("", .unknownCommand("")),
        ])
    func dataThatCannotBeReadSaysWhatIsWrong(data: String, error: SVGPathError) {
        #expect(throws: error) { try Path(readingSVG: data) }
    }

    /// The four arcs from one point to another on circles of one size: the short and the long way, clockwise and not.
    @Test(arguments: [
        ("M10 0A10 10 0 0 1 0 10Z", CGRect(x: 0, y: 0, width: 10, height: 10), CGPoint(x: 6, y: 6)),
        ("M10 0A10 10 0 0 0 0 10Z", CGRect(x: 0, y: 0, width: 10, height: 10), CGPoint(x: 4, y: 4)),
        ("M10 0A10 10 0 1 0 0 10Z", CGRect(x: -10, y: -10, width: 20, height: 20), CGPoint(x: -6, y: -6)),
        ("M10 0A10 10 0 1 1 0 10Z", CGRect(x: 0, y: 0, width: 20, height: 20), CGPoint(x: 16, y: 16)),
    ])
    func anArcGoesTheWayItsFlagsSay(data: String, bounds: CGRect, inside: CGPoint) {
        let arc = Path(svg: data)
        let found = arc.boundingRect
        #expect(abs(found.minX - bounds.minX) < 0.01 && abs(found.maxX - bounds.maxX) < 0.01, "\(found)")
        #expect(abs(found.minY - bounds.minY) < 0.01 && abs(found.maxY - bounds.maxY) < 0.01, "\(found)")
        #expect(arc.contains(inside))
    }

    /// Every drawing the app has is read here, and one with data that can't be read stops the tests with what's wrong. A
    /// view draws only as far past its frame as its margin, so a piece farther out would be cut off.
    @Test func everyDrawingCanBeReadAndStaysInItsRoom() {
        let drawings = Panda.Pose.allCases.map { CutPaper.panda($0) } + MoodFace.Mood.allCases.map { CutPaper.mood($0) }
        for drawing in drawings {
            let room = CGRect(origin: .zero, size: drawing.box).insetBy(dx: -CutPaper.overhang, dy: -CutPaper.overhang)
            #expect(!drawing.pieces.isEmpty)
            for piece in drawing.pieces {
                let line = StrokeStyle(lineWidth: piece.line ?? 0, lineCap: .round, lineJoin: .round)
                let drawn = piece.line == nil ? piece.outline : piece.outline.strokedPath(line)
                #expect(!piece.outline.isEmpty)
                #expect(room.contains(drawn.boundingRect), "\(drawn.boundingRect) in \(drawing.box)")
            }
        }
        // The two that are shapes, with nothing past their frame.
        let frame = CGRect(x: 0, y: 0, width: 24, height: 24)
        for outline in [Spark().path(in: frame), PaperZs().path(in: frame)] {
            #expect(!outline.isEmpty)
            #expect(frame.contains(outline.boundingRect), "\(outline.boundingRect)")
        }
        // The face in a mood habit's ring is a line. Two short ones over the smile are its eyes.
        let face = RingFace().path(in: frame).strokedPath(RingFace.line(in: 24))
        #expect(frame.contains(face.boundingRect), "\(face.boundingRect)")
        for (x, y) in [(3.5, 12.0), (9.25, 9.8), (14.75, 9.8), (12, 15.2)] {
            #expect(face.contains(CGPoint(x: x, y: y)), "\(x), \(y)")
        }
    }

    /// A pose takes the room of its box, whatever it draws past it, so what it's placed by is its edge.
    @Test func aPoseIsAsHighAsItsBox() {
        #expect(CutPaper.panda(.resting).height(atWidth: 96) == 64)
        #expect(CutPaper.panda(.peeking).height(atWidth: 76) == 38)
        #expect(CutPaper.panda(.standing).height(atWidth: 96) == 112)
        #expect(CutPaper.panda(.cheering).height(atWidth: 70) == 80)
        // In whole points, so a drawing isn't moved off its frame's pixels.
        #expect(CutPaper.mood(.good).margin(atWidth: 24) == 2)
        #expect(CutPaper.mood(.good).margin(atWidth: 28) == 2)
    }
}

@Suite struct MoodFaceTests {
    /// A face for each value the app stores, in the same order.
    @Test func thereIsAFaceForEachMood() {
        #expect(MoodFace.Mood.allCases.map(\.rawValue) == CheckInType.sentimentEmoji.options)
    }

    /// A picture is kept for each face, whether it counts, and each size, so no two of them share one.
    @Test func everyFaceHasAPictureOfItsOwn() {
        let faces = MoodFace.Mood.allCases.flatMap { mood in
            [true, false].flatMap { counts in
                [24, 28, 32].map { MoodFace(mood, counts: counts, size: $0) }
            }
        }
        #expect(Set(faces).count == 30)
    }

    /// In the panda's own colors when it counts, and in the grays when it doesn't, in every look, on one screen that stays
    /// up as the look changes and comes back. The two are the same face at the same size, so they'd share a picture if it
    /// were kept by those alone, and a picture kept for one look would show in the next.
    @Test func aFaceIsInItsColorsInEveryLook() throws {
        // The forehead, and the left ear.
        let (forehead, ear) = (CGPoint(x: 16, y: 10), CGPoint(x: 5, y: 7))
        let faces = HStack(spacing: 0) {
            MoodFace(.good, size: 32)
            MoodFace(.good, counts: false, size: 32)
        }
        let looks = Picture.Look.allCases + [.light]
        for (look, picture) in zip(looks, try Picture.each(of: faces.background(.card), width: 64, in: looks)) {
            let points: [(CGPoint, CGFloat, ColorResource, others: [ColorResource])] = [
                (forehead, 0, .pandaCream, [.lowMoodFace, .card]), (ear, 0, .pandaBlack, [.lowMood, .card]),
                (forehead, 32, .lowMoodFace, [.pandaCream, .card]), (ear, 32, .lowMood, [.pandaBlack, .card]),
            ]
            for (point, across, color, others) in points {
                let (x, y) = (Int(point.x + across) * picture.scale, Int(point.y) * picture.scale)
                #expect(picture.shows(color, x: x, y: y), "\(color), \(look)")
                for other in others {
                    #expect(!picture.shows(other, x: x, y: y), "\(other), \(look)")
                }
            }
        }
    }
}

@Suite struct CheckInSparksTests {
    /// On a card the sparks are closer to the mark, and as large.
    @Test func sparksDrawInWithoutShrinking() throws {
        let spark = try #require(CheckInSparks.places.first)
        #expect(spark.middle(spread: 1) == CGSize(width: -21.5, height: -13.5))
        #expect(spark.middle(spread: CheckInSparks.cardSpread) == CGSize(width: -13.5, height: -8.5))
    }
}

@Suite struct WeekTagTests {
    /// As drawn: 3 of room above and below words 11 high on a line 1.1 times that, and over a card 4 around words 12
    /// high. It grows with the text size, in the same proportions.
    @Test func theTagIsAsDrawnAndGrowsWithTheTextSize() {
        let height = { (size: WeekTag.Size, textSize: DynamicTypeSize) in
            UIHostingController(rootView: WeekTag("+1 this week", size: size).dynamicTypeSize(textSize))
                .sizeThatFits(in: UIView.layoutFittingExpandedSize).height
        }
        #expect(abs(height(.small, .large) - (11 * 1.1 + 2 * 3)) < 0.4)
        #expect(abs(height(.large, .large) - (12 * 1.1 + 2 * 4)) < 0.4)
        for size in [WeekTag.Size.small, .large] {
            #expect(height(size, .xxxLarge) > height(size, .large) * 1.4)
            #expect(height(size, .accessibility5) > height(size, .large) * 3)
        }
    }
}
