import SwiftUI

/// Bamboo, the app's one theme (`docs/THEME-GUIDELINES.md`).
///
/// Its colors are roles in the asset catalog: the `Bamboo` folder, and `AccentColor` for the tint. Views use them
/// through the symbols Xcode generates, as in `.foregroundStyle(.smallText)` or `.background(.page)`, never by a
/// string or a value. `ThemeContrastTests` holds each pair a role is drawn on at its contrast floor. The type is
/// SF Rounded, set once at the app's root, and the shared controls are the styles below.
enum Theme {
    /// A tinted button's fill is the tint at this opacity. It's mixed from a role, so it isn't one.
    static let tintedFillOpacity = 0.14
    /// A control's fill (the stepper, a segment, and a pressed control) is the text at this opacity.
    static let controlFillOpacity = 0.09
    /// A control that can't be tapped.
    static let disabledOpacity = 0.45
    /// A control while a finger is on it.
    static let pressedOpacity = 0.6
    /// A habit's line on the grid is the grid's color at this opacity, over the columns' fills.
    static let nameLineOpacity = 0.6

    /// A button's shape: a capsule, or at the accessibility text sizes, where its text takes several lines, a
    /// rounded rectangle with this corner.
    static let tallButtonCorner: CGFloat = 30
    /// A chip's corner at the accessibility text sizes: a capsule's at its least height of 44.
    static let tallChipCorner: CGFloat = 22
    /// A tile's corner, in the day's options, and a toast's.
    static let tileCorner: CGFloat = 20
    /// A toast's corner at the accessibility text sizes, where it's taller.
    static let tallToastCorner: CGFloat = 28
    /// The shadow under what floats, the toast and Finish Up: the same in light and dark, so not a role.
    static let floatingShadow = Color.black.opacity(0.28)
    /// The ring around the day's answer among the tiles: how far out it reaches, past a gap of 2, and how thick it is.
    static let answerRingOutset: CGFloat = 4.5
    static let answerRingWidth: CGFloat = 2.5

    static func buttonShape(_ size: DynamicTypeSize) -> AnyShape {
        size.isAccessibilitySize ? AnyShape(RoundedRectangle(cornerRadius: tallButtonCorner)) : AnyShape(Capsule())
    }

    static func chipShape(_ size: DynamicTypeSize) -> AnyShape {
        size.isAccessibilitySize ? AnyShape(RoundedRectangle(cornerRadius: tallChipCorner)) : AnyShape(Capsule())
    }
}

extension ShapeStyle where Self == Color {
    /// A control's fill: the stepper's, a segment's, and a pressed control's.
    static var controlFill: Color { .text.opacity(Theme.controlFillOpacity) }
}

extension ShapeStyle where Self == AnyShapeStyle {
    /// A tinted button's fill, from the tint in the environment.
    static var tintedFill: AnyShapeStyle { AnyShapeStyle(.tint.opacity(Theme.tintedFillOpacity)) }
}

// MARK: - Buttons

/// The main button: Check In, Add Habit, and Finish Up once nothing is left. A capsule in the main button's color, or
/// in the delete color for a destructive button, such as the one that deletes check-ins. One to a screen.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CapsuleButton(configuration: configuration, kind: .main)
    }
}

/// The second button: Day Options, Change, and Remove. A capsule in the tinted fill, with its words in the tint.
/// `.controlSize(.small)` makes the smaller one that Remove is.
struct SecondButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CapsuleButton(configuration: configuration, kind: .second)
    }
}

/// Finish Up while habits are left: a capsule in the card's color, with a control border.
struct OutlinedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CapsuleButton(configuration: configuration, kind: .outlined)
    }
}

/// A text button: Undo Last Finish, and Add Reminder. Its words in the tint, or in the delete color for a destructive
/// one, with a target at least 44 square.
struct TextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TextButton(configuration: configuration)
    }
}

/// A row that opens something, such as a habit's line on the grid: drawn as its content, with a control's fill behind
/// it while it's pressed.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .background(configuration.isPressed ? Color.controlFill : .clear)
    }
}

