import SwiftUI

/// What's right on the sky at the top of a habit's page: its picture, its name, which takes two lines when it
/// needs them, and its times of day. `HabitHeaderRoom` says where each of them stops.
struct HabitDetailsHeader: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let picture: String?
    let name: String
    /// "🌅 Morning, 🌙 Evening", or empty for a habit with none.
    let timesOfDay: String

    var body: some View {
        let isAccessibilitySize = dynamicTypeSize.isAccessibilitySize
        let underName = HabitHeaderRoom.underName(isAccessibilitySize: isAccessibilitySize)
        // At the accessibility sizes the picture is over the name, which then has the page's width.
        let layout =
            isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            HabitPictureMark(picture: picture, place: .page)
            VStack(alignment: .leading, spacing: HabitHeaderRoom.betweenLines) {
                HStack(spacing: 0) {
                    PageName(name: name)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    room { $0.besideName }
                }
                // Empty, it still keeps the room under the name.
                if !timesOfDay.isEmpty || underName > 0 {
                    HStack(spacing: 0) {
                        Text(timesOfDay)
                            .font(.subheadline)
                            .foregroundStyle(.skySmallText)
                            .accessibilityHidden(timesOfDay.isEmpty)
                            .frame(maxWidth: .infinity, minHeight: underName, alignment: .topLeading)
                        room { $0.besideTimesOfDay }
                    }
                }
            }
        }
        .frame(minHeight: HabitHeaderRoom.leastHeight)
        .padding(.leading, HabitHeaderRoom.side)
        .padding(.top, HabitHeaderRoom.top)
        .padding(.bottom, HabitHeaderRoom.bottom)
    }

    /// What a line leaves at its end, on a page as wide as the one it's on.
    private func room(_ beside: @escaping @Sendable (HabitHeaderRoom) -> CGFloat) -> some View {
        let hasTimesOfDay = !timesOfDay.isEmpty
        let isAccessibilitySize = dynamicTypeSize.isAccessibilitySize
        return Color.clear
            .frame(height: 0)
            .containerRelativeFrame(.horizontal) { width, _ in
                beside(
                    HabitHeaderRoom(
                        width: width, hasTimesOfDay: hasTimesOfDay, isAccessibilitySize: isAccessibilitySize))
            }
    }
}

/// The habit's name, set smaller when it would take more than two lines: by as little as fits, and to three quarters of
/// its size at the least. One that's too long even so takes the lines it needs at that size, so it's never cut short. At
/// the accessibility sizes it's always whole, since being large is what they're for.
private struct PageName: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @TextScale(.title) private var scale

    let name: String

    private static let shares: [CGFloat] = [1, 0.95, 0.9, 0.85, 0.8, 0.75]
    /// Room for two lines at the full size and not for three at the smallest: 2.37 and 2.67 times its size.
    private static let room: CGFloat = 2.5

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            text(share: 1)
        } else {
            RoomAtMost(height: TitleStyle.page.size * scale * Self.room) {
                ViewThatFits(in: .vertical) {
                    ForEach(Self.shares, id: \.self) { text(share: $0) }
                }
            }
        }
    }

    private func text(share: CGFloat) -> some View {
        Text(name)
            .titleStyle(.page, share: share)
            .foregroundStyle(.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Offers a view this much height to fit in, whatever there is, and is as large as the view turns out.
nonisolated private struct RoomAtMost: Layout {
    let height: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: height)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: height))
    }
}

/// The room around the words at the top of a habit's page, in points from the side of the phone, and how far down they
/// put the sky's horizon. The sun or moon is at the right, where words across it can't be read in dark, and the panda
/// looks over the first card there.
struct HabitHeaderRoom: Equatable {
    /// To the panda, which stands as high as the times of day do, or a name that has none under it.
    static let besidePanda = HabitPagePanda.side + HabitPagePanda.width
    static let side: CGFloat = 20
    static let top: CGFloat = 4
    static let bottom: CGFloat = 10
    static let betweenLines: CGFloat = 3
    /// The name and its times of day at the default text size, each on one line.
    static let leastHeight: CGFloat = 56

    /// At the end of the name's lines, and of the times of day's.
    let besideName: CGFloat
    let besideTimesOfDay: CGFloat

    /// `width` is the page's.
    init(width: CGFloat, hasTimesOfDay: Bool, isAccessibilitySize: Bool) {
        let besideSun = Self.besideSun(width: width)
        if isAccessibilitySize {
            // A long word needs the page's width, so the name is kept over the sun, not beside it. The panda isn't there.
            besideName = Self.side
            besideTimesOfDay = besideSun
        } else {
            let besideBoth = max(besideSun, Self.besidePanda)
            besideName = hasTimesOfDay ? besideSun : besideBoth
            besideTimesOfDay = besideBoth
        }
    }

    /// To the sun, and past it: 80 on a page 402 wide. The sky puts the sun in proportion to the width, and draws it the
    /// same size on every one.
    static func besideSun(width: CGFloat) -> CGFloat {
        let sun = SkyScreen.habit.sun(at: .evening).x
        return (SkyShapes.width - sun) * width / SkyShapes.width + 24
    }

    /// What's under the name is at least this high: at the accessibility sizes, as high as the sun is over the horizon,
    /// so the name is over it.
    static func underName(isAccessibilitySize: Bool) -> CGFloat {
        isAccessibilitySize ? 44 : 0
    }

    /// How far below the top bar the sky's horizon is, for words this high with the room around them: on the first
    /// card's top edge. Nil where the sky was drawn, for words that fit there, and before they're measured.
    static func horizon(headerHeight: CGFloat) -> CGFloat? {
        headerHeight > SkyScreen.habit.horizon + 0.5 ? headerHeight : nil
    }
}

/// The panda that looks over the first card on a habit's page, behind it, so the card's top edge cuts it.
struct HabitPagePanda: View {
    static let width: CGFloat = 76
    /// From the side of the phone, 22 in from the card's own side.
    static let side = HabitDetailsView.margin + 22
    /// How far below the card's top edge it goes.
    static let overlap: CGFloat = 2

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The words over the card need its room at the accessibility sizes.
        if !dynamicTypeSize.isAccessibilitySize {
            Panda(.peeking, width: Self.width)
                .padding(.trailing, Self.side - HabitDetailsView.margin)
                // Standing on the card's top edge, then a little under it.
                .frame(height: 0, alignment: .bottom)
                .offset(y: Self.overlap)
        }
    }
}

#Preview("A habit's name on its page") {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            HabitDetailsHeader(picture: "🎯", name: "Deep work block", timesOfDay: "🌤️ Afternoon")
            HabitDetailsHeader(
                picture: "🎸", name: "Practice guitar for twenty minutes", timesOfDay: "🌅 Morning, 🌙 Evening")
            HabitDetailsHeader(picture: nil, name: "Inbox zero", timesOfDay: "")
            HabitDetailsHeader(picture: nil, name: "Clear the whole inbox before lunch", timesOfDay: "")
        }
        .background(.page)
    }
    .fontDesign(.rounded)
}
