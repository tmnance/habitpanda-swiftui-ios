//
//  Router.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/18/22.
//

import Observation
import SwiftUI

/// The way to a habit's details with its reminders showing. The habit alone opens the summary.
struct HabitReminders: Hashable {
    let habit: Habit
}

@Observable
final class Router {
    static let shared = Router()

    var path = NavigationPath()

    func reset() {
        path = NavigationPath()
    }

    func navigateToHabit(_ habit: Habit) {
        reset()
        path.append(habit)
    }
}
