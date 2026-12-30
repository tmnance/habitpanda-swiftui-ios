//
//  NewDayModifier.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/15/22.
//

import Combine
import SwiftUI

extension View {
    /// Runs `action` once for each new day the view sees: at midnight with the app open, or else when the app or the
    /// view comes back. A time zone change counts too, with the app open across a flight: the day's start moves even
    /// when the date doesn't, and the screen's days are made again in the new one.
    ///
    /// Update what depends on the day in place. Giving the view a new `id` instead would close any form open from it
    /// and lose what was typed.
    func onNewDay(today: @escaping () -> Date = { .today }, perform action: @escaping () -> Void) -> some View {
        modifier(NewDayModifier(today: today, action: action))
    }

    /// Runs `action` after a check-in that no screen made itself, from a reminder's notification or from Apple Health.
    func onCheckedInElsewhere(perform action: @escaping () -> Void) -> some View {
        onReceive(NotificationCenter.default.publisher(for: .checkedInElsewhere)) { _ in action() }
    }
}

private struct NewDayModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @State private var currentDate: Date

    let today: () -> Date
    let action: () -> Void

    init(today: @escaping () -> Date, action: @escaping () -> Void) {
        self.today = today
        self.action = action
        currentDate = today()
    }

    func body(content: Content) -> some View {
        content
            .onAppear(perform: checkIfNewDay)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    checkIfNewDay()
                }
            }
            // Midnight with the app open. UIKit posts it on the main thread.
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) {
                _ in checkIfNewDay()
            }
            // A new time zone, which Foundation posts on whatever thread noticed it.
            .onReceive(
                NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange).receive(on: DispatchQueue.main)
            ) { _ in
                NSTimeZone.resetSystemTimeZone()
                checkIfNewDay()
            }
    }

    private func checkIfNewDay() {
        let today = today()
        guard currentDate != today else { return }
        currentDate = today
        action()
    }
}
