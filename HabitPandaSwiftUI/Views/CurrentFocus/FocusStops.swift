import SwiftUI

/// What's at the top of Current Focus, on the sky: today's times of day as stops on a line, with the one the walk is at
/// larger, over its name and how many habits are left in it. With no stops it's the name and the count alone, which is
/// how the accessibility sizes show yesterday, since the top bar's text stops growing there. At those sizes the name and
/// the count are under the signs, across the page, and the other stops' names give them their room.
///
/// It starts as high as the top bar's title is, so the first card starts `SkyScreen.currentFocus`'s horizon under the
/// bar at the default text size. A finished stop is a button, which makes its time of day the one the walk is at again.
/// The one it's at and those ahead aren't: only finishing moves the day on.
struct FocusTop: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let stops: [CurrentFocusPlan.Stop]
    /// The time of day's name, or "Yesterday", for the accessibility sizes. Nil once every one is finished.
    let title: String?
    let count: String
    /// What VoiceOver reads, as one heading, before the finished stops.
    let spoken: String
    let place: StopsPlace
    let goBack: (CurrentFocusPlan.Stop) -> Void

    /// Whether it stays put while the list scrolls under it. At the accessibility sizes it would leave the list too little
    /// of the screen, so there it scrolls with the page.
    static func stays(at size: DynamicTypeSize) -> Bool { !size.isAccessibilitySize }

    /// How far above the top bar's lower edge it starts, over the bar, whose title only shows once this has scrolled
    /// away.
    static let rise: CGFloat = 55
    /// A line of the count under the name.
    fileprivate static let countHeight: CGFloat = 16

    /// How far under the top bar the time of day's name ends, over its count, before the page scrolls. Once every time of
    /// day is finished there's neither, and it's where the stops' own names end.
    static func nameBottom(height: CGFloat, hasCount: Bool, countScale: CGFloat) -> CGFloat {
        height - (hasCount ? countHeight * countScale : 0) - rise
    }

    /// How the stops are laid out at a text size: without their names at the accessibility sizes.
    static func layout(_ stops: [CurrentFocusPlan.Stop], at size: DynamicTypeSize) -> StopsLayout {
        StopsLayout(
            standings: stops.map(\.standing), scale: FocusMetrics(size).stopScale, isNamed: !size.isAccessibilitySize)
    }

    /// The dots to the stops ahead, darker than a control's border, since they're right on the sky.
    static let dots: Color = .smallText

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 6) {
            if !stops.isEmpty {
                StopsRow(stops: stops, count: count, place: place, goBack: goBack)
            }
            if isStacked, let title {
                NowWords(name: title, count: count)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
            }
        }
        .background {
            Color.clear
                .accessibilityElement()
                .accessibilityLabel(spoken)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("focusTop")
                .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
    }
}

/// The name of the time of day the walk is at, and how many habits are left in it.
private struct NowWords: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @TextScale(.body) private var titleScale
    @TextScale(.footnote) private var countScale

    let name: String
    let count: String

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        VStack(alignment: isStacked ? .leading : .center, spacing: 0) {
            Text(name)
                .titleStyle(.bar)
                .foregroundStyle(.text)
                .frame(minHeight: 22 * titleScale)
            Text(count)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.skySmallText)
                .frame(minHeight: FocusTop.countHeight * countScale)
        }
        .multilineTextAlignment(isStacked ? .leading : .center)
    }
}

/// The stops, each with its name under it, and the line between them: solid behind the walk, and dotted ahead of it. For
/// VoiceOver the finished ones are buttons. A finger's are in front of the screen (`StopTaps`).
private struct StopsRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let stops: [CurrentFocusPlan.Stop]
    let count: String
    let place: StopsPlace
    let goBack: (CurrentFocusPlan.Stop) -> Void

    var body: some View {
        let layout = FocusTop.layout(stops, at: dynamicTypeSize)
        layout {
            ForEach(stops) { stop in
                StopSign(stop: stop, scale: layout.scale)
                if layout.isNamed {
                    if stop.standing == .here {
                        NowWords(name: stop.name, count: count)
                    } else {
                        Text(stop.name)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.skySmallText)
                            .multilineTextAlignment(.center)
                    }
                }
            }
        }
        .background {
            ForEach(Array(stops.dropLast().enumerated()), id: \.element.id) { index, stop in
                StopLine(layout: layout, index: index, isDotted: stop.standing != .finished)
            }
        }
        .accessibilityHidden(true)
        .background {
            GeometryReader { row in
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    if stop.standing == .finished {
                        let button = layout.button(index, in: row.size)
                        Color.clear
                            .frame(width: button.width, height: button.height)
                            .offset(x: button.minX, y: button.minY)
                            .accessibilityElement()
                            .accessibilityLabel(stop.name)
                            .accessibilityValue("Finished")
                            .accessibilityHint("Goes back to this time of day")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { goBack(stop) }
                    }
                }
            }
        }
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            place.row = $0
        }
    }
}

