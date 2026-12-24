import SwiftUI

/// A day off's mark: two Zs cut from paper, each end snipped on its diagonal's slant. Its label is in what holds it.
struct DayOffMark: View, Equatable {
    /// The side of the mark's box, the one a check mark is drawn in.
    let size: CGFloat
    /// The day off's gray, or the color of the words beside it on a fill, such as a toast's.
    var color = Color.dayOff

    var body: some View {
        PaperZs()
            .fill(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The two Zs, the second smaller and up to the right, in the middle of the largest square that fits.
nonisolated struct PaperZs: Shape {
    private static let drawn = Path(
        svg: """
            M3.4 11H12v1.9L5.6 18.7h6.8l-.8 1.9H2.6v-1.9L9 12.9H2.6z\
            M14 4h5.8v1.6l-4 3.6h4.3l-.6 1.6h-6.1V9.2l4-3.6h-4z
            """)

    func path(in rect: CGRect) -> Path { Self.drawn.fitted(from: 24, to: rect) }
}

nonisolated extension Path {
    /// A path drawn in a square box from its corner, sized to the middle of a rectangle.
    func fitted(from box: CGFloat, to rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        return applying(
            CGAffineTransform(translationX: rect.midX - side / 2, y: rect.midY - side / 2)
                .scaledBy(x: side / box, y: side / box))
    }
}
