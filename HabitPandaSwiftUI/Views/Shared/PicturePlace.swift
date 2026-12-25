import SwiftUI

// A habit's picture in the habit form: its place at the start of the name's field, the line under the field, and the few
// to choose from. `PictureField` holds what they show and what a tap does.

/// The picture's place, as a button: the emoji, or a dashed outline as wide while there is none, so the name beside it
/// never moves. The two small arrows are the form's sign that a tap offers others. A picture pops in.
struct PicturePlace: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @TextScale(.body) private var scale

    let field: PictureField
    /// As high as the first line of the name with the room around it, so the picture stays beside that line.
    let height: CGFloat
    let tap: () -> Void

    var body: some View {
        // Everything keeps its proportion to the picture.
        let share = Self.size(scale: scale, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize) / Self.size
        Button(action: tap) {
            HStack(spacing: 2 * share) {
                ZStack {
                    if let picture = field.picture {
                        Text(picture)
                            .font(.system(size: Self.size * share))
                            .lineLimit(1)
                            .fixedSize()
                            .id(picture)
                            .transition(
                                .asymmetric(insertion: .scale(scale: 0.35).combined(with: .opacity), removal: .identity)
                            )
                    } else {
                        DashedPlace(share: share)
                            .transition(.identity)
                    }
                }
                .frame(width: 28 * share, height: 28 * share)
                .animation(
                    reduceMotion ? nil : .timingCurve(0.3, 1.6, 0.5, 1, duration: 0.42), value: field.picture)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9 * share, weight: .semibold))
                    .foregroundStyle(.controlBorder)
                    .frame(width: 13 * share)
            }
            .padding(.leading, 4)
            .padding(.trailing, 9)
            .frame(minWidth: Constants.minTappableDimension)
            .frame(height: height)
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(.hairline)
                    .frame(width: 1, height: 26 * share)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(field.label)
        .accessibilityValue(field.picture ?? "")
        .accessibilityHint(field.choices == nil ? "Opens its choices" : "Closes its choices")
    }

    /// The emoji's size at the default text size.
    private static let size: CGFloat = 24

    /// In proportion to the name beside it, and no larger than it at the accessibility sizes, as a picture is
    /// everywhere (`HabitPictureMark`).
    private static func size(scale: CGFloat, isAccessibilitySize: Bool) -> CGFloat {
        scale * (isAccessibilitySize ? min(size, HabitPictureMark.bodySize) : size)
    }
}

/// The outline in the place of a picture, `share` times as large as at the default text size.
private struct DashedPlace: View {
    let share: CGFloat

    var body: some View {
        let line = 1.5
        let side = 26 * share
        let corner = 9 * share
        // The middle of the line, which the dashes are measured along: 21 of them go around it evenly.
        let around = 4 * (side - 2 * corner) + 2 * .pi * (corner - line / 2)
        let dash = around / 21 / 3
        RoundedRectangle(cornerRadius: corner, style: .circular)
            .strokeBorder(.controlBorder, style: StrokeStyle(lineWidth: line, dash: [2 * dash, dash]))
            .frame(width: side, height: side)
    }
}

/// The line under the name's field: where the picture came from, with a button to have one suggested
/// when the picture doesn't follow the name. It keeps the room of the tallest it can be at the text size, so nothing below it moves as a picture comes or goes.
struct PictureNote: View {
    let note: PictureField.Note
    let offer: PictureField.Offer?
    let suggest: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            PictureNoteRoom()
            PictureNoteLine(note: note, offer: offer, suggest: suggest)
        }
        .padding(.horizontal, FormRowMetrics.inset)
        .padding(.top, 7)
    }
}

/// All the lines, one over another and out of sight.
private struct PictureNoteRoom: View {
    var body: some View {
        ZStack {
            ForEach(PictureField.Note.allCases, id: \.self) {
                // The longer of the two buttons.
                PictureNoteLine(note: $0, offer: $0.canOffer ? .again : nil) {}
            }
        }
        .hidden()
    }
}

