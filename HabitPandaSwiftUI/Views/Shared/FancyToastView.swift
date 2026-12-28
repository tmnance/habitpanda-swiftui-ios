//
//  FancyToastView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/10/22.
//  (Modified from https://betterprogramming.pub/swiftui-create-a-fancy-toast-component-in-10-minutes-e6bae6021984)
//

import SwiftUI

/// A toast: a card in the color of what it shows, 16 from the screen's sides, with its mark on a circle, what happened
/// in bold, what it happened to under it, and Undo, or Close for an error. A time of day that's cleared has its habits'
/// marks between the two. After a check-in worth a cheer the panda stands on it. At the accessibility text sizes the
/// words go under the mark and the button, so they have the card's width.
struct FancyToastView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let toast: FancyToast
    var place = ToastPlace.aboveTabBar
    let close: () -> Void
    var undo: (() -> Void)?

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let corner = isStacked ? Theme.tallToastCorner : Theme.tileCorner
        Group {
            if isStacked {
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
        .padding(.trailing, button == nil || isStacked ? 12 : 6)
        .padding(.vertical, 8)
        .frame(minHeight: 60)
        .foregroundStyle(text)
        .background(fill, in: .rect(cornerRadius: corner))
        // A faint edge in the text color, around it, keeps it apart from a screen of its own color.
        .background {
            RoundedRectangle(cornerRadius: corner + 1)
                .fill(Color.text.opacity(0.08))
                .padding(-1)
        }
        .compositingGroup()
        .shadow(color: Theme.floatingShadow, radius: 11, y: 8)
        .overlay(alignment: .topTrailing) {
            if ToastPlace.hasPanda(toast, isAccessibilitySize: isStacked) {
                GeometryReader { geometry in
                    CheeringPanda(width: place.pandaWidth, offset: place.pandaOffset(toastHeight: geometry.size.height))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, ToastPlace.margin)
        .accessibilityElement(children: .contain)
    }

    private var metrics: GridMetrics { GridMetrics(dynamicTypeSize) }

    /// The mark on a circle of the toast's text color, as large as today's ring, with the mark as large as in it.
    private var mark: some View {
        let metrics = metrics
        let size = metrics.disc * 0.68
        return Circle()
            .fill(text.opacity(0.2))
            .frame(width: metrics.disc, height: metrics.disc)
            .overlay {
                switch toast.mark {
                case .check: MarkSymbol(name: "checkmark", size: size, color: text)
                case .cross: MarkSymbol(name: "xmark", size: size, color: text)
                case .dayOff: DayOffMark(size: size, color: text)
                case .warning: MarkSymbol(name: "exclamationmark.triangle", size: size, color: text)
                case .undo: MarkSymbol(name: "arrow.uturn.backward", size: size, color: text)
                case .value(let value): Text(value).font(.system(size: metrics.disc * 0.56, weight: .bold))
                case .mood(let mood, let counts):
                    MoodFace(mood, counts: counts, size: metrics.besideWords.face)
                        // A check-in's toast is pale in dark, where the gray of a mood too low to count is made for the
                        // dark grid and can't be told from the circle. The face keeps the colors it has in light.
                        .environment(\.colorScheme, .light)
                }
            }
            .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(toast.title)
                .font(.body.bold())
            if !toast.marks.isEmpty {
                ToastMarks(marks: toast.marks)
                    .padding(.vertical, 4)
            }
            Text(toast.message)
                .font(.subheadline)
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

/// The marks of a cleared time of day's habits, as their rows draw them, on as many lines as they need. They're on the
/// card's color, since a done one's is the toast's own. They stop growing at the first accessibility size, as a badge does.
private struct ToastMarks: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let marks: [ClearedStop.Mark]

    var body: some View {
        let metrics = GridMetrics(min(dynamicTypeSize, .accessibility1)).onToast
        ChipFlow(isHugging: true) {
            ForEach(marks) { mark in
                HabitGridMark(
                    cell: mark.cell, asToday: true, ring: mark.ring, isLowMood: mark.isLowMood, metrics: metrics)
            }
        }
        .padding(6)
        .background(.card, in: .rect(cornerRadius: metrics.disc / 2 + 6))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        // How many met their target is said in words.
        .accessibilityHidden(true)
    }
}

/// The panda on the toast. On Current Focus its place can change while it's there, as the page scrolls or a habit leaves
/// the list: it fades from one to the other.
private struct CheeringPanda: View {
    let width: CGFloat
    let offset: CGSize

    var body: some View {
        ZStack {
            Panda(.cheering, width: width)
                .offset(offset)
                .transition(.opacity)
                .id(offset.width)
        }
        .animation(.easeInOut(duration: 0.2), value: offset.width)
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
    toasts.append(.recorded(.sentimentEmoji, value: "😟", counts: false, habit: "Journal", on: .now, undo: undo))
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
