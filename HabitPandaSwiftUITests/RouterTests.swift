import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// Where a tapped reminder leads.
@Suite struct RouterTests {
    let store = TestStore()

    @Test func aRemindersHabitShowsFromTheOtherTab() {
        let habit = store.makeHabit()
        let router = Router()
        router.tab = .currentFocus
        router.path.append(HabitReminders(habit: habit))

        router.navigateToHabit(habit)

        #expect(router.tab == .allHabits)
        #expect(router.path == NavigationPath([habit]))
    }

    /// A habit deleted from details opened on Current Focus must not stay open there.
    @Test func resetClosesWhatsOpenOnBothTabs() {
        let habit = store.makeHabit()
        let router = Router()
        router.path.append(habit)
        router.focusPath.append(habit)

        router.reset()

        #expect(router.path.isEmpty)
        #expect(router.focusPath.isEmpty)
    }
}