/// Where the stops' row is on the screen. A class, so only what a finger taps on them is drawn again as they scroll.
@Observable
final class StopsPlace {
    var row = CGRect.zero
}

/// What a finger taps for the finished stops, each a button as wide as its name's room and as high as the row, with a
/// control's fill over the disc while it's pressed. It goes in front of the screen's navigation stack: the stops are over
/// the top bar, which takes every tap on it, also where it's empty. VoiceOver has the stops themselves.
struct StopTaps: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let stops: [CurrentFocusPlan.Stop]
    let place: StopsPlace
    let goBack: (CurrentFocusPlan.Stop) -> Void

    var body: some View {
        let layout = FocusTop.layout(stops, at: dynamicTypeSize)
        let row = place.row
        GeometryReader { screen in
            let origin = screen.frame(in: .global).origin
            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                if stop.standing == .finished {
                    let button = layout.button(index, in: row.size)
                    Button {
                        goBack(stop)
                    } label: {
                        Color.clear
                    }
                    .buttonStyle(
                        Style(disc: layout.disc(index, in: row.size).offsetBy(dx: -button.minX, dy: -button.minY))
                    )
                    .frame(width: button.width, height: button.height)
                    .offset(x: row.minX - origin.x + button.minX, y: row.minY - origin.y + button.minY)
                    .accessibilityHidden(true)
                }
            }
        }
    }

    private struct Style: ButtonStyle {
        /// Where the disc is in the button.
        let disc: CGRect

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .overlay(alignment: .topLeading) {
                    if configuration.isPressed {
                        Circle()
                            .fill(Color.controlFill)
                            .frame(width: disc.width + 12, height: disc.height + 12)
                            .offset(x: disc.minX - 6, y: disc.minY - 6)
                    }
                }
                .contentShape(.rect)
        }
    }
}

/// A stop's disc: filled for the one the walk is at, with a halo; tinted, with a small check, once it's finished; and
/// outlined while it's still ahead.
private struct StopSign: View {
    let stop: CurrentFocusPlan.Stop
    let scale: CGFloat

    var body: some View {
        let isNow = stop.standing == .here
        TimeOfDaySign(emoji: stop.emoji, size: (isNow ? 23 : 19) * scale)
            .foregroundStyle(signColor)
            .frame(width: 2 * StopsLayout.radius(isNow) * scale, height: 2 * StopsLayout.radius(isNow) * scale)
            .background(fill, in: .circle)
            .overlay {
                if stop.standing == .ahead {
                    Circle().strokeBorder(.controlBorder, lineWidth: 1.5)
                }
            }
            .background {
                if isNow {
                    Circle().fill(Color.mainButton.opacity(0.22)).padding(-StopsLayout.halo * scale)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if stop.standing == .finished {
                    FinishedMark(size: 16 * scale)
                        .offset(x: 5 * scale, y: 4 * scale)
                }
            }
    }

    private var signColor: Color {
        switch stop.standing {
        case .finished: .accent
        case .here: .onMainButton
        case .ahead: .smallText
        }
    }

    private var fill: Color {
        switch stop.standing {
        case .finished: .tintedFill
        case .here: .mainButton
        case .ahead: .card
        }
    }
}

/// The small done mark on a finished stop, with an edge in the page's color.
private struct FinishedMark: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.45, weight: .heavy))
            .foregroundStyle(.onDoneFilled)
            .frame(width: size, height: size)
            .background(.doneFilled, in: .circle.inset(by: size * 0.05))
            .overlay { Circle().strokeBorder(.page, lineWidth: 1.5 * size / 16) }
    }
}

/// The line from a stop to the next. The dots are as far apart as they're wide, from one end to the other.
private struct StopLine: View {
    let layout: StopsLayout
    let index: Int
    let isDotted: Bool

