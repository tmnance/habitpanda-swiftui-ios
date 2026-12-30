//
//  HabitListCheckInGridView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/2/22.
//

import SwiftData
import SwiftUI

struct HabitListCheckInGridView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var grid = HabitGridModel()
    @State private var isFirstLoad = true
    @State private var isAddHabitViewPresented = false
    @State private var isReorderHabitsViewPresented = false

    /// The habits in order. SwiftData loads which time windows each habit has with them, in one query, and each
    /// window the first time a row draws it. Prefetching the windows saves those at launch but adds queries each time
    /// this query runs again after a save, as it does after a check-in from Current Focus.
    @Query(sort: Habit.inOrder) private var allHabits: [Habit]

    /// The ones on the grid. The others are a line after the last of them.
    private var habits: [Habit] { allHabits.filter { !$0.isSetAside } }

    private let days: [GridDay]

    /// `startDate` and `endDate` are the starts of the first day and of today in `calendar`, the phone's where it is. In
    /// another one they'd be other days, west of it the ones before.
    init(startDate: Date, endDate: Date, calendar: Calendar = .current) {
        days = GridDay.days(from: startDate, through: endDate, calendar: calendar)
    }

    var body: some View {
        let drawn = GridMetrics(dynamicTypeSize)
        let habits = habits
        let setAsideCount = allHabits.count - habits.count
        Group {
            if habits.isEmpty {
                NoHabitsYet { isAddHabitViewPresented = true }
            } else {
                GeometryReader { geometry in
                    let metrics = drawn.filling(geometry.size.width)
                    let gridWidth = CGFloat(days.count) * metrics.cellWidth
                    ScrollViewReader { proxy in
                        ScrollView([.horizontal, .vertical]) {
                            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                                RoomAboveGrid(width: gridWidth)
                                Section {
                                    ForEach(habits) { habit in
                                        let celebration = grid.celebration(of: habit)
                                        HabitGridRow(
                                            habit: habit,
                                            row: grid.report.row(for: habit),
                                            days: days,
                                            openDayOffset: openDayOffset(of: habit),
                                            metrics: metrics,
                                            isCloser: GridMetrics.isCloser(habitCount: habits.count),
                                            visibleWidth: geometry.size.width,
                                            effect: grid.effect(on: habit),
                                            celebration: celebration,
                                            grid: grid
                                        )
                                        // Its sparks and its badge reach over the next habit's line.
                                        .zIndex(celebration == nil ? 0 : 1)
                                    }
                                } header: {
                                    HabitGridHeader(
                                        days: days, metrics: metrics, openDayOffset: grid.openDay?.day.offset
                                    )
                                    .overlay(alignment: .top) { GridRowDivider() }
                                    .zIndex(2)
                                }
                            }
                            // Said, though the rows have it already. A column can be a quarter of a point wider than
                            // drawn, and the scroll view rounds the grid's own width to a pixel: laid out at another
                            // width than it was measured at, the stack never counts the rows it has built. It goes on
                            // guessing its height from the average of what's in it, and the scroll ends above the last
                            // habit's days.
                            .frame(width: gridWidth)
                            // Once, behind every row, so they run through each habit's line. They end with the last
                            // habit, and the sky's foot is below it.
                            .background(alignment: .topLeading) {
                                GridColumnFills(days: days, metrics: metrics)
                                    .padding(.top, RoomAboveGrid.height)
                            }
                            // Past the grid's sides too, so no sky shows there if the grid is ever moved past them.
                            .background {
                                Rectangle()
                                    .fill(.grid)
                                    .padding(.horizontal, -geometry.size.width)
                                    .padding(.top, RoomAboveGrid.height)
                            }
                            .modifier(
                                SetAsideFoot(
                                    count: setAsideCount, visibleWidth: geometry.size.width, gridWidth: gridWidth)
                            )
                            .frame(minHeight: geometry.size.height, alignment: .top)
                            // The first day, today, the room above the dates, and the last habit are where it ends.
                            .stopsScrollAtEdges()
                            .id("checkInGrid")
                        }
                        // The same for habits that all fit, in SwiftUI's own words: they don't move up or down at all.
                        .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                        // Habits scrolled under the dates don't show in the sky above them. It never changes: an update
                        // to what holds a scroll view, while it settles, leaves the grid wherever it was.
                        .scrollEdgeEffectHidden(for: .top)
                        .clipShape(BelowTheTopBar())
                        .onAppear {
                            // grid should initially appear scrolled all the way to the right to show the current date
                            if isFirstLoad {
                                isFirstLoad = false
                                // call now to prevent flicker
                                proxy.scrollTo("checkInGrid", anchor: .topTrailing)
                                // call again on the next main-actor turn to prevent issue with GeometryReader not updating properly
                                Task {
                                    proxy.scrollTo("checkInGrid", anchor: .topTrailing)
                                }
                            }
                        }
                        // The columns change width, so the days scrolled to are no longer in view: back to today.
                        .onChange(of: dynamicTypeSize) {
                            proxy.scrollTo("checkInGrid", anchor: .topTrailing)
                        }
                        .modifier(GridReturner { proxy.scrollTo("checkInGrid", anchor: .topTrailing) })
                    }
                }
                .onAppear(perform: load)
                // A habit added or deleted elsewhere, so the next check-in's report has every habit shown.
                .onChange(of: habits) { load() }
                // A new day moves the columns along.
                .onChange(of: days) { load() }
                .onCheckedInElsewhere(perform: load)
            }
        }
        // Outside the grid, which isn't there while every habit is set aside: one's page can still be open.
        .navigationDestination(for: Habit.self) { habit in
            // A page of its own for each habit: its grid reads only the habit it was opened for.
            HabitDetailsView(habit: habit)
                .id(habit.persistentModelID)
        }
        .navigationDestination(for: HabitReminders.self) { reminders in
            HabitDetailsView(habit: reminders.habit, showsReminders: true)
                .id(reminders.habit.persistentModelID)
        }
        .navigationDestination(for: HabitCheckIns.self) { checkIns in
            AllCheckInsView(habit: checkIns.habit)
        }
        .navigationDestination(for: SetAsideHabits.self) { _ in SetAsideView() }
        .showsHealthNews(on: .allHabits, toast: $grid.toast)
        .toastView(toast: $grid.toast)
        .skyBackground(.allHabits, isOpen: habits.isEmpty)
        // The navigation title names the screen for VoiceOver; the title item draws it, with the panda's face.
        .navigationTitle("HabitPanda")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .title) {
                HStack(spacing: 5) {
                    Text("HabitPanda")
                        .titleStyle(.bar)
                        .foregroundStyle(.text)
                    Panda(.face, width: 22)
                }
                .padding(.leading, titleInset)
            }
            if !habits.isEmpty {
                ToolbarItem(placement: .subtitle) {
                    LeftToday(report: grid.report)
                        .padding(.leading, titleInset)
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Reorder Habits", systemImage: "arrow.up.arrow.down") {
                    isReorderHabitsViewPresented = true
                }
                .disabled(habits.count < 2)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add Habit", systemImage: "plus") {
                    isAddHabitViewPresented = true
                }
            }
        }
        .sheet(item: $grid.openDay) { openDay in
            DaySheet(openDay: openDay, grid: grid)
        }
        .modifier(DayCloser(grid: grid))
        // An edit can change which days are off.
        .sheet(item: $grid.habitToEdit, onDismiss: load) { habit in
            HabitAddEditView(habitToEdit: habit)
        }
        .sheet(isPresented: $isAddHabitViewPresented) {
            HabitAddEditView()
        }
        .sheet(isPresented: $isReorderHabitsViewPresented) {
            HabitReorderView(habits: habits)
        }
    }

    /// Room before the title and the words under it. The iPhone centers them in the top bar at the default text size, and
    /// puts them beside Settings at a larger one, where the morning's sun and the evening's moon are: they start after
    /// it, since light words can't be read across it in dark.
    private var titleInset: CGFloat { dynamicTypeSize > .large ? 26 : 0 }

    private func load() {
        grid.load(habits: habits, days: days, context: modelContext)
    }

    private func openDayOffset(of habit: Habit) -> Int? {
        grid.openDay.flatMap { $0.habit == habit ? $0.day.offset : nil }
    }
}

