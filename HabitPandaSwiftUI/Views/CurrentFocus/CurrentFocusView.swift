//
//  CurrentFocusView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 2/11/25.
//

import SwiftData
import SwiftUI

/// What's left to do in this part of the day: the time of day in the top bar, with the day and the count under it; its
/// habits in one card, each with its progress and the grid's ring, which checks it in; and Finish Up, floating above
/// the tab bar while the habits scroll under it. A habit's name opens its details here, so Back comes back.
struct CurrentFocusView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Router.self) private var router

    @State private var focus = CurrentFocusModel()
    @State private var isAddHabitViewPresented = false
    /// The scroll view's height between its bars, so a message can be centered in it and still scroll.
    @State private var visibleHeight: CGFloat = 0
    /// The habit VoiceOver is on, which it stays near when that habit leaves the list.
    @AccessibilityFocusState private var voiceOverHabit: PersistentIdentifier?

    @Query(sort: TimeWindow.inOrder) private var timeWindows: [TimeWindow]
    @Query(sort: Habit.inOrder) private var habits: [Habit]

    var body: some View {
        @Bindable var router = router
        @Bindable var grid = focus.grid
        let metrics = GridMetrics(dynamicTypeSize)
        let title = title
        NavigationStack(path: $router.focusPath) {
            ScrollView {
                page(metrics, title: title)
                    .frame(maxWidth: .infinity, minHeight: visibleHeight, alignment: .top)
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom
            } action: { _, height in
                visibleHeight = height
            }
            // Inside Finish Up's inset, so the toast shows above it.
            .toastView(toast: $grid.toast)
            .safeAreaInset(edge: .bottom, spacing: 0) { finishUp }
            .background(.page)
            // The navigation title names the screen for VoiceOver; the title item draws it, in the app's rounded type.
            .navigationTitle(title.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text(title.name)
                        .font(.headline)
                }
                if let detail = title.detail {
                    ToolbarItem(placement: .subtitle) {
                        Text(detail)
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.smallText)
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
        }
    }

    private func load() {
        focus.load(timeWindows: timeWindows, habits: habits, context: modelContext)
    }
}

// MARK: - What it shows
extension CurrentFocusView {
    /// The top bar's title and the line under it.
    private var title: (name: String, detail: String?) {
        guard !habits.isEmpty, let plan = focus.plan else { return ("Current Focus", nil) }
        let left = focus.left
        switch plan.focus {
        case .wrapUpYesterday:
            return ("Yesterday", left == 0 ? "None left" : "\(left) left")
        case .window(let window, _):
            let name = [window.displayEmoji, window.displayName].filter { !$0.isEmpty }.joined(separator: " ")
            return (name, left == 0 ? "Today, none left" : "Today, \(left) left")
        case .done:
            return ("Today", "Every time of day is finished")
        }
    }

    @ViewBuilder private func page(_ metrics: GridMetrics, title: (name: String, detail: String?)) -> some View {
        if habits.isEmpty {
            NoHabitsYet { isAddHabitViewPresented = true }
                .frame(minHeight: visibleHeight)
        } else if let plan = focus.plan {
            if case .done = plan.focus {
                dayFinished(canUndo: plan.canUndo)
            } else if plan.habits.isEmpty {
                nothingLeft(in: plan)
            } else {
                list(plan, metrics, title: title)
            }
        }
    }

    /// The habits left, in one card, and Undo Last Finish after the last. At the accessibility sizes, where the top
    /// bar's text stops growing, the time of day and the count are on the page too.
    private func list(
        _ plan: CurrentFocusPlan, _ metrics: GridMetrics, title: (name: String, detail: String?)
    ) -> some View {
        let first = plan.habits.first?.persistentModelID
        let dayOffset = focus.day?.offset ?? 0
        return VStack(spacing: 0) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.name)
                        .font(.title.bold())
                        .foregroundStyle(.text)
                    if let detail = title.detail {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(.smallText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                ForEach(plan.habits, id: \.persistentModelID) { habit in
                    let row = focus.grid.report.row(for: habit)
                    CurrentFocusRow(
                        habit: habit, cell: row.cell(dayOffset), priority: row.priority(dayOffset),
                        effect: focus.grid.effect(on: habit), progress: row.progress,
                        isLeaving: focus.leaving.contains(habit.persistentModelID), metrics: metrics, focus: focus
                    )
                    .overlay(alignment: .top) {
                        if habit.persistentModelID != first {
                            Rectangle().fill(.hairline).frame(height: 1).padding(.leading, 16)
                        }
                    }
                    .accessibilityFocused($voiceOverHabit, equals: habit.persistentModelID)
                    .transition(.opacity)
                }
            }
            .background(.card, in: .rect(cornerRadius: 26))
            .padding(.horizontal, 16)
            // A done habit fades out; with Reduce Motion, quickly and without a spring.
            .animation(
                reduceMotion ? .easeInOut(duration: 0.2) : .default, value: plan.habits.map(\.persistentModelID))
            if plan.canUndo {
                undoLastFinish
                    .padding(.top, 12)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 16)
    }

    /// Nothing is left in the window, and where Finish Up goes next.
    private func nothingLeft(in plan: CurrentFocusPlan) -> some View {
        let name = plan.window?.displayName ?? ""
        return message(
            plan.isForYesterday ? "Nothing Left Yesterday" : "Nothing Left This \(name)",
            plan.next.map { "\($0.displayName) is next." } ?? "Finish Up ends the day."
        ) {
            if plan.canUndo {
                undoLastFinish
            }
        }
    }

    /// Every window is finished: everything is done, or how many habits are left, with the way to them, as the grid
    /// counts them.
    private func dayFinished(canUndo: Bool) -> some View {
        let left = focus.grid.report.leftToday
        return message(
            left == 0
                ? "All Done Today" : left == 1 ? "1 Habit Is Left Today" : "\(left) Habits Are Left Today",
            left == 0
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
            if canUndo {
                undoLastFinish
            }
        }
    }

    private func message(
        _ title: String, _ sentence: String, @ViewBuilder buttons: () -> some View
    ) -> some View {
        VStack(spacing: 14) {
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(.text)
            Text(sentence)
                .font(.subheadline)
                .foregroundStyle(.smallText)
            buttons()
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, minHeight: visibleHeight)
    }

    private var undoLastFinish: some View {
        Button("Undo Last Finish") { focus.undoLastFinish() }
            .buttonStyle(.text)
    }

    /// Finish Up names the window, or at the accessibility sizes says only "Finish Up". It's filled once nothing is
    /// left.
    @ViewBuilder private var finishUp: some View {
        if !habits.isEmpty, let plan = focus.plan, let window = plan.window {
            let name = "Finish Up \(plan.isForYesterday ? "Yesterday" : window.displayName)"
            let label = Text(dynamicTypeSize.isAccessibilitySize ? "Finish Up" : name)
                .frame(maxWidth: .infinity)
            Group {
                if focus.left == 0 {
                    Button {
                        focus.finishUp()
                    } label: {
                        label
                    }
                    .buttonStyle(.main)
                } else {
                    Button {
                        focus.finishUp()
                    } label: {
                        label
                    }
                    .buttonStyle(.outlined)
                }
            }
            .accessibilityLabel(name)
            .compositingGroup()
            .shadow(color: Theme.floatingShadow, radius: 10, y: 6)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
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
    CurrentFocusView()
        .modelContainer(.preview)
        .environment(Router())
        .fontDesign(.rounded)
}

#Preview("Largest text") {
    CurrentFocusView()
        .modelContainer(.preview)
        .environment(Router())
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility5)
}
