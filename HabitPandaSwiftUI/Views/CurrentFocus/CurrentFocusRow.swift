import SwiftData
import SwiftUI

/// A habit on Current Focus: its name, with its progress under it, and the grid's ring at the end, for the day shown. A
/// tap on the name opens the habit's details, and a tap on the ring checks it in, as on the grid. A hold on either
/// opens the day's options. A habit just done stays for a moment with its mark, its name faded, and takes no taps. It
/// takes values and the one model, so a check-in redraws only the row it changed.
struct CurrentFocusRow: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Router.self) private var router
    @State private var isNamePressed = false
    @State private var isRingPressed = false

    let habit: Habit
    let cell: GridReport.Cell
    let priority: GridReport.Priority?
    /// What the habit's stars just did, to play on its mark.
    let effect: PriorityEffect?
    let progress: Int
    let isLeaving: Bool
    let metrics: GridMetrics
    let focus: CurrentFocusModel

    var body: some View {
        // At the accessibility sizes the name wraps, and the ring stays beside its first line.
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let target = Int(habit.frequencyPerWeek)
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.text)
                Text("\(progress) of \(target)")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.smallText)
            }
            .multilineTextAlignment(.leading)
            .padding(.leading, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .opacity(isLeaving ? 0.55 : 1)
            .contentShape(.rect)
            .onTapGesture(perform: openDetails)
            // Longer than the two-finger feedback hold (0.5 s), as a cell's is.
            .onLongPressGesture(minimumDuration: 0.6) {
                focus.open(habit)
            } onPressingChanged: { pressing in
                isNamePressed = pressing
            }

            HabitDayMark(cell: cell, asToday: true, priority: priority, effect: effect, metrics: metrics)
                .background {
                    Circle()
                        .fill(isRingPressed ? Color.controlFill : .clear)
                        .padding(-8)
                }
                .padding(.top, isStacked ? 8 : 0)
                .frame(width: metrics.disc + (isStacked ? 62 : 25))
                .frame(maxHeight: .infinity, alignment: isStacked ? .top : .center)
                .contentShape(.rect)
                .onTapGesture {
                    focus.tap(habit, context: modelContext)
                }
                .onLongPressGesture(minimumDuration: 0.6) {
                    focus.open(habit)
                } onPressingChanged: { pressing in
                    isRingPressed = pressing
                }
        }
        .padding(.trailing, 12)
        .frame(minHeight: 64)
        .fixedSize(horizontal: false, vertical: true)
        .background(isNamePressed ? Color.controlFill : .clear)
        .allowsHitTesting(!isLeaving)
        // One stop a habit: Check In is what a double tap does, and the rest are its actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(habit.name)
        .accessibilityValue(
            "\(progress) of \(target) in the last 7 days, \(cell.spoken)\(priority == nil ? "" : ", priority")"
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("focusRow")
        .accessibilityAction {
            focus.tap(habit, context: modelContext)
        }
        .accessibilityAction(named: "Day Options") {
            focus.open(habit)
        }
        .accessibilityAction(named: "Details", openDetails)
    }

    private func openDetails() {
        router.focusPath.append(habit)
    }
}