/// A tile in the day's options: a rounded rectangle in the card's color with a hairline border, and a control's fill
/// while it's pressed. The day's answer is filled with done, filled, with a ring around it, so it's marked by shape as
/// well as color. The label lays out the mark and the name; text in it takes the tile's text color.
struct TileButtonStyle: ButtonStyle {
    var isAnswer = false

    func makeBody(configuration: Configuration) -> some View {
        TileButton(configuration: configuration, isAnswer: isAnswer)
    }
}

/// A step back or forward through time, on the chart and in a month: a chevron on a round control's fill, drawn about 34 round, with at least 44 square to touch.
struct RoundButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        RoundButton(configuration: configuration)
    }
}

extension ButtonStyle where Self == RoundButtonStyle {
    static var round: RoundButtonStyle { RoundButtonStyle() }
}

extension ButtonStyle where Self == TileButtonStyle {
    static func tile(isAnswer: Bool) -> TileButtonStyle { TileButtonStyle(isAnswer: isAnswer) }
}

extension ButtonStyle where Self == MainButtonStyle {
    static var main: MainButtonStyle { MainButtonStyle() }
}

extension ButtonStyle where Self == RowButtonStyle {
    static var row: RowButtonStyle { RowButtonStyle() }
}

extension ButtonStyle where Self == SecondButtonStyle {
    static var second: SecondButtonStyle { SecondButtonStyle() }
}

extension ButtonStyle where Self == OutlinedButtonStyle {
    static var outlined: OutlinedButtonStyle { OutlinedButtonStyle() }
}

extension ButtonStyle where Self == TextButtonStyle {
    static var text: TextButtonStyle { TextButtonStyle() }
}

/// The three capsules. Its height comes from its text, so it grows with the text size: 50 at the default size.
private struct CapsuleButton: View {
    enum Kind { case main, second, outlined }

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let configuration: ButtonStyleConfiguration
    let kind: Kind

    var body: some View {
        let isSmall = controlSize == .small || controlSize == .mini
        let shape = Theme.buttonShape(dynamicTypeSize)
        configuration.label
            .font(isSmall ? .subheadline.weight(.semibold) : .body.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(words)
            .padding(.horizontal, 16)
            .padding(.vertical, isSmall ? 4 : 14)
            .frame(minWidth: Constants.minTappableDimension, minHeight: Constants.minTappableDimension)
            .background(fill, in: shape)
            .overlay {
                if kind == .outlined {
                    shape.stroke(.controlBorder, lineWidth: 1.5).padding(0.75)
                }
            }
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? Theme.pressedOpacity : 1) : Theme.disabledOpacity)
    }

    private var isDestructive: Bool { configuration.role == .destructive }

    private var words: AnyShapeStyle {
        switch kind {
        case .main: AnyShapeStyle(isDestructive ? Color.onDelete : Color.onMainButton)
        case .second: AnyShapeStyle(.tint)
        case .outlined: AnyShapeStyle(.text)
        }
    }

    private var fill: AnyShapeStyle {
        switch kind {
        case .main: AnyShapeStyle(isDestructive ? Color.delete : Color.mainButton)
        case .second: .tintedFill
        case .outlined: AnyShapeStyle(.card)
        }
    }
}

private struct TextButton: View {
    @Environment(\.isEnabled) private var isEnabled

    let configuration: ButtonStyleConfiguration

    var body: some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(configuration.role == .destructive ? AnyShapeStyle(.delete) : AnyShapeStyle(.tint))
            .frame(minWidth: Constants.minTappableDimension, minHeight: Constants.minTappableDimension)
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? Theme.pressedOpacity : 1) : Theme.disabledOpacity)
    }
}

private struct TileButton: View {
    @Environment(\.isEnabled) private var isEnabled

