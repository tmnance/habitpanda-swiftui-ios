import SwiftData
import SwiftUI

/// A habit on Current Focus: its picture, its name with its progress under it, and the grid's ring at the end, for the day
/// shown. A tap on the name opens the habit's details, and a tap on the ring checks it in, as on the grid. A hold on
/// either opens the day's options. A habit just done stays for a moment with its mark, its name faded, and takes no taps.
/// It takes values and the one model, so a check-in redraws only the row it changed.
struct CurrentFocusRow: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Router.self) private var router
    @State private var isNamePressed = false
    @State private var isRingPressed = false

    let habit: Habit
    let picture: String?
    /// Whether the habit was never checked in.
    let isNew: Bool
    let cell: GridReport.Cell
    /// What the ring says, while the day shown is open.
    let ring: TodayRing?
    let isLowMood: Bool
    /// What a tap on the ring does, for VoiceOver.
    let tapHint: String
    let priority: GridReport.Priority?
    /// What the habit's stars just did, to play on its mark.
    let effect: PriorityEffect?
    /// What the check-in just made in the row set off. The badge is there until the row leaves.
    let celebration: Celebration?
    let progress: Double
    let isLeaving: Bool
    /// Whether it's at the card's top, or its foot, whose corners the row's fill follows while it's pressed.
    let isFirst: Bool
    let isLast: Bool
    let metrics: FocusMetrics
    /// The sizes of the ring and what's in it.
    let marks: GridMetrics
    let focus: CurrentFocusModel

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        // At the accessibility sizes the ring is at the end of the picture's line, over the name, so the name has the row's
        // width.
        let layout =
            isStacked
            ? AnyLayout(ZStackLayout(alignment: .topTrailing)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            name
                .padding(.leading, 16)
                .padding(.trailing, isStacked ? 4 : 0)
                .padding(.top, isStacked ? 0 : 8)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(.rect)
                .onTapGesture(perform: openDetails)
                // Longer than the two-finger feedback hold (0.5 s), as a cell's is.
                .onLongPressGesture(minimumDuration: 0.6) {
                    focus.open(habit)
                } onPressingChanged: { pressing in
                    isNamePressed = pressing
                }

            HabitDayMark(
                cell: cell, asToday: true, priority: priority, ring: ring, isLowMood: isLowMood, effect: effect,
                celebration: celebration, metrics: marks
            )
            .background {
                Circle()
                    .fill(isRingPressed ? Color.controlFill : .clear)
                    .padding(-8)
            }
            .frame(width: marks.disc + 25, height: isStacked ? metrics.row : nil)
            .frame(maxHeight: isStacked ? nil : .infinity)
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
        .frame(minHeight: metrics.row)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            if isNamePressed {
                let top = isFirst ? Theme.cardCorner : 0
                let foot = isLast ? Theme.cardCorner : 0
                UnevenRoundedRectangle(
                    topLeadingRadius: top, bottomLeadingRadius: foot, bottomTrailingRadius: foot, topTrailingRadius: top
                )
                .fill(Color.controlFill)
            }
        }
        .allowsHitTesting(!isLeaving)
        // One stop a habit: Check In is what a double tap does, and the rest are its actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(habit.name)
        .accessibilityValue(
            "\(isNew ? "New, " : "")\(habit.target.progress(progress)) in the last 7 days, \(cell.spokenToday(ring))\(priority == nil ? "" : ", priority")"
        )
        .accessibilityHint(tapHint)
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

    /// The picture is beside the name and the count, or over them at the accessibility sizes, where the name needs the
    /// room to keep its words whole. Its line is as high as a row there, and is there without a picture too, for the ring.
    /// They fade once the habit is done, but the badge doesn't.
    private var name: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let opacity = isLeaving ? 0.55 : 1
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            HabitPictureMark(picture: picture, place: .currentFocus)
                .frame(height: isStacked ? metrics.row : nil)
                .opacity(opacity)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 8) {
                    Text(habit.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.text)
                    if isNew, !isStacked {
                        NewTag()
                    }
                }
                .opacity(opacity)
                if isNew, isStacked {
                    NewTag()
                        .opacity(opacity)
                }
                BadgeAfterWords {
                    Text(habit.target.progress(progress))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.smallText)
                        .opacity(opacity)
                    WeekBadge(celebration: celebration, size: .small)
                }
            }
            .multilineTextAlignment(.leading)
        }
    }

    private func openDetails() {
        router.focusPath.append(habit)
    }
}
