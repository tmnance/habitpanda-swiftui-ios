//
//  HabitReorderView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import CoreData
import SwiftUI

struct HabitReorderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.managedObjectContext) private var viewContext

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
                                TimeWindowShortDisplayView(timeWindows: habit.timeWindows as? Set<TimeWindow>)
                                    .frame(width: 36)

                                Text(habit.name ?? "")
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
                habits = Habit.getAll(
                    sortedBy: [("order", .asc)],
                    context: viewContext
                )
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
        try PersistenceController.save(context: viewContext)
    }
}

#Preview {
    HabitReorderView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
