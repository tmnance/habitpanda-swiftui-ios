//
//  NotificationHelper.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/19/22.
//

import Foundation
import OSLog
import UserNotifications

enum NotificationHelper {
    /// Asks for permission to send notifications if this iPhone was never asked: once there's a reminder to send, not
    /// at the first launch. The iPhone asks only once, so after that habit details says when they're off. After a yes,
    /// the notifications are scheduled again, since those added before it aren't delivered.
    static func askForPermissionIfNeverAsked() async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        do {
            guard try await center.requestAuthorization(options: [.alert, .badge, .sound]) else { return }
        } catch {
            Logger.reminders.failure("Couldn't ask for notification permission", error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }

    static func setCategories() {
        let clearRepeatAction = UNNotificationAction(
            identifier: "clear.repeat.action",
            title: "Stop Repeat",
            options: []
        )
        let habitCategory = UNNotificationCategory(
            identifier: "habit.reminder.category",
            actions: [clearRepeatAction],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([habitCategory])
    }

    static func cleanRepeatingNotifications() {
        // cleans notifications with a userInfo key endDate which have expired
        Task {
            let center = UNUserNotificationCenter.current()
            let now = Date()
            let expiredIdentifiers = await center.pendingNotificationRequests()
                .filter { request in
                    guard let endDate = request.content.userInfo["endDate"] as? Date else { return false }
                    return now >= endDate
                }
                .map(\.identifier)
            if !expiredIdentifiers.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: expiredIdentifiers)
            }
        }
    }

    static func removeAllPendingNotifications() {
        // remove all pending notifications which are scheduled but not yet delivered
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    static func removeAllDeliveredNotifications() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}