/// The button is after the line where both fit, and under it where they don't.
private struct PictureNoteLine: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let note: PictureField.Note
    let offer: PictureField.Offer?
    let suggest: () -> Void

    nonisolated private static let gap: CGFloat = 8

    var body: some View {
        if offer == nil {
            line
        } else if dynamicTypeSize.isAccessibilitySize {
            stacked
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Self.gap) {
                    // Laid over the line, so the line stays where it is without it.
                    line
                        .overlay(alignment: .trailingFirstTextBaseline) {
                            button
                                .fixedSize()
                                .alignmentGuide(.trailing) { $0[.leading] - Self.gap }
                        }
                    // As wide as the button, for whether both fit.
                    words
                        .hidden()
                        .frame(height: 0)
                }
                stacked
            }
        }
    }

    private var line: some View {
        Text(note.words)
            .font(.footnote)
            .foregroundStyle(.smallText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var words: some View {
        Text(offer?.words ?? "")
            .font(.footnote.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// At least 44 high, most of it under its words, clear of the name's field.
    private var button: some View {
        Button(action: suggest) { words.padding(.bottom, 14) }
            .buttonStyle(.text)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 0) {
            line
            // As high as its words. What's under them to touch reaches into the space below.
            words
                .hidden()
                .overlay(alignment: .leadingFirstTextBaseline) { button.fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// The few pictures to choose from, None, and a button for any emoji, in a line under the name's field. At the
/// accessibility text sizes None and the button go on a line of their own.
struct PictureTray: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @TextScale(.body) private var scale

    let field: PictureField
    let choose: (String) -> Void
    let chooseNone: () -> Void
    /// Opens the emoji keyboard, or nil when it isn't on.
    let chooseAny: (() -> Void)?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Self.spacing) {
                pictures
                none.padding(.leading, 4)
                any
            }
            VStack(alignment: .leading, spacing: Self.spacing) {
                HStack(spacing: Self.spacing) { pictures }
                HStack(spacing: Self.spacing) {
                    none
                    any
                }
            }
        }
    }

    private static let spacing: CGFloat = 6

    /// The emoji's size: no larger than the body text at the accessibility sizes, as in its place.
    private var size: CGFloat {
        scale * (dynamicTypeSize.isAccessibilitySize ? HabitPictureMark.bodySize : 25)
    }

    /// The square each is in, which grows once the emoji needs more than 44.
    private var side: CGFloat { max(Constants.minTappableDimension, size * 1.3) }

    private var pictures: some View {
        ForEach(field.choices ?? [], id: \.self) { emoji in
            let isChosen = emoji == field.picture
            Button {
                choose(emoji)
            } label: {
                Text(emoji)
                    .font(.system(size: size))
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: side, height: side)
                    .background {
                        if isChosen { Self.chosen(RoundedRectangle(cornerRadius: 14)) }
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.pressable)
            .accessibilityAddTraits(isChosen ? .isSelected : [])
        }
    }

    private var none: some View {
        Button(action: chooseNone) {
            Text("None")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.text)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: side)
                .background {
                    if field.isNoneChosen {
                        Self.chosen(Capsule())
                    } else {
                        Capsule().strokeBorder(.controlBorder, lineWidth: 1.5)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(field.isNoneChosen ? .isSelected : [])
    }

    @ViewBuilder private var any: some View {
        if let chooseAny {
            Button(action: chooseAny) {
                // In dark the iPhone fills this symbol in. Cut from its light drawing, it stays a line drawing.
                Rectangle()
                    .fill(.text)
                    .mask {
                        Image(systemName: "face.smiling")
                            .resizable()
                            .scaledToFit()
                            .fontWeight(.semibold)
                            .environment(\.colorScheme, .light)
                    }
                    .frame(width: side / 2, height: side / 2)
                    .frame(width: side, height: side)
                    .background(.solidControlFill, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Choose any emoji")
        }
    }

    /// The fill and the edge of the one that's chosen. The edge reaches a point past the shape.
    private static func chosen(_ shape: some InsettableShape) -> some View {
        shape.fill(.tintedFill)
            .overlay { shape.inset(by: -1).strokeBorder(.tint, lineWidth: 2.5) }
    }
}

#Preview("A new habit's") {
    @Previewable @State var field = PictureField()
    PicturePreview(field: $field)
}

#Preview("A saved habit's") {
    @Previewable @State var field = PictureField(name: "Water the plants", picture: "🪴")
    PicturePreview(field: $field)
}

private struct PicturePreview: View {
    @Binding var field: PictureField

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FormCard { PicturePlace(field: field, height: 52) { field.placeTapped() } }
            if let note = field.note {
                PictureNote(note: note, offer: field.offer) { field.startSuggesting() }
            } else {
                PictureTray(
                    field: field, choose: { field.choose($0) }, chooseNone: { field.chooseNone() }, chooseAny: {}
                )
                .padding(.leading, 4)
                .padding(.top, 8)
            }
        }
        .padding()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.page)
        .fontDesign(.rounded)
    }
}
