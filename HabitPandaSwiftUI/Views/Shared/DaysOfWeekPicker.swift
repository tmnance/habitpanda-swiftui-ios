import SwiftUI

/// Chooses days, in a form's card: Every Day, Weekdays, and Weekends, then the seven days. At the accessibility text
/// sizes each day is a row with its whole name and a check, since its short name no longer fits a chip.
struct DaysOfWeekPicker: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var days: Set<DayOfWeek.Day>

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 0) {
                presets
                    .padding(.horizontal, FormRowMetrics.inset)
                    .padding(.vertical, 12)
                ForEach(DayOfWeek.Day.allCases, id: \.self) { day in
                    RowDivider()
                    Toggle(day.name, isOn: $days[contains: day])
                        .toggleStyle(CheckRowToggleStyle())
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                presets
                    .padding(.horizontal, FormRowMetrics.inset)
                // Seven on a line when they fit, 8 apart, or four and three. At about the default text size they come
                // closer where that's all it takes, and on the narrowest phones they start before the rows' words do.
                let canBeCloser = dynamicTypeSize <= .xLarge
                ViewThatFits(in: .horizontal) {
                    sevenDays(closest: canBeCloser ? 3 : ChipFlow.spacing)
                        .padding(.horizontal, FormRowMetrics.inset)
                    sevenDays(closest: canBeCloser ? 4 : ChipFlow.spacing)
                        .padding(.horizontal, 3)
                    Grid(horizontalSpacing: ChipFlow.spacing, verticalSpacing: ChipFlow.spacing) {
                        GridRow { ForEach(DayOfWeek.Day.allCases.prefix(4), id: \.self, content: chip) }
                        GridRow { ForEach(DayOfWeek.Day.allCases.dropFirst(4), id: \.self, content: chip) }
                    }
                    .padding(.horizontal, FormRowMetrics.inset)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 12)
        }
    }

    private var presets: some View {
        ChipFlow {
            ForEach(DayOfWeek.WeekSubset.allCases, id: \.self) { subset in
                Toggle(subset.name, isOn: $days[isExactly: subset.days])
                    .toggleStyle(.chip)
            }
        }
    }

    private func sevenDays(closest: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(DayOfWeek.Day.allCases, id: \.self) { day in
                if day != .sun {
                    Spacer(minLength: closest)
                        .frame(maxWidth: ChipFlow.spacing)
                }
                chip(day).fixedSize()
            }
        }
    }

    private func chip(_ day: DayOfWeek.Day) -> some View {
        Toggle(isOn: $days[contains: day]) {
            Text(day.description)
                .frame(maxWidth: .infinity)
        }
        .toggleStyle(.dayChip)
        .accessibilityLabel(day.name)
    }
}

/// A row with a check at its end when it's chosen. VoiceOver reads a chosen one as selected.
private struct CheckRowToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 8) {
                configuration.label
                    .foregroundStyle(.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if configuration.isOn {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(.tint)
                }
            }
            .padding(.horizontal, FormRowMetrics.inset)
            .padding(.vertical, 10)
        }
        .buttonStyle(.row)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

/// Chips at their own widths, 8 apart, on as many lines as they need.
struct ChipFlow: Layout {
    static let spacing: CGFloat = 8

    /// Whether it's only as wide as its longest line, and not as the room it has.
    var isHugging = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = frames(in: width, subviews)
        return CGSize(
            width: width.isFinite && !isHugging ? width : frames.map(\.maxX).max() ?? 0,
            height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(in: bounds.width, subviews)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .init(frame.size))
        }
    }

    private func frames(in width: CGFloat, _ subviews: Subviews) -> [CGRect] {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var lineHeight: CGFloat = 0
        for subview in subviews {
            // One wider than the line takes the line, and wraps its text.
            let size = subview.sizeThatFits(
                .init(width: min(subview.sizeThatFits(.unspecified).width, width), height: nil))
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + lineHeight + Self.spacing)
                lineHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            origin.x += size.width + Self.spacing
            lineHeight = max(lineHeight, size.height)
        }
        return frames
    }
}

#Preview {
    @Previewable @State var days: Set<DayOfWeek.Day> = [.sat, .sun]
    ScrollView {
        DaysOfWeekPicker(days: $days)
            .onCard()
            .padding()
    }
    .background(.page)
    .fontDesign(.rounded)
}
