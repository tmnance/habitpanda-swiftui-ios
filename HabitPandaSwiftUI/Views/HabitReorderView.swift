//
//  HabitReorderView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

struct HabitReorderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State var habits: [Habit] = []
    @State var isHovering: Bool = false
    @State private var toast: FancyToast? = nil

    var body: some View {
        NavigationStack {
            VStack {
                if habits.isEmpty {
                    Text("No habits").font(.title2)
                    Spacer()
                } else {
                    List {
                        ForEach(habits) { habit in
                            HStack(spacing: 8) {
                                TimeWindowShortDisplayView(timeWindows: habit.orderedTimeWindows)
                                    .frame(width: 36)

                                Text(habit.name)
                                Spacer()
                            }
                        }
                        .onMove { indices, newOffset in
                            habits.move(
                                fromOffsets: indices,
                                toOffset: newOffset
                            )
                        }
                    }
                    .environment(\.editMode, .constant(.active))
                    .listStyle(.plain)
                    Spacer()
                }
            }
            .onAppear {
                do {
                    habits = try Habit.getAll(sortBy: [SortDescriptor(\.order)], context: modelContext)
                } catch {
                    toast = FancyToast.errorMessage(error.localizedDescription)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark", role: .cancel) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", role: .confirm) {
                        do {
                            try updateHabitOrder()
                            dismiss()
                        } catch {
                            toast = FancyToast.errorMessage(error.localizedDescription)
                        }
                    }
                }
            }
            .navigationTitle("Reorder Habits")
            .navigationBarTitleDisplayMode(.inline)
            .toastView(toast: $toast)
        }
    }

    func updateHabitOrder() throws {
        for (order, habit) in habits.enumerated() {
            habit.order = Int32(order)
        }
        try modelContext.saveAction()
    }
}

#Preview {
    HabitReorderView()
        .modelContainer(.preview)
}
