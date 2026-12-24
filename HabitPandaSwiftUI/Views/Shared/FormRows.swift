import SwiftUI

// What the habit form and the reminder form are built from, drawn as habit details' cards are, whose rows are these too.

/// A form's row at a text size, as the theme guidelines draw one.
struct FormRowMetrics {
    /// From a card's sides to its rows' words, and to the chips and fields under them.
    static let inset: CGFloat = 16

    /// Its least height.
    let height: CGFloat
    /// The room over and under one line of a field in it. A field that wraps keeps it, so its first line doesn't move.
    let room: CGFloat

    init(_ size: DynamicTypeSize) {
        height = max(Constants.minTappableDimension + 8, GridMetrics(size).row)
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
        // One line of a field is a whole number of points high, rounded up, but for what adding the two is off by. The leading
        // is negative at the largest text sizes, where only the lines after the first are closer for it.
        let line = (font.lineHeight + max(font.leading, 0) - 0.01).rounded(.up)
        room = max((height - line) / 2, 10)
    }
}

extension View {
    /// A row in a card, on a form or a habit's page, at least as high as one is drawn at the text size.
    func formRow(alignment: Alignment = .center) -> some View {
        modifier(FormRow(alignment: alignment))
    }
}

private struct FormRow: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let alignment: Alignment

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, FormRowMetrics.inset)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: FormRowMetrics(dynamicTypeSize).height, alignment: alignment)
            .contentShape(.rect)
    }
}

/// A card's heading, with what's chosen at its end, or under it at the accessibility text sizes.
struct FormHeading: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    var value: String?

    init(_ title: String, value: String? = nil) {
        self.title = title
        self.value = value
    }

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        layout {
            Text(title)
                .font(.headline)
                .foregroundStyle(.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                Text(value)
                    .monospacedDigit()
                    .foregroundStyle(.smallText)
            }
        }
        .padding(.horizontal, FormRowMetrics.inset)
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A card of rows.
struct FormCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onCard()
    }
}

/// A line under a card: why something is as it is, or what it needs.
struct FormNote: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.smallText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, FormRowMetrics.inset)
            .padding(.top, 7)
    }
}

/// What a row says: its name, what's chosen now, and the symbol for how it opens. At the accessibility text sizes
/// what's chosen goes on a line under the name, so neither is squeezed.
struct FormRowLabel: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 12))
        HStack(spacing: 8) {
            layout {
                Text(title)
                    .foregroundStyle(.text)
                    .layoutPriority(1)
                Text(value)
                    .foregroundStyle(.smallText)
                    .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                    .frame(
                        maxWidth: .infinity, alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
            }
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.text)
                .frame(width: 18)
        }
        .formRow()
    }
}

/// A row that opens its choices in place, under it.
struct FormDisclosureRow<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let value: String
    @Binding var isOpen: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .snappy) { isOpen.toggle() }
            } label: {
                FormRowLabel(title: title, value: value, symbol: isOpen ? "chevron.up" : "chevron.down")
            }
            .buttonStyle(.row)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(title)
            .accessibilityValue(value)
            .accessibilityHint(isOpen ? "Closes its choices" : "Opens its choices")
            .accessibilityAction {
                isOpen.toggle()
            }
            if isOpen {
                RowDivider()
                content
                    .transition(.opacity)
            }
        }
    }
}

/// A row that opens a menu of choices, the chosen one checked.
struct FormMenuRow<Choice: Hashable>: View {
    let title: String
    let choices: [Choice]
    @Binding var selection: Choice
    let name: (Choice) -> String

    var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                ForEach(choices, id: \.self) { choice in
                    Text(name(choice)).tag(choice)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            FormRowLabel(title: title, value: name(selection), symbol: "chevron.up.chevron.down")
        }
        .buttonStyle(.row)
        .accessibilityLabel(title)
        .accessibilityValue(name(selection))
    }
}

/// Minus and plus, each 50 by 44 and larger with the text: the system's stepper is too small to touch, and stays small
/// at every text size. Holding one repeats it. VoiceOver has one control, which a swipe up or down changes.
struct FormStepper: View {
    let title: String
    /// What VoiceOver reads for the value.
    let words: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 50
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = Constants.minTappableDimension

    var body: some View {
        HStack(spacing: 0) {
            half("minus", by: -1)
            Rectangle()
                .fill(.hairline)
                .frame(width: 1)
            half("plus", by: 1)
        }
        .frame(height: max(height, Constants.minTappableDimension))
        .background(.controlFill, in: .capsule)
        .clipShape(.capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(words)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(by: 1)
            case .decrement: change(by: -1)
            @unknown default: break
            }
        }
    }

    private func half(_ symbol: String, by step: Int) -> some View {
        Button {
            change(by: step)
        } label: {
            Image(systemName: symbol)
                .fontWeight(.medium)
                .foregroundStyle(.text)
                .opacity(range.contains(value + step) ? 1 : Theme.disabledOpacity)
                .frame(width: max(width, 50))
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.row)
        .buttonRepeatBehavior(.enabled)
        .disabled(!range.contains(value + step))
    }

    private func change(by step: Int) {
        guard range.contains(value + step) else { return }
        value += step
    }
}
