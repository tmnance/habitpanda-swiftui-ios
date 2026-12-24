//
//  HabitReorderView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

/// Changes the order of the habits on the grid and Current Focus: the system's list with handles, in a form's sheet.
/// `HabitOrder` holds the order chosen so far.
struct HabitReorderView: View {
    @Environment(\.modelContext) private var modelContext

    @State private var order: HabitOrder
    @State private var toast: FancyToast?

    /// The habits in the order the grid shows them.
    init(habits: [Habit]) {
        _order = State(initialValue: HabitOrder(habits))
    }

    var body: some View {
        FormFrame(title: "Reorder Habits", isChanged: order.isChanged, toast: $toast) {
            try order.save(context: modelContext)
        } content: {
            List {
                ForEach(order.habits) { habit in
                    ReorderRow(habit: habit, order: $order)
                        .listRowBackground(Color.card)
                        .listRowSeparatorTint(.hairline)
                }
                .onMove { order.move(from: $0, to: $1) }
            }
            // Shows the handles.
            .environment(\.editMode, .constant(.active))
            .environment(\.defaultMinListRowHeight, Constants.minTappableDimension + 8)
            .listStyle(.insetGrouped)
            .contentMargins(.top, 8, for: .scrollContent)
            .scrollContentBackground(.hidden)
        }
    }
}

/// A habit's picture and name, with its times of day where the grid has them: at the end, or under the name at the
/// accessibility text sizes. VoiceOver can't drag a handle easily, so it has Move Up and Move Down.
private struct ReorderRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let habit: Habit
    @Binding var order: HabitOrder

    var body: some View {
        let timeWindows = habit.orderedTimeWindows
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                if dynamicTypeSize.isAccessibilitySize {
                    // In the name's first line, and as large as it, so the lines after start under it. Beside the name it
                    // would leave too little room for a long word.
                    Text(HabitPicture.name(habit.name, with: habit.picture))
                } else {
                    HabitPictureMark(picture: habit.picture, place: .reorder)
                    Text(habit.name)
                }
            }
            .fontWeight(.semibold)
            .foregroundStyle(.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !timeWindows.isEmpty {
                Text(timeWindows.map(\.displayEmoji).joined())
                    .fixedSize()
            }
        }
        // From the picture's room, whether or not there's a picture in it.
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(habit.name)
        .accessibilityValue(timeWindows.map(\.displayName).formatted(.list(type: .and)))
        .accessibilityActions {
            if order.canMove(habit, by: -1) {
                Button("Move Up") { move(by: -1) }
            }
            if order.canMove(habit, by: 1) {
                Button("Move Down") { move(by: 1) }
            }
        }
    }

    private func move(by step: Int) {
        guard let place = order.move(habit, by: step) else { return }
        AccessibilityNotification.Announcement(place).post()
    }
}

#Preview {
    Color.page
        .sheet(isPresented: .constant(true)) {
            HabitReorderView(habits: (try? Habit.getAll(context: ModelContainer.preview.mainContext)) ?? [])
        }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}
