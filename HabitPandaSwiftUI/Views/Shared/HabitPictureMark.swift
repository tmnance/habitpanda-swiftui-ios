import SwiftUI

/// A habit's picture: an emoji in front of its name, with no tile behind it, and the room after it. Put it first in an
/// `HStack` with no spacing of its own. On a list, a habit with no picture keeps the picture's room, so every name starts
/// on one line; where a habit is alone, the name moves over. It grows with the text, and at the accessibility sizes it's
/// no larger than the body text. VoiceOver reads the name without it.
struct HabitPictureMark: View {
    /// Where a picture is drawn, which says its size at the default text size and the room after it.
    enum Place: Equatable, CaseIterable {
        /// A habit's line on All Habits.
        case grid
        /// The same with nine habits or more, where the lines are closer.
        case gridCloser
        /// Reorder Habits, and the habits set aside.
        case reorder
        case currentFocus
        /// Over a day's options, in front of the name and the date.
        case dayOptions
        /// On a habit's page, in front of the name and its times of day.
        case page

        /// The emoji's size at the default text size.
        nonisolated var size: CGFloat {
            switch self {
            case .grid, .reorder: 18
            case .gridCloser: 17
            case .currentFocus: 26
            case .dayOptions: 30
            case .page: 34
            }
        }

        /// The room between the picture and the name at the default text size.
        nonisolated var roomAfter: CGFloat {
            switch self {
            case .grid, .gridCloser, .reorder: 7
            case .dayOptions: 10
            case .currentFocus, .page: 12
            }
        }

        /// Whether a habit with no picture keeps the picture's room: on the lists, where names line up.
        nonisolated var keepsRoom: Bool {
            switch self {
            case .grid, .gridCloser, .reorder, .currentFocus: true
            case .dayOptions, .page: false
            }
        }
    }

    /// The emoji, or nil for a habit with none.
    let picture: String?
    let place: Place

    /// The body text's size at the default text size, which the picture keeps its proportion to.
    nonisolated static let bodySize: CGFloat = 17
    /// An emoji is about this much wider than its size, so the room is the same with a picture and without.
    nonisolated static let widthShare: CGFloat = 1.2

    /// A hundred points scaled as body text is, since a scaled small size is rounded to a third of a point.
    @ScaledMetric(relativeTo: .body) private var hundred: CGFloat = 100
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if picture != nil || place.keepsRoom {
            let scale = hundred / 100
            let size = Self.size(in: place, scale: scale, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
            Text(picture ?? "")
                .font(.system(size: size))
                .lineLimit(1)
                .fixedSize()
                .frame(width: size * Self.widthShare)
                .padding(.trailing, place.roomAfter * scale)
                .accessibilityHidden(true)
        }
    }

    /// The emoji's size with the body text `scale` times its default size: in proportion to the words beside it, and at
    /// the accessibility sizes no larger than the body text, so it doesn't push the name off its line.
    nonisolated static func size(in place: Place, scale: CGFloat, isAccessibilitySize: Bool) -> CGFloat {
        let grown = place.size * scale
        return isAccessibilitySize ? min(grown, bodySize * scale) : grown
    }
}

#Preview("A habit's picture") {
    VStack(alignment: .leading, spacing: 12) {
        ForEach(HabitPictureMark.Place.allCases, id: \.self) { place in
            HStack(spacing: 0) {
                HabitPictureMark(picture: "🎸", place: place)
                Text("Practice guitar")
            }
            HStack(spacing: 0) {
                HabitPictureMark(picture: nil, place: place)
                Text("Inbox zero")
            }
        }
    }
    .padding()
    .background(.card)
}
