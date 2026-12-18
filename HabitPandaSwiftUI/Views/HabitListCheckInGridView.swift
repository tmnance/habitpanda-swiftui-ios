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
    @Query(sort: \Habit.order) private var habits: [Habit]

    private let days: [GridDay]

    init(startDate: Date, endDate: Date) {
        days = GridDay.days(from: startDate, through: endDate, calendar: .current)
    }

    var body: some View {
        let metrics = GridMetrics(dynamicTypeSize)
        ZStack(alignment: .topLeading) {
            if habits.isEmpty {
                NoHabitsYet { isAddHabitViewPresented = true }
            } else {
                GeometryReader { geometry in
                    ScrollViewReader { proxy in
                        ScrollView([.horizontal, .vertical]) {
                            LazyVStack(
                                alignment: .leading,
                                spacing: 0,
                                pinnedViews: [.sectionHeaders]
                            ) {
                                Section {
                                    ForEach(habits) { habit in
                                        HabitGridRow(
                                            habit: habit,
                                            row: grid.report.row(for: habit),
                                            days: days,
                                            openDayOffset: openDayOffset(of: habit),
                                            metrics: metrics,
                                            visibleWidth: geometry.size.width,
                                            grid: grid
                                        )
                                    }
                                } header: {
                                    HabitGridHeader(days: days, metrics: metrics)
                                }
                            }
                            .frame(minHeight: geometry.size.height, alignment: .top)
                            .id("checkInGrid")
                        }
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
                    }
                }
                .navigationDestination(for: Habit.self) { habit in
                    HabitDetailsView(habit: habit)
                }
                .navigationDestination(for: HabitReminders.self) { reminders in
                    HabitDetailsView(habit: reminders.habit, tab: .reminders)
                }
                .onAppear(perform: load)
                // A habit added or deleted elsewhere, so the next check-in's report has every habit shown.
                .onChange(of: habits) { load() }
                // A new day moves the columns along.
                .onChange(of: days) { load() }

                // mask out any content showing above the frozen header when scrolling
                Rectangle()
                    .foregroundStyle(.grid)
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)
                    .offset(x: 0, y: -200)
            }
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        // Clear of today's column, so a check-in's toast doesn't cover the next one to tap.
        .toastView(toast: $grid.toast, trailingClearance: metrics.cellWidth)
        .background(.grid)
        // The navigation title names the screen for VoiceOver; the title item draws it, in the app's rounded type.
        .navigationTitle("HabitPanda 🐼")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .title) {
                Text("HabitPanda 🐼")
                    .font(.headline)
            }
            if !habits.isEmpty {
                ToolbarItem(placement: .subtitle) {
                    LeftToday(report: grid.report)
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    AboutView()
                } label: {
                    Text("About")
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
        .fullScreenCover(item: $grid.habitToEdit, onDismiss: load) { habit in
            HabitAddEditView(habitToEdit: habit)
        }
        .fullScreenCover(isPresented: $isAddHabitViewPresented) {
            HabitAddEditView()
        }
        .fullScreenCover(isPresented: $isReorderHabitsViewPresented) {
            HabitReorderView()
        }
    }

    private func load() {
        grid.load(habits: habits, days: days, context: modelContext)
    }

    private func openDayOffset(of habit: Habit) -> Int? {
        grid.openDay.flatMap { $0.habit == habit ? $0.day.offset : nil }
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

/// How many habits are left today, under the title, until the grid has loaded.
private struct LeftToday: View {
    let report: GridReport

    var body: some View {
        if report.dayCount > 0 {
            Text(report.leftToday == 0 ? "All done today" : "\(report.leftToday) left today")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.smallText)
        }
    }
}

/// The dates above the columns, pinned while the rows scroll. Today's says "Today" on a filled chip.
private struct HabitGridHeader: View {
    let days: [GridDay]
    let metrics: GridMetrics

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Group {
                    if day.isToday {
                        Text(day.header)
                            .bold()
                            .foregroundStyle(.onTodayDate)
                            .padding(.vertical, 3)
                            .frame(width: metrics.cellWidth - 4)
                            .background(.todayDate, in: .rect(cornerRadius: 9))
                    } else {
                        Text(day.header)
                            .foregroundStyle(.smallText)
                    }
                }
                .font(.caption)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .frame(width: metrics.cellWidth)
                .frame(minHeight: Constants.minTappableDimension, maxHeight: .infinity)
                // Today's column takes its fill below the chip.
                .background(day.isToday ? .grid : day.background)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(.grid)
        .overlay(alignment: .bottom) { GridRowDivider() }
    }
}

/// The grid with no habits: what's true, and the way to add one.
private struct NoHabitsYet: View {
    let addHabit: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("No Habits Yet")
                .font(.title2.bold())
                .foregroundStyle(.text)
            Button(action: addHabit) {
                Text("Add Habit")
                    .frame(minWidth: 138)
            }
            .buttonStyle(.main)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
