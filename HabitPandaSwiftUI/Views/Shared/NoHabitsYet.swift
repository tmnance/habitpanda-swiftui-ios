import SwiftData
import SwiftUI

/// The grid, or Current Focus, with no habits: what's true, and the way to add one. With every habit set aside, the way to
/// them too.
struct NoHabitsYet: View {
    @Environment(Router.self) private var router
    @Query(filter: #Predicate<Habit> { $0.setAsideDayRaw != nil }) private var setAside: [Habit]
    let addHabit: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text(setAside.isEmpty ? "No Habits Yet" : "No Habits Right Now")
                .titleStyle(.message)
                .foregroundStyle(.text)
            Button(action: addHabit) {
                Text("Add Habit")
                    .frame(minWidth: 138)
            }
            .buttonStyle(.main)
            if !setAside.isEmpty {
                Button(SetAsideWords.count(setAside.count)) { router.showSetAside() }
                    .buttonStyle(.text)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
