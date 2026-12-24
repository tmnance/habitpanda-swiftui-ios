import SwiftUI

/// The sparks around the mark of a check-in just made, gold and the color of a check-in by turns. Put it over the mark as
/// an overlay: it takes no room, and draws past the mark. `Spark` and `places` are its parts, for sparks that move.
struct CheckInSparks: View, Equatable {
    /// One spark, as drawn at the default text size: its box's corner from the mark's middle, and its box's side.
    nonisolated struct Place: Equatable, Identifiable {
        let id: Int
        fileprivate let x, y: CGFloat
        let isGold: Bool
        let size: CGFloat

        /// The spark's middle from the mark's, spread out or drawn in without a change in the spark's own size.
        func middle(spread: CGFloat) -> CGSize {
            CGSize(width: (x * spread).rounded() + size / 2, height: (y * spread).rounded() + size / 2)
        }
    }

    nonisolated static let places = [
        Place(id: 0, x: -27, y: -19, isGold: true, size: 11), Place(id: 1, x: -33, y: 5, isGold: false, size: 8),
        Place(id: 2, x: -12, y: -29, isGold: false, size: 9), Place(id: 3, x: 9, y: -27, isGold: true, size: 8),
        Place(id: 4, x: -23, y: 24, isGold: true, size: 9), Place(id: 5, x: 4, y: 27, isGold: false, size: 8),
    ]

    /// Around today's ring on a card, where there's less room than in the grid.
    static let cardSpread: CGFloat = 0.72

    /// How far below the mark's middle they reach, at the default text size.
    static func depth(spread: CGFloat) -> CGFloat {
        places.map { $0.middle(spread: spread).height + $0.size / 2 }.max() ?? 0
    }

    /// How far out the sparks are: 1 on the grid.
    var spread: CGFloat = 1
    /// How much larger than at the default text size everything is.
    var scale: CGFloat = 1

    var body: some View {
        ZStack {
            ForEach(Self.places) { place in
                let middle = place.middle(spread: spread)
                Spark()
                    .fill(place.isGold ? Color.priority : Color.doneDrawn)
                    .frame(width: place.size * scale, height: place.size * scale)
                    .offset(x: middle.width * scale, y: middle.height * scale)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A spark: four points, with sides that curve in.
nonisolated struct Spark: Shape {
    private static let drawn = Path(
        svg: "M12 1c1 6 4 9 10 11-6 2-9 5-10 11-1-6-4-9-10-11 6-2 9-5 10-11z")

    func path(in rect: CGRect) -> Path { Self.drawn.fitted(from: 24, to: rect) }
}

/// What a check-in just added to the week, such as "+1 this week", on a small tag stuck on at a slant. It grows with the
/// text size.
struct WeekTag: View {
    enum Size {
        /// In a habit's line on the grid.
        case small
        /// Over the corner of a card, lifted off it by a shadow.
        case large
    }

    private let words: String
    private let size: Size
    @TextScale private var scale: CGFloat

    init(_ words: String, size: Size) {
        self.words = words
        self.size = size
        _scale = TextScale(Self.textStyle(size))
    }

    private static func textStyle(_ size: Size) -> Font.TextStyle { size == .large ? .caption : .caption2 }

    var body: some View {
        let isLarge = size == .large
        Text(words)
            .font(.system(Self.textStyle(size), weight: .heavy))
            .lineHeight(.multiple(factor: 1.1))
            .foregroundStyle(.onDoneFilled)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, (isLarge ? 8 : 7) * scale)
            .padding(.vertical, (isLarge ? 4 : 3) * scale)
            .background(.doneFilled, in: .rect(cornerRadius: 8 * scale))
            .compositingGroup()
            .shadow(color: isLarge ? Theme.tagShadow : .clear, radius: 3, y: 2)
            .rotationEffect(.degrees(-3))
    }
}
