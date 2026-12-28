import SwiftUI

/// Bamboo, the app's one theme (`docs/THEME-GUIDELINES.md`).
///
/// Its colors are roles in the asset catalog: the `Bamboo` folder, and `AccentColor` for the tint. Views use them
/// through the symbols Xcode generates, as in `.foregroundStyle(.smallText)` or `.background(.page)`, never by a
/// string or a value. `ThemeContrastTests` holds each pair a role is drawn on at its contrast floor. The type is
/// SF Rounded, set once at the app's root, but for titles and large numbers, which are Rubik (`TitleStyle`). The shared
/// controls are the styles below.
enum Theme {
    /// A tinted button's fill is this much of the tint in the card's color. It's mixed from roles, so it isn't one.
    static let tintedFillShare = 0.14
    /// Today's ring with part of the day's share done is filled with this much of the tint in the card's color.
    static let partFillShare = 0.23
    /// A control's fill (the stepper, a segment, and a pressed control) is the text at this opacity.
    static let controlFillOpacity = 0.09
    /// What a tap on today's ring does, drawn faintly in the tint inside it: the check, and the face. The check has no
    /// contrast floor: it's a pale hint, and the ring around it is the mark that's held to 3 to 1.
    static let ringCheckOpacity = 0.5
    static let ringFaceOpacity = 0.8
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
    /// A card's corner.
    static let cardCorner: CGFloat = 26
    /// A tile's corner, in the day's options, and a toast's.
    static let tileCorner: CGFloat = 20
    /// A toast's corner at the accessibility text sizes, where it's taller.
    static let tallToastCorner: CGFloat = 28
    /// A shadow's color, a black with a little green in it: the same in light and dark, so not a role.
    private static let shadow = Color(red: 10 / 255, green: 30 / 255, blue: 16 / 255)
    /// The shadow under what floats, such as the toast.
    static let floatingShadow = shadow.opacity(0.26)
    /// Finish Up's, which is lighter: its color is the text's in light.
    static let finishUpShadow = Color(red: 23 / 255, green: 33 / 255, blue: 26 / 255).opacity(0.14)
    /// The one under a tag stuck on a card.
    static let tagShadow = shadow.opacity(0.18)
    /// The ring around the day's answer among the tiles: how far out it reaches, past a gap of 2, and how thick it is.
    static let answerRingOutset: CGFloat = 4.5
    static let answerRingWidth: CGFloat = 2.5

    static func buttonShape(_ size: DynamicTypeSize) -> AnyShape {
        size.isAccessibilitySize ? AnyShape(RoundedRectangle(cornerRadius: tallButtonCorner)) : AnyShape(Capsule())
    }

    /// A button's least height, as the theme guidelines draw it: 50 at the default text size, 60 at the largest standard
    /// one, and 88 at the largest accessibility one.
    static func buttonHeight(_ size: DynamicTypeSize) -> CGFloat {
        max(GridMetrics.size(size, drawn: 50, 60, 88), Constants.minTappableDimension)
    }

    static func chipShape(_ size: DynamicTypeSize) -> AnyShape {
        size.isAccessibilitySize ? AnyShape(RoundedRectangle(cornerRadius: tallChipCorner)) : AnyShape(Capsule())
    }
}

/// The fills mixed from roles. The solid ones are the color they have on a card wherever they're drawn, so they hide what's
/// behind them: the sky, the page, or today's column.
extension ShapeStyle where Self == Color {
    /// A control's fill: the stepper's, a segment's, and a pressed control's. See-through, so what's pressed still shows.
    static var controlFill: Color { .text.opacity(Theme.controlFillOpacity) }
    /// The same fill, solid, for a control or a tag that isn't on a card.
    static var solidControlFill: Color { .card.mix(with: .text, by: Theme.controlFillOpacity, in: .device) }
    /// A tinted button's fill. Solid.
    static var tintedFill: Color { .card.mix(with: .accent, by: Theme.tintedFillShare, in: .device) }
    /// Today's ring, inside, when part of the day's share is done. Solid.
    static var partFill: Color { .card.mix(with: .accent, by: Theme.partFillShare, in: .device) }
}

// MARK: - Type

/// The text set in Rubik, a title or a large number, and how large each is. Everything else is SF Rounded: a heading over
/// a card, a habit's name in a list, a grade's letter, an amount in a cell, a button, and a toast. A view says which of
/// these its text is, as in `Text(habit.name).titleStyle(.page)`, and never names a typeface.
enum TitleStyle: CaseIterable {
    /// An amount as it's typed, the largest number in the app.
    case entry
    /// A habit's name at the top of its page.
    case page
    /// The count over a habit's chart, "2 of 5".
    case count
    /// What a screen says in place of a list, "No Habits Yet", and why a habit matters, on its page.
    case message
    /// A sheet's title, such as the habit's name over a day's options, and a month's name over its days.
    case sheet
    /// The title in a top bar, and the time of day over Current Focus's list.
    case bar