/// The line for the habits set aside, under the grid, when there are any. Under what holds the rows and not one of them, so
/// the columns' fills still end with the last habit.
private struct SetAsideFoot: ViewModifier {
    let count: Int
    let visibleWidth: CGFloat
    let gridWidth: CGFloat

    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content
            if count > 0 {
                SetAsideLine(count: count, visibleWidth: visibleWidth, gridWidth: gridWidth)
                    .background(.grid)
            }
        }
    }
}

/// Takes the grid back to its start, today and the first habit, at a tap on All Habits while the grid shows. With
/// something open over the grid, that tap closes it and the grid stays where it was. Apart from the grid, so a tap
/// doesn't draw it again.
private struct GridReturner: ViewModifier {
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false
    let scrollToStart: () -> Void

    func body(content: Content) -> some View {
        content
            // On the next turn of the main thread: a tap that closes Settings brings the grid back before it's heard here.
            .onAppear { Task { isShown = true } }
            .onDisappear { isShown = false }
            .onChange(of: router.gridReturns) {
                guard isShown else { return }
                withAnimation(reduceMotion ? nil : .default, scrollToStart)
            }
    }
}

/// Closes the day's options when a habit opens, which they would cover after a tap on its reminder. Apart from the
/// grid, so that opening a habit doesn't draw the grid again.
private struct DayCloser: ViewModifier {
    @Environment(Router.self) private var router
    let grid: HabitGridModel

