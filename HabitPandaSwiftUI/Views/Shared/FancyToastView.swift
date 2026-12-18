//
//  FancyToastView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/10/22.
//  (Modified from https://betterprogramming.pub/swiftui-create-a-fancy-toast-component-in-10-minutes-e6bae6021984)
//

import SwiftUI

/// A toast: a card in the color of what it shows, 12 from the screen's sides, with its mark on a circle, what happened
/// in bold, what it happened to under it, and Undo, or Close for an error. At the accessibility text sizes the words go
/// under the mark and the button, so they have the card's width.
struct FancyToastView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let toast: FancyToast
    let close: () -> Void
    var undo: (() -> Void)?

    var body: some View {
        let shape = RoundedRectangle(
            cornerRadius: dynamicTypeSize.isAccessibilitySize ? Theme.tallToastCorner : Theme.tileCorner)
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 10) {
                        mark
                        Spacer(minLength: 0)
                        button
                    }
                    words
                }
            } else {
                HStack(spacing: 10) {
                    mark
                    words
                        .frame(maxWidth: .infinity, alignment: .leading)
                    button
                }
            }
        }
        .padding(.leading, 12)
        // Undo's target makes the space at the end, until its words fill it.
        .padding(.trailing, button == nil || dynamicTypeSize.isAccessibilitySize ? 12 : 6)
        .padding(.vertical, 8)
        .foregroundStyle(text)
        .background(fill, in: shape)
        // A faint edge in the text color keeps it apart from a screen of its own color.
        .overlay { shape.strokeBorder(Color.text.opacity(0.14), lineWidth: 1) }
        .compositingGroup()
        .shadow(color: Theme.floatingShadow, radius: 10, y: 6)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .contain)
    }

    private var metrics: GridMetrics { GridMetrics(dynamicTypeSize) }

    /// The mark on a circle of the toast's text color, a little larger than today's ring.
    private var mark: some View {
        let size = metrics.disc + 5
        return Circle()
            .fill(text.opacity(0.2))
            .frame(width: size, height: size)
            .overlay {
                switch toast.mark {
                case .check: MarkSymbol(name: "checkmark", size: size, color: text)
                case .cross: MarkSymbol(name: "xmark", size: size, color: text)
                case .dayOff: MarkSymbol(name: "zzz", size: size, color: text)
                case .warning: MarkSymbol(name: "exclamationmark.triangle", size: size, color: text)
                case .undo: MarkSymbol(name: "arrow.uturn.backward", size: size, color: text)
                case .value(let value): Text(value).font(.body.bold())
                }
            }
            .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(toast.title)
                .font(.subheadline.bold())
            Text(toast.message)
                .font(.footnote)
        }
        .accessibilityElement(children: .combine)
        // With VoiceOver, a toast with Undo stays until it's closed.
        .accessibilityAction(.escape, close)
        .accessibilityAction(named: "Close", close)
    }

    /// Undo, or Close for an error. A toast that closes by itself and has nothing to undo has neither.
    private var button: (some View)? {
        let action = undo ?? (toast.duration == 0 ? close : nil)
        return action.map { action in
            Button(undo == nil ? "Close" : "Undo", action: action)
                // In the toast's text color, not the tint, which is the check-in toast's own color.
                .buttonStyle(.plain)
                .foregroundStyle(text)
                .font(.subheadline.bold())
                .underline()
                .frame(minWidth: 60, minHeight: Constants.minTappableDimension)
                .contentShape(.rect)
        }
    }

    private var fill: Color {
        switch toast.tone {
        case .done: .checkInToast
        case .missed: .missToast
        case .dayOff: .dayOffToast
        case .error: .delete
        }
    }

    private var text: Color {
        switch toast.tone {
        case .done: .onCheckInToast
        case .missed: .onMissToast
        case .dayOff: .onDayOffToast
        case .error: .onDelete
        }
    }
}

/// One of each toast, for the previews.
private func everyToast() -> [FancyToast] {
    let undo: () -> Void = {}
    let yesterday = Date.now.addingTimeInterval(-86_400)
    let lastWeek = Date.now.addingTimeInterval(-6 * 86_400)
    var toasts: [FancyToast] = []
    toasts.append(.recorded(.success, value: nil, habit: "Meditate", on: .now, undo: undo))
    toasts.append(.recorded(.letterGrade, value: "B", habit: "Deep work block", on: yesterday, undo: undo))
    toasts.append(.recorded(.sentimentEmoji, value: "😄", habit: "Journal", on: .now, undo: undo))
    toasts.append(.recorded(.successOrFailure, value: "❌", habit: "No-TV night", on: .now, undo: undo))
    toasts.append(.recorded(.dayOff, value: nil, habit: "Call family", on: .now, undo: undo))
    toasts.append(.removed(habit: "Meditate", on: lastWeek, undo: undo))
    toasts.append(.done("Backed Up", "3 habits and 412 check-ins"))
    toasts.append(.couldNotSave(CocoaError(.fileWriteUnknown)))
    return toasts
}

#Preview("Every toast") {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(everyToast(), id: \.id) { toast in
                FancyToastView(toast: toast, close: {}, undo: toast.undo)
            }
        }
        .padding(.vertical)
    }
    .background(.grid)
    .fontDesign(.rounded)
}
