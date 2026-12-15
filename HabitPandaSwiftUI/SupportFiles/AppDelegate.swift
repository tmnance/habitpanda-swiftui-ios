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
        NotificationHelper.requestAuthorization()
        NotificationHelper.setCategories()
        NotificationHelper.cleanRepeatingNotifications()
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
        let reminderUUID = (request.content.userInfo["reminderUUID"] as? String).flatMap(UUID.init(uuidString:))
        handleNotificationResponse(
            actionIdentifier: response.actionIdentifier,
            requestIdentifier: request.identifier,
            reminderUUID: reminderUUID
        )
    }

    private func handleNotificationResponse(
        actionIdentifier: String,
        requestIdentifier: String,
        reminderUUID: UUID?
    ) {
        NotificationHelper.cleanRepeatingNotifications()
        Logger.reminders.notice(
            "Notification \(requestIdentifier, privacy: .public) got \(actionIdentifier, privacy: .public)")

        // A reminder that can't be read just opens the app; the read logged why.
        if let reminderUUID, let context = ModelContainer.app?.mainContext,
            let reminder = try? Reminder.get(withUUID: reminderUUID, context: context)
        {
            // TODO: find a way to do this without relying on a class singleton
            Router.shared.navigateToHabit(reminder.habit)
        }

        if actionIdentifier == "clear.repeat.action" {
            UNUserNotificationCenter.current().removePendingNotificationRequests(
                withIdentifiers: [requestIdentifier]
            )
        }
    }
}