    /// Its point size at the default text size: 0.98 of a text style's, since Rubik looks a little larger than SF Rounded
    /// at the same size.
    var size: CGFloat {
        switch self {
        case .entry: 0.98 * 34
        case .page, .count: 0.98 * 28
        case .message: 0.98 * 22
        case .sheet: 0.98 * 20
        case .bar: 0.98 * 17
        }
    }

    /// The text style it grows with. A bar's title is as large as Headline, which is as large as Body at every text size,
    /// but what's scaled with Headline falls behind it at the second largest.
    fileprivate var textStyle: Font.TextStyle {
        switch self {
        case .entry: .largeTitle
        case .page, .count: .title
        case .message: .title2
        case .sheet: .title3
        case .bar: .body
        }
    }
}

/// A title style's typeface at the phone's text size, and with its Bold Text. `titleStyle(_:)` sets it on a view. A view
/// whose title starts a longer line, wrapping with the words after it, needs it as a `Text`, which can't read the
/// phone's settings: the view keeps one of these, as in `private let count = TitleType(.count)`, and sets
/// `Text("2 of 5").titleStyle(count)` in the line.
struct TitleType: DynamicProperty {
    @Environment(\.legibilityWeight) private var legibilityWeight
    @TextScale private var scale: CGFloat
    private let style: TitleStyle
    private let share: CGFloat

    /// `share` is how much of the style's size it has, for a name that's set smaller to fit.
    init(_ style: TitleStyle, share: CGFloat = 1) {
        self.style = style
        self.share = share
        _scale = TextScale(style.textStyle)
    }

    private var size: CGFloat { style.size * share * scale }

    /// Rubik at one weight for every title, with digits of one width. The iPhone's Bold Text makes its own typefaces
    /// heavier but not a bundled one, so this one's heavier weight is chosen here. The size is already scaled, since a font
    /// that scales itself is drawn at a whole point. Only for the functions below, which take the root's rounded design
    /// off: with it, the iPhone's typeface is drawn in this one's place.
    fileprivate var font: Font {
        .custom("Rubik", fixedSize: size)
            .weight(legibilityWeight == .bold ? .bold : .medium)
            .monospacedDigit()
    }

    /// The space added between letters.
    fileprivate var tracking: CGFloat { size * -0.01 }
}

extension View {
    /// Sets a title or a large number in Rubik.
    func titleStyle(_ style: TitleStyle, share: CGFloat = 1) -> some View {
        modifier(TitleModifier(type: TitleType(style, share: share)))
    }
}

extension Text {
    /// The same for words that start a longer line.
    func titleStyle(_ type: TitleType) -> Text {
        font(type.font).tracking(type.tracking).fontDesign(nil)
    }
}

private struct TitleModifier: ViewModifier {
    let type: TitleType

    func body(content: Content) -> some View {
        content.font(type.font).tracking(type.tracking).fontDesign(nil)
    }
}

/// How many times as large as at the default text size something is that grows with a text style: exactly 1 there. A
/// `ScaledMetric` of the size itself is rounded to a third of a point, which is a lot for a small one.
@propertyWrapper struct TextScale: DynamicProperty {
    @ScaledMetric private var hundred: CGFloat

    init(_ style: Font.TextStyle) {
        _hundred = ScaledMetric(wrappedValue: 100, relativeTo: style)
    }

    var wrappedValue: CGFloat { hundred / 100 }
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

/// A text button: Add Reminder, and Suggest One. Its words in the tint, or in the delete color for a destructive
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

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

/// The three capsules. Its height grows with the text size, and again when its words take more than one line.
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
            .padding(.vertical, isSmall ? 4 : 10)
            .frame(
                minWidth: Constants.minTappableDimension,
                minHeight: isSmall ? Constants.minTappableDimension : Theme.buttonHeight(dynamicTypeSize)
            )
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
        case .second: AnyShapeStyle(.tintedFill)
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
        .buttonStyle(.pressable)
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

/// Shows a press, and nothing else, for a control that draws itself, such as a chip or a picture to choose.
struct PressableButtonStyle: ButtonStyle {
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
                Group {
                    Text("HabitPanda").titleStyle(.bar)
                    Text("Deep work block").titleStyle(.sheet)
                    Text("No Habits Yet").titleStyle(.message)
                    Text("Deep work block").titleStyle(.page)
                    Text("2 of 5").titleStyle(.count)
                    Text("120").titleStyle(.entry)
                }
                .foregroundStyle(.text)
                Button("Check In") {}.buttonStyle(.main)
                // Side by side, or stacked once they don't fit.
                ViewThatFits(in: .horizontal) {
                    HStack { secondButtons }
                    VStack(alignment: .leading, spacing: 16) { secondButtons }
                }
                Button("Remove") {}.buttonStyle(.second).controlSize(.small)
                Button("Finish Up Afternoon") {}.buttonStyle(.outlined)
                Button("Add Reminder") {}.buttonStyle(.text)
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
