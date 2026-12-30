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
/// Finish Up, floating above the tab bar. The stops and Finish Up stay put, and the rest scrolls under both. A habit's
/// name opens its details here, so Back comes back.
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
    /// Where the stops are on the screen, for what a finger taps on them.
    @State private var stopsPlace = StopsPlace()
    /// The page's height, and the room between the list and its foot, for the panda on a toast.
    @State private var room = FocusRoom()
    /// The habit VoiceOver is on, which it stays near when that habit leaves the list.
    @AccessibilityFocusState private var voiceOverHabit: PersistentIdentifier?

    @Query(sort: TimeWindow.inOrder) private var timeWindows: [TimeWindow]
    @Query(filter: #Predicate<Habit> { $0.setAsideDayRaw == nil }, sort: Habit.inOrder) private var habits: [Habit]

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
            // What scrolls goes behind Finish Up and stays there: without this it shows again under the button, beside
            // the tab bar.
            // The stops are right on the sky, so the list is cut off where their room ends, on the tree line.
            .clipShape(
                UnderTheStops(
                    isCutAtTop: topStays, reach: hasFinishUp ? Theme.buttonHeight(dynamicTypeSize) / 2 : nil)
            )
            .scrollEdgeEffectHidden(topStays, for: .top)
            // A page that fits doesn't move at all.
            .scrollBounceBehavior(.basedOnSize)
            // Without the room under the bars, which the container's size leaves out.
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.height
            } action: { _, height in
                visibleHeight = height
            }
            .onScrollGeometryChange(for: Bool.self) { [topHeight, nameBottom, topStays] geometry in
                // Not before the stops are measured, so they're there as the screen opens.
                !topStays && topHeight > 0
                    && geometry.contentOffset.y + geometry.contentInsets.top > nameBottom
            } action: { _, isGone in
                isTopGone = isGone
            }
            // Inside Finish Up's inset, so the toast shows above it.
            .modifier(
                FocusToast(
                    toast: $grid.toast, hasFinishUp: hasFinishUp,
                    room: focus.plan?.habits.isEmpty == false ? room : nil, visibleHeight: visibleHeight)
            )
            .safeAreaInset(edge: .bottom, spacing: 0) { finishUp }
            .safeAreaInset(edge: .top, spacing: 0) {
                if topStays, let plan = focus.plan {
                    top(plan)
                }
            }
            .skyBackground(.currentFocus, horizon: hasTop ? horizon : nil, isOpen: isOpen)
            // The navigation title names the screen for VoiceOver; the title item draws it, once the stops aren't there
            // to.
            .navigationTitle(title.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text(title.name)
                        .titleStyle(.bar)
                        .foregroundStyle(.text)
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
            .onCheckedInElsewhere(perform: load)
            .showsHealthNews(on: .currentFocus, toast: $grid.toast)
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
        // In front of the top bar, and gone as soon as a habit's page is there, whose bar has Back.
        .overlay {
            if router.focusPath.isEmpty, hasTop, !isTopGone, let plan = focus.plan {
                StopTaps(stops: plan.stops, place: stopsPlace) { focus.goBack(to: $0) }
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

    /// Whether the top stays put, with the list under it. With no habits there's nothing to scroll.
    private var topStays: Bool {
        !habits.isEmpty && focus.plan != nil && FocusTop.stays(at: dynamicTypeSize)
    }

    /// Whether the page has no card, so nothing stands on the sky's horizon.
    private var isOpen: Bool {
        habits.isEmpty || focus.plan?.habits.isEmpty == true
    }

    /// Where the stops scroll with the page, how far it scrolls before the bar's own title takes their place, so one of
    /// the two can always be read.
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
                if !topStays {
                    top(plan)
                }
                if !plan.habits.isEmpty {
                    FocusList(habits: plan.habits, focus: focus, voiceOverHabit: $voiceOverHabit, room: $room)
                    Spacer(minLength: 16)
                } else {
                    Spacer(minLength: 16)
                    message(plan)
                    Spacer(minLength: 16)
                }
                if plan.window != nil {
                    WhatsNextView(whatsNext: plan.whatsNext, grid: focus.grid)
                }
            }
            .coordinateSpace(.named(FocusRoom.space))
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
                    ? "\(plan.title), \(CurrentFocusPlan.count(focus.left))" : plan.spokenStops(left: focus.left),
                place: stopsPlace, goBack: { focus.goBack(to: $0) }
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
                title: plan.isForYesterday ? "Nothing Left Yesterday" : "Nothing Left This \(window.displayName)")
        } else {
            let left = focus.grid.report.leftToday
            FocusMessage(
                title: left == 0
                    ? "All Done Today" : left == 1 ? "1 Habit Is Left Today" : "\(left) Habits Are Left Today",
                sentence: left == 0
                    ? "Every time of day is finished, and nothing is left."
                    : "Every time of day is finished. What's left is on All Habits.",
                openAllHabits: left == 0 ? nil : { router.tab = .allHabits })
        }
    }

    private var hasFinishUp: Bool { !habits.isEmpty && focus.plan?.window != nil }

    @ViewBuilder private var finishUp: some View {
        if !habits.isEmpty, let plan = focus.plan, let name = plan.finishWords(),
            let words = plan.finishWords(isShort: dynamicTypeSize.isAccessibilitySize)
        {
            FinishUpButton(name: name, words: words, isNothingLeft: focus.left == 0, focus: focus)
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

/// Everything from a view's top edge, where the stops' room ends, down to the middle of Finish Up, whose top edge is the
/// view's foot, and past the view's sides. When the stops scroll with the page, from far above it. Without Finish Up,
/// past its foot too, to the foot of the screen.
nonisolated private struct UnderTheStops: Shape {
    let isCutAtTop: Bool
    /// How far under the view's foot the middle of Finish Up is, or nil without the button.
    let reach: CGFloat?

    func path(in rect: CGRect) -> Path {
        let above: CGFloat = isCutAtTop ? 0 : 400
        return Path(
            CGRect(
                x: rect.minX - 100, y: rect.minY - above, width: rect.width + 200,
                height: rect.height + above + (reach ?? 400)))
    }
}

/// The screen's toasts, just above Finish Up. A view of its own, since where the panda stands on one follows the scroll:
/// the page isn't drawn again for that.
private struct FocusToast: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// How far the page is scrolled.
    @State private var scrolled: CGFloat = 0
    /// Whether the toast that's up came with Finish Up under it.
    @State private var cameOverFinishUp = false

    @Binding var toast: FancyToast?
    let hasFinishUp: Bool
    /// Nil when there's no list, so nothing is in the panda's way.
    let room: FocusRoom?
    let visibleHeight: CGFloat

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                (geometry.contentOffset.y + geometry.contentInsets.top).rounded()
            } action: { _, scrolled in
                self.scrolled = scrolled
            }
            .onChange(of: toast) {
                if toast != nil {
                    cameOverFinishUp = hasFinishUp
                }
            }
            .toastView(toast: $toast, place: place)
    }

    private var place: ToastPlace {
        guard hasFinishUp else {
            return cameOverFinishUp
                ? .whereFinishUpWas(height: Theme.buttonHeight(dynamicTypeSize) + FocusMetrics.roomUnderFinishUp)
                : .aboveTabBar
        }
        guard let room else { return .aboveFinishUp(room: .infinity) }
        // The last ring is a little above the list's end.
        let underRing = (FocusMetrics(dynamicTypeSize).row - GridMetrics(dynamicTypeSize).onCurrentFocus.disc) / 2
        return .aboveFinishUp(room: room.overFinishUp(visibleHeight: visibleHeight, scrolled: scrolled) + underRing)
    }
}

