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

    /// Only a tap on All Habits while its tab shows takes the grid to its start: coming back from the other tab leaves it
    /// where it was.
    @Test func aTapOnTheTabThatShowsTakesTheGridToItsStart() {
        let router = Router()
        router.tabTapped(.allHabits)
        #expect(router.gridReturns == 1)
        router.tabTapped(.currentFocus)
        router.tabTapped(.currentFocus)
        #expect(router.tab == .currentFocus && router.gridReturns == 1)
        router.tabTapped(.allHabits)
        #expect(router.tab == .allHabits && router.gridReturns == 1)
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
