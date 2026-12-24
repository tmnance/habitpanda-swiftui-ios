//
//  CurrentFocusView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 2/11/25.
//

import SwiftData
import SwiftUI

/// What's left to do in this part of the day, on the sky of the hour: the day's stops, with the time of day it's on; its
/// habits in one card, each with its progress and the grid's ring, which checks it in; what's next, with the panda; and
/// Finish Up, floating above the tab bar while the rest scrolls under it. A habit's name opens its details here, so Back
/// comes back.
struct CurrentFocusView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Router.self) private var router

    /// The count on this screen's tab, which follows what the screen says.
    let count: FocusCount

    @State private var focus = CurrentFocusModel()
    @State private var isAddHabitViewPresented = false
    /// The scroll view's height between its bars, so what's next can be at its foot and still scroll.
    @State private var visibleHeight: CGFloat = 0
    /// How high the stops are, with their names, at this text size.
    @State private var topHeight: CGFloat = 0
    @TextScale(.footnote) private var countScale
    /// Whether the time of day's name has scrolled away under the top bar, with the signs over it.
    @State private var isTopGone = false
    /// The habit VoiceOver is on, which it stays near when that habit leaves the list.
    @AccessibilityFocusState private var voiceOverHabit: PersistentIdentifier?

    @Query(sort: TimeWindow.inOrder) private var timeWindows: [TimeWindow]
    @Query(sort: Habit.inOrder) private var habits: [Habit]

    var body: some View {
        @Bindable var router = router
        @Bindable var grid = focus.grid
        let title = title
        let hasTop = hasTop
        NavigationStack(path: $router.focusPath) {
            ScrollView {
                page
                    .frame(maxWidth: .infinity, minHeight: visibleHeight, alignment: .top)
            }
            // Without the room under the bars, which the container's size leaves out.
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.height
            } action: { _, height in
                visibleHeight = height
            }
            .onScrollGeometryChange(for: Bool.self) { [topHeight, nameBottom] geometry in
                // Not before the stops are measured, so they're there as the screen opens.
                topHeight > 0 && geometry.contentOffset.y + geometry.contentInsets.top > nameBottom
            } action: { _, isGone in
                isTopGone = isGone
            }
            // The iPhone's own ends in a line, which cuts the card.
            .scrollEdgeEffectStyle(.soft, for: .top)
            // Inside Finish Up's inset, so the toast shows above it.
            .toastView(toast: $grid.toast)
            .safeAreaInset(edge: .bottom, spacing: 0) { finishUp }
            .skyBackground(.currentFocus, horizon: hasTop ? horizon : nil, isOpen: isOpen)
            // The navigation title names the screen for VoiceOver; the title item draws it, once the stops aren't there
            // to.
            .navigationTitle(title.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text(title.name)
                        .titleStyle(.bar)
                        .modifier(Shown(when: !hasTop || isTopGone))
                }
                if let count = title.count {
                    ToolbarItem(placement: .subtitle) {
                        Text(count)
                            .font(.footnote)
                            .monospacedDigit()
                            .foregroundStyle(.skySmallText)
                            .modifier(Shown(when: !hasTop || isTopGone))
                    }
                }
            }
            .navigationDestination(for: Habit.self) { habit in
                // A page of its own for each habit: its grid reads only the habit it was opened for.
                HabitDetailsView(habit: habit)
                    .id(habit.persistentModelID)
            }
            .navigationDestination(for: HabitCheckIns.self) { checkIns in
                AllCheckInsView(habit: checkIns.habit)
            }
            .sheet(item: $grid.openDay) { openDay in
                DaySheet(openDay: openDay, grid: focus.grid)
            }
            .sheet(isPresented: $isAddHabitViewPresented) {
                HabitAddEditView()
            }
            .modifier(FocusDayCloser(grid: focus.grid))
            .onAppear(perform: load)
            .onNewDay { load() }
            .onReminderAnswered(perform: load)
            // A habit added, deleted, or reordered elsewhere, or a time window changed.
            .onChange(of: habits) { load() }
            .onChange(of: timeWindows) { load() }
            // A check-in is announced and the focus stays where it was: on the habit that takes the done one's place.
            .onChange(of: focus.plan?.habits.map(\.persistentModelID) ?? []) { shown, kept in
                if let habit = voiceOverHabit, !kept.contains(habit) {
                    voiceOverHabit = CurrentFocusModel.neighbor(of: habit, in: shown, keeping: kept)
                }
            }
            .onChange(of: focus.plan.map { _ in focus.left }) { _, left in
                if let left {
                    count.show(left)
                }
            }
        }
    }

    private func load() {
        focus.load(timeWindows: timeWindows, habits: habits, context: modelContext)
    }
}

// MARK: - What it shows
extension CurrentFocusView {
    /// The room between the stops' names and the card, which the far peaks' tree line is in.
    private static let roomUnderTop: CGFloat = 11

    /// The top bar's title and the line under it.
    private var title: (name: String, count: String?) {
        guard !habits.isEmpty, let plan = focus.plan else { return ("Current Focus", nil) }
        return (plan.title, plan.window == nil ? nil : CurrentFocusPlan.count(focus.left))
    }

