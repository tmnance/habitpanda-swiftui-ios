import SwiftUI

/// The panda, cut from paper, in the poses the app shows it in. It's decoration, so VoiceOver passes over it and a touch
/// goes through it. A pose is one layer, drawn again only when its width or the color scheme changes: to have it pop or
/// bob, scale or move the whole view.
struct Panda: View, Equatable {
    enum Pose: CaseIterable {
        /// Its face alone, beside the app's name. As high as it's wide.
        case face
        /// Lying with its chin on its paws, over today's column. Two thirds as high as wide, flat at the bottom, which
        /// goes on the edge it rests on.
        case resting
        /// Its eyes and paws over an edge, such as a card's. Half as high as wide, flat at the bottom: put it behind the
        /// card, a little past the card's edge, so that edge cuts it.
        case peeking
        /// Standing, with an arm out toward the words on its left. A sixth higher than wide.
        case standing
        /// Arms up, with confetti and its bird in the air, for a check-in just made. A seventh higher than wide.
        case cheering
    }

    let pose: Pose
    let width: CGFloat

    init(_ pose: Pose, width: CGFloat) {
        self.pose = pose
        self.width = width
    }

    var body: some View {
        let drawing = CutPaper.panda(pose)
        Canvas { context, _ in
            drawing.draw(in: &context, width: width, colors: .panda)
        }
        .padding(-drawing.margin(atWidth: width))
        .frame(width: width, height: drawing.height(atWidth: width))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - The drawings

nonisolated extension CutPaper {
    static func panda(_ pose: Panda.Pose) -> CutPaper {
        switch pose {
        case .face: face
        case .resting: resting
        case .peeking: peeking
        case .standing: standing
        case .cheering: cheering
        }
    }

    private static let face = CutPaper(
        32, 32,
        PandaParts.ears, PandaParts.head(), PandaParts.blush, PandaParts.eyes(turn: 22), PandaParts.nose(),
        PandaParts.smile)

    private static let resting = CutPaper(
        96, 64,
        .cut(.cream, "M38 64C36 44 50 27 67 27C83 27 93 41 93 64", edge: 1.5),
        .cut(.black, "M74 64C74 56 79 52 85 52C91 52 95 57 95 64Z"),
        .cut(.black, "M30 64C30 46 40 36 52 36C62 36 68 46 66 64Z"),
        .group(
            5, 16.4, turn: -5, about: CGPoint(x: 25.92, y: 30.78), scale: 1.62,
            PandaParts.ears, PandaParts.head(edge: 0.93), PandaParts.blush,
            PandaParts.eyes(turn: 22, lightAt: 11.6, 21.4, 16.8), PandaParts.nose(), PandaParts.smile),
        .cut(.black, "M3 64C3 58.5 7 55.5 12.5 55.5C18 55.5 22 58.5 22 64Z"),
        .cut(.black, "M40 64C40 58.5 44 55.5 49.5 55.5C55 55.5 59 58.5 59 64Z"),
        .group(70, 27.6, scale: 0.95, PandaParts.bird))

    private static let peeking = CutPaper(
        96, 48,
        .oval(.black, 27.6, 18.4, 9.2, 8.8), .oval(.black, 68.4, 18.4, 9.2, 8.8),
        .cut(.cream, "M20.2 48C19.2 26.5 31 12.6 48 12.6C65 12.6 76.8 26.5 75.8 48", edge: 1.4),
        .oval(.black, 36.4, 35.6, 5.8, 7.7, turn: 22), .oval(.black, 59.6, 35.6, 5.8, 7.7, turn: -22),
        .dot(.cream, 37.2, 37.4, 2.1), .dot(.cream, 58.8, 37.4, 2.1),
        .oval(.black, 48, 43.2, 3.7, 2.6),
        .cut(.black, "M5.5 48C5.5 41.5 9.5 38 15 38C20.5 38 24.5 41.5 24.5 48Z"),
        .cut(.black, "M71.5 48C71.5 41.5 75.5 38 81 38C86.5 38 90.5 41.5 90.5 48Z"),
        .group(49, 13.2, scale: 0.95, mirrored: true, PandaParts.bird))

    private static let standing = CutPaper(
        120, 140,
        .cut(.black, "M52.61 75.8L17.93 67.72A8.5 8.5 0 0 0 12.71 83.84L45.55 97.61A11.5 11.5 0 1 0 52.61 75.8Z"),
        .cut(.black, "M36 138C36 127 42 121 50 121C58 121 63 127 63 138Z"),
        .cut(.black, "M68 138C68 127 73 121 81 121C89 121 95 127 95 138Z"),
        .cut(
            .cream, "M66 66C84 66 95 84 95 104C95 123 83 131 65 131C47 131 37 123 37 104C37 84 48 66 66 66Z", edge: 1.5),
        .cut(.black, "M41 87C44 74 53 66 66 66C79 66 88 74 91.5 87C83 92 49 92 41 87Z"),
        .cut(.black, "M74.35 83.65L66.13 103.79A8.5 8.5 0 0 0 80.71 112.22L94.07 95.07A11.5 11.5 0 1 0 74.35 83.65Z"),
        // Its head is turned to its arm, so the far ear, eye, and cheek are a little smaller.
        .group(
            24, 17, turn: -3, about: CGPoint(x: 36, y: 42.75), scale: 2.25,
            .oval(.black, 7.4, 8.9, 3.9, 4), .oval(.black, 24.6, 8.2, 4.4, 4.2), PandaParts.head(edge: 0.67),
            .dot(.blush, 5.6, 22.6, 1.7, opacity: 0.9), .dot(.blush, 21.6, 22.8, 1.9, opacity: 0.9),
            .oval(.black, 7.6, 18, 2.2, 3.5, turn: 18), .oval(.black, 17.6, 18, 2.7, 3.6, turn: -22),
            .dot(.cream, 6.9, 17.5, 0.95), .dot(.cream, 16.5, 17.5, 1),
            .oval(.black, 12, 21, 1.7, 1.25), .line("M10 23.7Q12.2 25.8 14.4 23.7", 1.4)),
        .group(62, 31.6, scale: 1.05, PandaParts.bird))

    private static let cheering = CutPaper(
        140, 160,
        // Its shadow, on what it stands on.
        .oval(.black, 70, 154, 30, 3.6, opacity: 0.13),
        .cut(.black, "M60.77 87.06L31.08 51.29A10.5 10.5 0 0 0 14.01 63.42L38.01 103.23A14 14 0 1 0 60.77 87.06Z"),
        .cut(.black, "M102.57 102.17L124.43 57.63A10.5 10.5 0 0 0 106.32 47.1L78.42 88.13A14 14 0 1 0 102.57 102.17Z"),
        .oval(.black, 47, 134, 11.5, 14, turn: 32), .oval(.black, 93, 134, 11.5, 14, turn: -32),
        .cut(
            .cream, "M70 80C90 80 101 96 101 113C101 129 89 137 70 137C51 137 39 129 39 113C39 96 50 80 70 80Z",
            edge: 1.5),
        .cut(.black, "M43.5 98C47 86 57 80 70 80C83 80 93 86 96.5 98C88 103 52 103 43.5 98Z"),
        .group(
            30.8, 21, turn: -6, about: CGPoint(x: 39.2, y: 46.55), scale: 2.45,
            PandaParts.raisedEars, PandaParts.head(edge: 0.61), PandaParts.blush, PandaParts.laughingEyes,
            PandaParts.nose(20.5), .cut(.black, "M11.6 22.7Q16 23.7 20.4 22.7Q20.2 27.5 16 27.5Q11.8 27.5 11.6 22.7Z"),
            .oval(.blush, 16, 26.4, 2.1, 1)),
        .dot(.confetti, 24, 24, 2.6), .dot(.confetti, 96, 12, 2), .dot(.confetti, 128, 84, 2.2),
        .dot(.confetti, 10, 88, 1.8),
        .group(118, 26, scale: 1.25, PandaParts.flyingBird))
}

/// What the panda's poses and its mood faces share, in the face's box, 32 square. The bird is about its feet.
nonisolated enum PandaParts {
    static let ears: CutPieces = ears(9.5, 8.7, 4.3, 4.1)
    static let raisedEars: CutPieces = ears(10.1, 7.9, 4.3, 4.3)

    /// Both ears, by how far out from the face's middle each is, how far down, and how far it reaches each way.
    static func ears(
        _ out: CGFloat, _ y: CGFloat, _ across: CGFloat, _ down: CGFloat, turn: Double = 0
    ) -> CutPieces {
        .oval(.black, 16 - out, y, across, down, turn: turn) + .oval(.black, 16 + out, y, across, down, turn: -turn)
    }

    static func head(edge: CGFloat = 1.1) -> CutPieces {
        .cut(
            .cream,
            """
            M16.1 6C23.9 6.1 29.3 11.8 29.2 18.7C29.1 24.9 23.5 28.3 15.9 28.2C8.3 28.1 2.8 24.7 2.8 18.4\
            C2.8 11.5 8.3 5.9 16.1 6Z
            """, edge: edge)
    }

    static let blush: CutPieces =
        .dot(.blush, 6.9, 22.6, 1.9, opacity: 0.9) + .dot(.blush, 25.1, 22.6, 1.9, opacity: 0.9)

    /// The dark patches, leaning together at the top by `turn`, and the light in each eye: where it is says where the
    /// panda looks.
    static func eyes(
        turn: Double, lightAt left: CGFloat = 11.1, _ right: CGFloat = 20.9, _ y: CGFloat = 17.3
    ) -> CutPieces {
        .oval(.black, 10.6, 18, 2.7, 3.6, turn: turn) + .oval(.black, 21.4, 18, 2.7, 3.6, turn: -turn)
            + .dot(.cream, left, y, 1) + .dot(.cream, right, y, 1)
    }

    static let laughingEyes: CutPieces = .line("M8.2 18.8Q10.6 13.6 13.1 18.4M18.9 18.4Q21.4 13.6 23.8 18.8", 3.05)

    static func nose(_ y: CGFloat = 21) -> CutPieces { .oval(.black, 16, y, 1.75, 1.25) }

    static let smile: CutPieces = .line("M13.7 23.7Q16 25.9 18.3 23.7", 1.4)

    /// The little red bird, standing.
    static let bird: CutPieces =
        .line("M-1.4 -1.2V0M1 -1.2V0", 0.8) + birdsBody
        + .cut(.black, "M-1.2 -6.2C0.6 -7.2 3 -6.4 4.6 -3.8C2.4 -3 0 -3.6 -1.2 -6.2Z", opacity: 0.2) + birdsFace

    /// The bird with a wing up.
    static let flyingBird: CutPieces =
        birdsBody + .cut(.bird, raisedWing) + .cut(.black, raisedWing, opacity: 0.18) + birdsFace

    private static let raisedWing = "M-0.6 -6.4C0.4 -11 3 -14 6.6 -15C6.4 -11 4.8 -7.6 2.6 -5.2Z"

    private static let birdsBody: CutPieces = .cut(
        .bird,
        """
        M-5.4 -5.6C-5.4 -8.6 -3.2 -10.4 -0.6 -10.4C2.6 -10.4 4.4 -7.6 6.6 -4.2L8.6 -1.8L4.4 -2.4\
        C3.2 -1.4 1.6 -1 -0.4 -1C-3.4 -1 -5.4 -2.8 -5.4 -5.6Z
        """)

    private static let birdsFace: CutPieces =
        .cut(.black, "M-5.2 -7.4L-8.4 -6.3L-5.3 -5.2Z") + .dot(.black, -2.7, -7.5, 0.8)
}