    func body(content: Content) -> some View {
        content.onChange(of: router.path) { grid.openDay = nil }
    }
}

/// The room between the top bar and the grid, where the sky shows and the panda rests on today: on the grid's top edge, at
/// its right, so it goes with today's column as the days scroll sideways. As the habits scroll, the dates rise over the
/// panda, which stays where it is behind them, and the room has folded away once they reach the top bar.
private struct RoomAboveGrid: View {
    /// It doesn't grow with the text.
    nonisolated static let height: CGFloat = 32

    let width: CGFloat

    var body: some View {
        Color.clear
            .frame(width: width, height: Self.height)
            .overlay(alignment: .bottomTrailing) {
                Panda(.resting, width: 68)
                    // Its paws are behind the line along the grid's top, and its bird is clear of the top bar.
                    .offset(y: 1)
                    .visualEffect { content, proxy in
                        // How far the top bar's edge is below the room's top, from the panda's own top.
                        let rest = proxy.size.height - Self.height
                        let scrolled = (proxy.bounds(of: .scrollView)?.minY ?? rest) - rest
                        return content.offset(y: max(scrolled, 0))
                    }
            }
    }
}

/// Everything from a view's top edge down, past the foot of the screen, and past its sides.
nonisolated private struct BelowTheTopBar: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX - 100, y: rect.minY, width: rect.width + 200, height: rect.height + 200))
    }
}

/// How many habits are left today, under the title, until the grid has loaded.
private struct LeftToday: View {
    let report: GridReport

    var body: some View {
        if report.dayCount > 0 {
            Text(report.leftToday == 0 ? "All done today" : "\(report.leftToday) left today")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.skySmallText)
        }
    }
}

// MARK: - Previews
#Preview {
    let currentDate = Date.today
    let startDate =
        Calendar.current.date(
            byAdding: .day,
            value: -1 * (HabitListView.daysToDisplay - 1),
            to: currentDate
        ) ?? currentDate
    let endDate = currentDate
    NavigationStack {
        HabitListCheckInGridView(startDate: startDate, endDate: endDate)
    }
    .modelContainer(.preview)
    .environment(Router())
}
