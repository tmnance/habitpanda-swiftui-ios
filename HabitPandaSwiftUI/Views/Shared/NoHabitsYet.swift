import SwiftUI

/// The grid, or Current Focus, with no habits: what's true, and the way to add one.
struct NoHabitsYet: View {
    let addHabit: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("No Habits Yet")
                .titleStyle(.message)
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
