import SwiftUI

/// A time of day's sign, in the color it's given: a sun coming up, a sun, or a moon for the emoji that Morning, Afternoon,
/// and Evening came with, and any other emoji as itself. The emoji says which, never the name, since both are the
/// owner's. What holds it says what it is, so VoiceOver passes over it.
struct TimeOfDaySign: View, Equatable {
    let emoji: String
    let size: CGFloat

    var body: some View {
        Group {
            if let drawing = Drawing(emoji: emoji) {
                drawing.shape
            } else {
                Text(emoji)
                    .font(.system(size: size * 0.85))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    enum Drawing: CaseIterable {
        case sunrise, sun, moon

        init?(emoji: String) {
            // The same emoji may be stored with or without the mark that asks for its color form, which is part of the
            // character, so only the first scalar says which it is.
            guard emoji.count == 1 else { return nil }
            switch emoji.unicodeScalars.first {
            case "🌅": self = .sunrise
            case "\u{1F324}": self = .sun
            case "🌙": self = .moon
            default: return nil
            }
        }

        var shape: SignShape {
            switch self {
            case .sunrise: .sunrise
            case .sun: .sun
            case .moon: .moon
            }
        }
    }
}

/// A sign's outline, drawn in a box of 18: what's filled, and the lines around it.
nonisolated struct SignShape: Shape {
    static let sunrise = SignShape(
        filled: "M4 12.2a5 5 0 0 1 10 0z", lines: "M1.5 15h15M9 2.2v2.2M2.8 5.6l1.5 1.5M15.2 5.6l-1.5 1.5")
    static let sun = SignShape(
        filled: "M5 9a4 4 0 0 1 8 0a4 4 0 0 1-8 0z",
        lines: """
            M9 1.2v2M9 14.8v2M1.2 9h2M14.8 9h2M3.5 3.5l1.4 1.4M13.1 13.1l1.4 1.4M14.5 3.5l-1.4 1.4\
            M4.9 13.1l-1.4 1.4
            """)
    static let moon = SignShape(filled: "M12.3 2A7.2 7.2 0 1 0 16 12.2 6 6 0 0 1 12.3 2z")

    private let outline: Path

    private init(filled: String, lines: String? = nil) {
        var outline = Path(svg: filled)
        if let lines {
            outline.addPath(Path(svg: lines).strokedPath(StrokeStyle(lineWidth: 1.6, lineCap: .round)))
        }
        self.outline = outline
    }

    func path(in rect: CGRect) -> Path { outline.fitted(from: 18, to: rect) }
}

#Preview("Signs") {
    HStack(spacing: 24) {
        ForEach(["🌅", "🌤️", "🌙", "🍽️"], id: \.self) { TimeOfDaySign(emoji: $0, size: 57) }
    }
    .foregroundStyle(.smallText)
    .padding()
    .background(.card)
}
