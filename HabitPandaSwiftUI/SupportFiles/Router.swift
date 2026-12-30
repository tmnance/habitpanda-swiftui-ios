//
//  Router.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/18/22.
//

import Observation
import SwiftUI

/// The way to a habit's details scrolled to its reminders. The habit alone opens the top of the page.
struct HabitReminders: Hashable {
    let habit: Habit
}

/// The way to a habit's whole history, from its details.
struct HabitCheckIns: Hashable {
    let habit: Habit
}

enum AppTab: Hashable {
    case allHabits, currentFocus
}

@Observable
final class Router {
    static let shared = Router()

    var tab = AppTab.allHabits
    /// What's open on the All Habits tab.
    var path = NavigationPath()
    /// What's open on the Current Focus tab: a habit's details, opened from its row.
    var focusPath = NavigationPath()
    /// How many times All Habits was tapped while its tab was already showing. The grid goes back to its start at each.
    private(set) var gridReturns = 0

    /// A tab was tapped, the one that's showing included.
    func tabTapped(_ tapped: AppTab) {
        if tapped == tab {
            if tapped == .allHabits { gridReturns += 1 }
        } else {
            tab = tapped
        }
    }

    /// Back to each tab's first screen, as after a habit is deleted, whichever tab showed it.
    func reset() {
        path = NavigationPath()
        focusPath = NavigationPath()
    }

    /// Shows the habit's details, from whichever tab is showing.
    func navigateToHabit(_ habit: Habit) {
        showAllHabits()
        path.append(habit)
    }

    /// Shows the habits set aside, from whichever tab is showing.
    func showSetAside() {
        showAllHabits()
        path.append(SetAsideHabits())
    }

    /// Shows the grid, from whichever tab is showing and whatever is open on it.
    func showAllHabits() {
        tab = .allHabits
        reset()
    }
}