    var body: some View {
        Track(layout: layout, index: index, isDotted: isDotted)
            .fill(isDotted ? FocusTop.dots : .doneDrawn)
    }

    nonisolated private struct Track: Shape {
        let layout: StopsLayout
        let index: Int
        let isDotted: Bool

        func path(in rect: CGRect) -> Path {
            let line = layout.places(width: rect.width).lines[index]
            let thickness = 3 * layout.scale
            let from = line.lowerBound + thickness / 2
            let length = line.upperBound - thickness / 2 - from
            guard length > 0 else { return Path() }
            var path = Path()
            path.move(to: CGPoint(x: from, y: layout.line))
            path.addLine(to: CGPoint(x: from + length, y: layout.line))
            guard isDotted else {
                return path.strokedPath(StrokeStyle(lineWidth: thickness, lineCap: .round))
            }
            let steps = max(1, (length / (2 * thickness)).rounded())
            // A little past the end, so rounding can't lose the last dot.
            path.addLine(to: CGPoint(x: from + length + 0.01, y: layout.line))
            return path.strokedPath(StrokeStyle(lineWidth: thickness, lineCap: .round, dash: [0, length / steps]))
        }
    }
}

/// Lays the stops out across the screen (`StopPlaces`): each one's disc on the line, and its name, when it has one, under
/// it. A name that would pass the side of the screen, or another's, moves over, and goes on to another line if it must.
nonisolated struct StopsLayout: Layout {
    let standings: [CurrentFocusPlan.Stop.Standing]
    let scale: CGFloat
    /// Whether each disc is followed by its name.
    let isNamed: Bool

    /// A disc's, as drawn, and the halo around the one the walk is at.
    static func radius(_ isNow: Bool) -> CGFloat { isNow ? 20 : 17 }
    static let halo: CGFloat = 4

    /// How far down the line is: across the middle of the largest disc.
    var line: CGFloat { Self.radius(true) * scale }

    func places(width: CGFloat) -> StopPlaces {
        StopPlaces(
            width: width,
            radii: standings.map { ($0 == .here ? Self.radius(true) + Self.halo : Self.radius(false)) * scale },
            now: standings.firstIndex(of: .here))
    }

    /// Where a stop's name starts, down from the top.
    func nameTop(_ index: Int) -> CGFloat {
        let isNow = standings[index] == .here
        return line + Self.radius(isNow) * scale + (isNow ? 6 : 7)
    }

    /// A stop's disc, in a row this wide.
    func disc(_ index: Int, in row: CGSize) -> CGRect {
        let radius = Self.radius(standings[index] == .here) * scale
        let middle = places(width: row.width).middles[index]
        return CGRect(x: middle - radius, y: line - radius, width: 2 * radius, height: 2 * radius)
    }

    /// What a finger can tap for a stop in a row this large: its name's room across, and the row's height, which is never
    /// under what a finger needs.
    func button(_ index: Int, in row: CGSize) -> CGRect {
        let room = places(width: row.width).rooms[index]
        return CGRect(
            x: room.lowerBound, y: 0, width: room.upperBound - room.lowerBound,
            height: max(row.height, Constants.minTappableDimension))
    }

    private func name(_ index: Int, of subviews: Subviews, in places: StopPlaces) -> (view: LayoutSubview, size: CGSize)
    {
        let view = subviews[2 * index + 1]
        let room = places.rooms[index]
        let proposal = ProposedViewSize(width: room.upperBound - room.lowerBound, height: nil)
        return (view, view.sizeThatFits(proposal))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 402, height: 0)).width
        // The same height with every stop finished as with one of them larger, so what's under them stays put.
        var height = 2 * line
        if isNamed {
            let places = places(width: width)
            for index in standings.indices {
                height = max(height, nameTop(index) + name(index, of: subviews, in: places).size.height)
            }
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let places = places(width: bounds.width)
        for index in standings.indices {
            let sign = subviews[isNamed ? 2 * index : index]
            sign.place(
                at: CGPoint(x: bounds.minX + places.middles[index], y: bounds.minY + line), anchor: .center,
                proposal: .unspecified)
            guard isNamed else { continue }
            let (view, size) = name(index, of: subviews, in: places)
            view.place(
                at: CGPoint(
                    x: bounds.minX + places.start(ofName: index, width: size.width), y: bounds.minY + nameTop(index)),
                proposal: ProposedViewSize(size))
        }
    }
}