    /// Whether the page starts with the stops, or, at the accessibility sizes, with yesterday's name and count, which the
    /// top bar has at the others.
    private var hasTop: Bool {
        guard !habits.isEmpty, let plan = focus.plan else { return false }
        return !plan.stops.isEmpty || (dynamicTypeSize.isAccessibilitySize && plan.window != nil)
    }

    /// Whether the page has no card, so nothing stands on the sky's horizon.
    private var isOpen: Bool {
        habits.isEmpty || focus.plan?.habits.isEmpty == true
    }

    /// Once the page has scrolled this far, the bar's own title takes the stops' place, so one of the two can always be
    /// read.
    private var nameBottom: CGFloat {
        FocusTop.nameBottom(height: topHeight, hasCount: focus.plan?.window != nil, countScale: countScale)
    }

    /// How far under the top bar the card starts, which the sky's far peaks stand on.
    private var horizon: CGFloat {
        max(SkyScreen.currentFocus.horizon, (topHeight - FocusTop.rise + Self.roomUnderTop).rounded())
    }

    @ViewBuilder private var page: some View {
        if habits.isEmpty {
            NoHabitsYet { isAddHabitViewPresented = true }
                .frame(minHeight: visibleHeight)
        } else if let plan = focus.plan {
            VStack(spacing: 0) {
                top(plan)
                if !plan.habits.isEmpty {
                    FocusList(habits: plan.habits, canUndo: plan.canUndo, focus: focus, voiceOverHabit: $voiceOverHabit)
                    Spacer(minLength: 16)
                } else {
                    Spacer(minLength: 16)
                    message(plan)
                    Spacer(minLength: 16)
                }
                if let whatsNext = plan.whatsNext {
                    WhatsNextView(whatsNext: whatsNext)
                }
            }
        }
    }

    /// The stops, over the top bar's own room, and the room under them. The first card starts at one place whether or not
    /// there are any.
    @ViewBuilder private func top(_ plan: CurrentFocusPlan) -> some View {
        if hasTop {
            let isYesterday = plan.isForYesterday
            FocusTop(
                stops: plan.stops, title: plan.window == nil ? nil : plan.title,
                count: isYesterday ? CurrentFocusPlan.count(focus.left) : CurrentFocusPlan.countNow(focus.left),
                spoken: isYesterday
                    ? "\(plan.title), \(CurrentFocusPlan.count(focus.left))" : plan.spokenStops(left: focus.left)
            )
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                topHeight = $0
            }
            .padding(.top, -FocusTop.rise)
            .frame(height: horizon, alignment: .top)
        } else {
            Color.clear.frame(height: SkyScreen.currentFocus.horizon)
        }
    }

    /// Nothing is left in the window, and what's next is said in its own place. Or every window is finished: everything is
    /// done, or how many habits are left, with the way to them, as the grid counts them.
    @ViewBuilder private func message(_ plan: CurrentFocusPlan) -> some View {
        if let window = plan.window {
            FocusMessage(
                title: plan.isForYesterday ? "Nothing Left Yesterday" : "Nothing Left This \(window.displayName)"
            ) {
                if plan.canUndo {
                    UndoLastFinish(focus: focus)
                }
            }
        } else {
            let left = focus.grid.report.leftToday
            FocusMessage(
                title: left == 0
                    ? "All Done Today" : left == 1 ? "1 Habit Is Left Today" : "\(left) Habits Are Left Today",
                sentence: left == 0
                    ? "Every time of day is finished, and nothing is left."
                    : "Every time of day is finished. What's left is on All Habits."
            ) {
                if left > 0 {
                    Button {
                        router.tab = .allHabits
                    } label: {
                        Text("All Habits")
                            .frame(minWidth: 138)
                    }
                    .buttonStyle(.second)
                }
                if plan.canUndo {
                    UndoLastFinish(focus: focus)
                }
            }
        }
    }

    @ViewBuilder private var finishUp: some View {
        if !habits.isEmpty, let plan = focus.plan, let window = plan.window {
            FinishUpButton(
                name: "Finish Up \(plan.isForYesterday ? "Yesterday" : window.displayName)",
                isNothingLeft: focus.left == 0, focus: focus)
        }
    }
}

/// The stops, or the top bar's title and count, whichever has the other's place now. VoiceOver reads only that one.
private struct Shown: ViewModifier {
    let isShown: Bool

    init(when isShown: Bool) {
        self.isShown = isShown
    }

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .animation(.easeInOut(duration: 0.15), value: isShown)
            .accessibilityHidden(!isShown)
    }
}

