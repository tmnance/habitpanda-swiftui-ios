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

    @State private var grid = HabitGridModel()
    @State private var isFirstLoad = true

    /// The habits in order. SwiftData loads which time windows each habit has with them, in one query, and each
    /// window the first time a row draws it. Prefetching the windows saves those at launch but adds queries each time
    /// this query runs again after a save, as it does after a check-in from Current Focus.
    @Query(sort: \Habit.order) private var habits: [Habit]

    private let days: [GridDay]

    init(startDate: Date, endDate: Date) {
        days = GridDay.days(from: startDate, through: endDate, calendar: .current)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if habits.isEmpty {
                VStack {
                    Text("🥺")
                    Text("No habits found").font(.title2)
                    Text("Tap the + button above to create your first habit!").font(.footnote)
                    Spacer()
                }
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
                                            scrollWindowWidth: geometry.size.width,
                                            grid: grid
                                        )
                                    }
                                } header: {
                                    HabitGridHeader(days: days)
                                }
                            }
                            .frame(minHeight: geometry.size.height, alignment: .top)
                            .id("checkInGrid")
                        }
                        .coordinateSpace(.named("ScrollViewSpace"))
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
        .toastView(toast: $grid.toast, trailingClearance: 50)
        .background(.grid)
        .sheet(item: $grid.openDay) { openDay in
            DaySheet(openDay: openDay, grid: grid)
        }
        .modifier(DayCloser(grid: grid))
        // An edit can change which days are off.
        .fullScreenCover(item: $grid.habitToEdit, onDismiss: load) { habit in
            HabitAddEditView(habitToEdit: habit)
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

private struct HabitGridHeader: View {
    let days: [GridDay]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Text(day.header)
                    .font(.system(size: 15, weight: day.isToday ? .bold : .regular))
                    .foregroundStyle(day.isToday ? AnyShapeStyle(.tint) : AnyShapeStyle(.text))
                    .multilineTextAlignment(.center)
                    .frame(width: 50, height: 50)
                    .background(day.background)
            }
            .overlay(alignment: .bottom) { GridRowDivider() }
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
