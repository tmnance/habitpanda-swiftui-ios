//
//  AppDelegate.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/20/22.
//

import OSLog
import SwiftData
import UIKit
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        willFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        setupNotificationCenter()
        return true
    }
}

// MARK: - Notification Center Methods
extension AppDelegate: UNUserNotificationCenterDelegate {
    func setupNotificationCenter() {
        UNUserNotificationCenter.current().delegate = self
        NotificationHelper.setCategories()
    }

    // These two stay on the main actor, not nonisolated: an async delegate method reports that it's done from
    // wherever it ran, and UIKit stops the app when a tapped notification is reported off the main thread.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        // enables local notifications to be viewed when the app is focused
        [.banner, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let request = response.notification.request
        Logger.reminders.notice(
            """
            Notification \(request.identifier, privacy: .public) \
            got \(response.actionIdentifier, privacy: .public)
            """)
        if let answer = ReminderAnswer(rawValue: response.actionIdentifier) {
            let typed = (response as? UNTextInputNotificationResponse)?.userText
            await ReminderNotificationService.record(answer, typed: typed, from: request)
        } else {
            open(request)
        }
    }

    /// Shows the habit of a tapped reminder, or of a nudge for one priority. A nudge for several shows the grid, where
    /// each has its stars. One that can't be read just opens the app; the read logged why.
    private func open(_ request: UNNotificationRequest) {
        guard let context = ModelContainer.app?.mainContext else { return }
        if let nudge = PriorityNudge.Sent(request, calendar: .current) {
            guard let habits = try? nudge.habits(context: context) else { return }
            if nudge.habitUUIDs.count == 1, let habit = habits.first {
                Router.shared.navigateToHabit(habit)
            } else {
                Router.shared.showAllHabits()
            }
            return
        }
        guard
            let reminderUUID = (request.content.userInfo["reminderUUID"] as? String).flatMap(UUID.init(uuidString:)),
            let reminder = try? Reminder.get(withUUID: reminderUUID, context: context)
        else { return }
        Router.shared.navigateToHabit(reminder.habit)
    }
}