    let configuration: ButtonStyleConfiguration
    let isAnswer: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.tileCorner)
        configuration.label
            .foregroundStyle(isAnswer ? Color.onDoneFilled : Color.text)
            .background(isAnswer ? Color.doneFilled : Color.card, in: shape)
            .overlay {
                if configuration.isPressed {
                    shape.fill(.controlFill)
                }
            }
            .overlay {
                shape.strokeBorder(isAnswer ? Color.doneFilled : Color.hairline, lineWidth: 1)
            }
            .overlay {
                // A gap the page shows through, then the ring.
                if isAnswer {
                    RoundedRectangle(cornerRadius: Theme.tileCorner + Theme.answerRingOutset)
                        .strokeBorder(.doneFilled, lineWidth: Theme.answerRingWidth)
                        .padding(-Theme.answerRingOutset)
                }
            }
            .contentShape(shape)
            .opacity(isEnabled ? 1 : Theme.disabledOpacity)
    }
}

// MARK: - Chips

/// A day's chip, and a time of day's, on the forms: a capsule at least 44 high, with a control border when it isn't
/// chosen and filled with the main button's color when it is. VoiceOver reads a chosen one as selected.
struct ChipToggleStyle: ToggleStyle {
    var horizontalPadding: CGFloat = 14

    func makeBody(configuration: Configuration) -> some View {
        Chip(configuration: configuration, horizontalPadding: horizontalPadding)
    }
}

extension ToggleStyle where Self == ChipToggleStyle {
    static var chip: ChipToggleStyle { ChipToggleStyle() }
    /// A day's, where seven fit on a line: a circle 44 across, until its text needs more.
    static var dayChip: ChipToggleStyle { ChipToggleStyle(horizontalPadding: 5) }
}

private struct Chip: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let configuration: ToggleStyleConfiguration
    let horizontalPadding: CGFloat

    var body: some View {
        let isOn = configuration.isOn
        let shape = Theme.chipShape(dynamicTypeSize)
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn ? Color.onMainButton : Color.text)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 4)
                .frame(minWidth: Constants.minTappableDimension, minHeight: Constants.minTappableDimension)
                .background(isOn ? Color.mainButton : Color.clear, in: shape)
                .overlay {
                    if !isOn {
                        shape.stroke(.controlBorder, lineWidth: 1.5).padding(0.75)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(Pressable())
        .opacity(isEnabled ? 1 : Theme.disabledOpacity)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct RoundButton: View {
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .subheadline) private var scaledSize: CGFloat = 34

    let configuration: ButtonStyleConfiguration

    /// It grows with the text as far as 60, where it's in the same proportion to the theme's buttons, 88 high, as it
    /// is at the default size, beside 50.
    private var size: CGFloat { min(scaledSize, 60) }

    var body: some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.text)
            .frame(width: size, height: size)
            .background(.controlFill, in: .circle)
            .frame(minWidth: Constants.minTappableDimension, minHeight: Constants.minTappableDimension)
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? Theme.pressedOpacity : 1) : Theme.disabledOpacity)
    }
}

/// Shows a press, and nothing else.
private struct Pressable: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? Theme.pressedOpacity : 1)
    }
}

// MARK: - Previews

private struct StylesPreview: View {
    @State private var days: Set<DayOfWeek.Day> = [.mon, .wed]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button("Check In") {}.buttonStyle(.main)
                // Side by side, or stacked once they don't fit.
                ViewThatFits(in: .horizontal) {
                    HStack { secondButtons }
                    VStack(alignment: .leading, spacing: 16) { secondButtons }
                }
                Button("Remove") {}.buttonStyle(.second).controlSize(.small)
                Button("Finish Up Afternoon") {}.buttonStyle(.outlined)
                Button("Undo Last Finish") {}.buttonStyle(.text)
                Button("Delete 284 Check-Ins", role: .destructive) {}.buttonStyle(.main)
                Button("Delete Habit", role: .destructive) {}.buttonStyle(.text)
                Button("Save") {}.buttonStyle(.main).disabled(true)
                DaysOfWeekPicker(days: $days)
            }
            .padding()
        }
        .background(.page)
        // The app sets it at its root.
        .fontDesign(.rounded)
    }

    @ViewBuilder private var secondButtons: some View {
        Button("Day Options") {}.buttonStyle(.second)
        Button("Change") {}.buttonStyle(.second)
    }
}

#Preview("Light") {
    StylesPreview()
}

#Preview("Dark") {
    StylesPreview()
        .preferredColorScheme(.dark)
}
