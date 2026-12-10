//
//  Router.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/18/22.
//

import Observation
import SwiftUI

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
