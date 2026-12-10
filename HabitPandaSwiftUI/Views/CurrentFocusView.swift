//
//  CurrentFocusView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 2/11/25.
//

import CoreData
import SwiftUI

struct CurrentFocusView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State private var toast: FancyToast? = nil
    @State private var plan: CurrentFocusPlan? = nil

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \TimeWindow.order, ascending: true)],
        animation: .none)
    private var timeWindows: FetchedResults<TimeWindow>

    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \Habit.order, ascending: true),
            NSSortDescriptor(keyPath: \Habit.createdAt, ascending: true),
        ],
        animation: .none)
    private var habits: FetchedResults<Habit>

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Group {
                    if let plan {
                        switch plan.focus {
                        case .wrapUpYesterday(let finishing, let habits):
                            VStack(spacing: 0) {
                                header(for: finishing, on: plan.yesterday, isForYesterday: true)
                                habitList(habits, in: finishing, on: plan.yesterday)
                            }
                        case .window(let window, let habits):
                            header(for: window, on: plan.today, showsUndo: plan.canUndo)
                            habitList(habits, in: window, on: plan.today)
                        case .done:
                            emptyState(showsUndo: plan.canUndo)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .padding(.horizontal)
            .padding(.top, 10)
            .toastView(toast: $toast)
            .navigationTitle("Current Focus")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { loadPlan() }
            .onNewDay { loadPlan() }
        }
    }
}

// MARK: - UI Builders
extension CurrentFocusView {
    @ViewBuilder private func header(
        for timeWindow: TimeWindow, on day: Date, isForYesterday: Bool = false, showsUndo: Bool = false
    ) -> some View {
        HStack {
            Text(isForYesterday ? "Wrap up Yesterday" : "\(timeWindow.displayEmoji) \(timeWindow.displayName)")
                .font(.system(size: 22, weight: .semibold))
            Spacer()
            HStack(spacing: 8) {
                if showsUndo {
                    Button(action: { undoLastFinish() }) {
                        Text("Undo last finish")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 12)
                            .frame(height: Constants.comfortableTappableDimension)
                            .overlay {
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Constants.Colors.checkInButtonBorder, lineWidth: 1)
                            }
                    }
                }
                Button(action: { finishUp(timeWindow, on: day) }) {
                    Text("Finish up\(isForYesterday ? "" : " " + timeWindow.displayName)")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(height: Constants.comfortableTappableDimension)
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Constants.Colors.checkInButtonBorder, lineWidth: 1)
                        }
                }
            }
        }
        .padding(.bottom, 8)
    }

    /// The open habits, or "all caught up" for the window when there are none. Yesterday's wrap-up always has some.
    @ViewBuilder private func habitList(_ habits: [Habit], in timeWindow: TimeWindow, on date: Date) -> some View {
        if habits.isEmpty {
            VStack(spacing: 8) {
                Text("No habits to show right now")
                    .font(.title3)
                Text("You're all caught up for \(timeWindow.displayName)!")
                    .font(.footnote)
                    .foregroundStyle(Constants.Colors.subText)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 30)
        } else {
            List {
                ForEach(habits, id: \.self) { habit in
                    habitRow(habit: habit, on: date)
                }
            }
            .listStyle(.plain)
        }
    }

    @ViewBuilder private func habitRow(habit: Habit, on date: Date) -> some View {
        HStack(spacing: 10) {
            TimeWindowShortDisplayView(timeWindows: habit.timeWindows as? Set<TimeWindow>)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name ?? "")
                    .font(.system(size: 17))
                Text("🎯 \(habit.frequencyPerWeek)x/wk")
                    .font(.footnote)
                    .foregroundStyle(Constants.Colors.subText)
            }
            Spacer()
            Menu {
                CheckInMenuContent(
                    habit: habit,
                    checkInDateOptions: [date],
                    showSnooze: Calendar.current.isDateInToday(date),
                    afterSuccess: { loadPlan() },
                    onSuccessToast: { message in
                        toast = FancyToast(type: .success, message: message, duration: 2, tapToDismiss: true)
                    },
                    onErrorToast: { message in
                        toast = FancyToast.errorMessage(message)
                    }
                )
            } label: {
                Text("Check In!")
                    .font(.system(size: 15))
                    .foregroundStyle(Constants.Colors.checkInButtonText)
                    .padding(10)
                    .frame(height: Constants.comfortableTappableDimension)
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Constants.Colors.checkInButtonBorder, lineWidth: 1)
                    }
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder private func emptyState(showsUndo: Bool) -> some View {
        VStack(spacing: 8) {
            Text("🥳")
            Text("No current time window")
                .font(.title3)
            Text("You're done for today, or your next window hasn't started yet.")
                .font(.footnote)
                .foregroundStyle(Constants.Colors.subText)
            if showsUndo {
                Button(action: { undoLastFinish() }) {
                    Text("Undo last finish")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(height: Constants.comfortableTappableDimension)
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Constants.Colors.checkInButtonBorder, lineWidth: 1)
                        }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 30)
    }
}

// MARK: - Logic
extension CurrentFocusView {
    /// Loads the check-ins the plan needs and builds it: on appear, after a check-in, after Finish or Undo, and on a
    /// new day. The time windows and habits come from the live queries.
    private func loadPlan() {
        let today = Date.today
        let habits = Array(self.habits)
        let start = CurrentFocusPlan.checkInsStart(habits: habits, today: today, calendar: .current)
        plan = CurrentFocusPlan(
            timeWindows: Array(timeWindows),
            habits: habits,
            checkIns: CheckIn.forCurrentFocus(from: start, context: viewContext),
            mostRecent: MostRecentTimeWindowStore.shared.getMostRecent(),
            today: today,
            calendar: .current
        )
    }

    private func finishUp(_ timeWindow: TimeWindow, on date: Date) {
        guard let id = timeWindow.uuid else { return }
        MostRecentTimeWindowStore.shared.markCompleted(timeWindowID: id, on: date)
        loadPlan()
        toast = FancyToast(
            type: .success, message: "Finished \(timeWindow.displayName)", duration: 2, tapToDismiss: true)
    }

    private func undoLastFinish() {
        guard let entry = MostRecentTimeWindowStore.shared.getMostRecent(),
            let undo = CurrentFocusPlan.undo(entry, timeWindows: Array(timeWindows), calendar: .current)
        else { return }

        if case .backTo(let previous, let day) = undo, let previousID = previous.uuid {
            MostRecentTimeWindowStore.shared.markCompleted(timeWindowID: previousID, on: day)
            loadPlan()
            toast = FancyToast(
                type: .success, message: "Undid finish; back to \(previous.displayName)", duration: 2,
                tapToDismiss: true)
        } else {
            MostRecentTimeWindowStore.shared.reset()
            loadPlan()
            toast = FancyToast(type: .success, message: "Undid finish", duration: 2, tapToDismiss: true)
        }
    }
}

#Preview {
    NavigationStack {
        CurrentFocusView()
    }
    .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