/// The habits left in the time of day shown, in one card with a line between them, and Undo Last Finish after the last.
private struct FocusList: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let habits: [Habit]
    let canUndo: Bool
    let focus: CurrentFocusModel
    @AccessibilityFocusState.Binding var voiceOverHabit: PersistentIdentifier?

    var body: some View {
        VStack(spacing: 12) {
            card
            if canUndo {
                UndoLastFinish(focus: focus)
            }
        }
        // A done habit fades out, and what's under it moves up; with Reduce Motion, quickly and without a spring.
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .default, value: habits.map(\.persistentModelID))
    }

    private var card: some View {
        let marks = GridMetrics(dynamicTypeSize).onCurrentFocus
        let metrics = FocusMetrics(dynamicTypeSize)
        let first = habits.first?.persistentModelID
        let last = habits.last?.persistentModelID
        let dayOffset = focus.day?.offset ?? 0
        return VStack(spacing: 0) {
            ForEach(habits, id: \.persistentModelID) { habit in
                let row = focus.grid.report.row(for: habit)
                CurrentFocusRow(
                    habit: habit, picture: row.picture, isNew: row.isNew, cell: row.cell(dayOffset),
                    ring: row.ring(dayOffset), isLowMood: row.isLowMood(dayOffset),
                    tapHint: row.tapHint(dayOffset), priority: row.priority(dayOffset),
                    effect: focus.grid.effect(on: habit), progress: row.progress,
                    isLeaving: focus.leaving.contains(habit.persistentModelID),
                    isFirst: habit.persistentModelID == first, isLast: habit.persistentModelID == last,
                    metrics: metrics, marks: marks, focus: focus
                )
                .overlay(alignment: .top) {
                    if habit.persistentModelID != first {
                        RowDivider()
                    }
                }
                .accessibilityFocused($voiceOverHabit, equals: habit.persistentModelID)
                .transition(.opacity)
            }
        }
        .background(.card, in: .rect(cornerRadius: Theme.cardCorner))
        .padding(.horizontal, 16)
    }
}

/// Goes back one time of day, there once something is finished.
private struct UndoLastFinish: View {
    let focus: CurrentFocusModel

    var body: some View {
        Button("Undo Last Finish") { focus.undoLastFinish() }
            .buttonStyle(.text)
    }
}

/// What the screen says in the list's place, right on the sky.
private struct FocusMessage<Buttons: View>: View {
    let title: String
    var sentence: String?
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(spacing: 14) {
            Text(title)
                .titleStyle(.message)
                .foregroundStyle(.text)
            if let sentence {
                Text(sentence)
                    .font(.subheadline)
                    .foregroundStyle(.skySmallText)
            }
            buttons
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
    }
}

/// What Finish Up leads to, just above it: the next time of day, the habits due then, and the panda, standing on Finish
/// Up's edge with an arm out toward them. At the accessibility sizes the words have the page's width, without it.
private struct WhatsNextView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @TextScale(.subheadline) private var scale

    /// Two lines, so one alone is where the first of two would be.
    private static let twoLines: CGFloat = 38

    let whatsNext: CurrentFocusPlan.WhatsNext

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        HStack(alignment: .bottom, spacing: 16) {
            words
                .frame(maxWidth: .infinity, minHeight: Self.twoLines * scale, alignment: .topLeading)
                .padding(.bottom, isStacked ? 12 : FocusMetrics.roomUnderNext)
            if !isStacked {
                Panda(.standing, width: 96)
            }
        }
        .padding(.leading, isStacked ? 16 : 32)
        .padding(.trailing, isStacked ? 16 : 28)
        .padding(.bottom, FocusMetrics.roomUnderPanda)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if let emoji = whatsNext.emoji {
                    TimeOfDaySign(emoji: emoji, size: 17 * scale)
                        .foregroundStyle(.skySmallText)
                        // Its middle a little above the words' line, as a letter's is.
                        .alignmentGuide(.firstTextBaseline) { [scale] in $0[.bottom] - 3 * scale }
                }
                Text(whatsNext.title)
                    .fontWeight(.semibold)
                    .foregroundStyle(.text)
            }
            if let habits = whatsNext.habits {
                Text(habits)
                    .foregroundStyle(.skySmallText)
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

/// Finish Up names the time of day, or at the accessibility sizes says only "Finish Up". It's filled once nothing is left.
private struct FinishUpButton: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let name: String
    let isNothingLeft: Bool
    let focus: CurrentFocusModel

    var body: some View {
        Group {
            if isNothingLeft {
                button.buttonStyle(.main)
            } else {
                button.buttonStyle(.outlined)
            }
        }
        .accessibilityLabel(name)
        .compositingGroup()
        .shadow(color: Theme.finishUpShadow, radius: 10, y: 8)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private var button: some View {
        Button {
            focus.finishUp()
        } label: {
            Text(dynamicTypeSize.isAccessibilitySize ? "Finish Up" : name)
                .frame(maxWidth: .infinity)
        }
    }
}

/// Closes the day's options when a reminder's habit opens on All Habits, since they would cover it. Apart from the
/// screen, so a change of tab doesn't draw it again.
private struct FocusDayCloser: ViewModifier {
    @Environment(Router.self) private var router
    let grid: HabitGridModel

    func body(content: Content) -> some View {
        content.onChange(of: router.tab) { grid.openDay = nil }
    }
}

#Preview {
    CurrentFocusView(count: FocusCount())
        .modelContainer(.preview)
        .environment(Router())
        .fontDesign(.rounded)
}

#Preview("Largest text") {
    CurrentFocusView(count: FocusCount())
        .modelContainer(.preview)
        .environment(Router())
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility5)
}