/// The habits left in the time of day shown, in one card with a line between them.
private struct FocusList: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let habits: [Habit]
    let focus: CurrentFocusModel
    @AccessibilityFocusState.Binding var voiceOverHabit: PersistentIdentifier?
    @Binding var room: FocusRoom

    var body: some View {
        card
            .onGeometryChange(for: FocusRoom.self) { card in
                let page = card.bounds(of: .named(FocusRoom.space)) ?? .zero
                return FocusRoom(page: page.height, underList: page.maxY - card.size.height)
            } action: {
                room = $0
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
                    effect: focus.grid.effect(on: habit), celebration: focus.celebration(of: habit),
                    progress: row.progress,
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

/// What the screen says in the list's place, right on the sky, with the way to All Habits when what's left is there.
private struct FocusMessage: View {
    let title: String
    var sentence: String?
    var openAllHabits: (() -> Void)?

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
            if let openAllHabits {
                Button(action: openAllHabits) {
                    Text("All Habits")
                        .frame(minWidth: 138)
                }
                .buttonStyle(.second)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
    }
}

/// What Finish Up leads to, just above it: the next time of day, the habits due then, and the panda, standing on Finish
/// Up's edge with an arm out toward them. On the day's last time of day the button says what it does, so the panda is
/// there alone. It steps aside for a toast, which is over its place and may have the panda on it. At the accessibility
/// sizes the words have the page's width, without it.
private struct WhatsNextView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @TextScale(.subheadline) private var scale

    /// Two lines, so one alone is where the first of two would be.
    private static let twoLines: CGFloat = 38

    let whatsNext: CurrentFocusPlan.WhatsNext?
    let grid: HabitGridModel

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        HStack(alignment: .bottom, spacing: 16) {
            if let whatsNext {
                words(whatsNext)
                    .frame(maxWidth: .infinity, minHeight: Self.twoLines * scale, alignment: .topLeading)
                    .padding(.bottom, isStacked ? 12 : FocusMetrics.roomUnderNext)
            } else {
                Spacer(minLength: 0)
            }
            if !isStacked {
                StandingPanda(grid: grid)
            }
        }
        .padding(.leading, isStacked ? 16 : 32)
        .padding(.trailing, isStacked ? 16 : 28)
        .padding(.bottom, FocusMetrics.roomUnderPanda)
    }

    private func words(_ whatsNext: CurrentFocusPlan.WhatsNext) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                TimeOfDaySign(emoji: whatsNext.emoji, size: 17 * scale)
                    .foregroundStyle(.skySmallText)
                    // Its middle a little above the words' line, as a letter's is.
                    .alignmentGuide(.firstTextBaseline) { [scale] in $0[.bottom] - 3 * scale }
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

/// The panda beside what's next, which isn't there while a toast shows. Its room is kept, so nothing moves. Apart from the
/// words, so a toast draws only it again.
struct StandingPanda: View {
    let grid: HabitGridModel

    var body: some View {
        let isAside = grid.toast != nil
        Panda(.standing, width: 96)
            .opacity(isAside ? 0 : 1)
            .animation(.easeInOut(duration: 0.2), value: isAside)
    }
}

/// Finish Up, which is End the Day on the day's last time of day. It's filled once nothing is left.
private struct FinishUpButton: View {
    /// What VoiceOver says, whole at every text size, and what the button has room for.
    let name: String
    let words: String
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
        .padding(.bottom, FocusMetrics.roomUnderFinishUp)
    }

    private var button: some View {
        Button {
            focus.finishUp()
        } label: {
            Text(words)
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
