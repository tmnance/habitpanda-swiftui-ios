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
    static func requestAuthorization() {
        Task {
            do {
                _ = try await UNUserNotificationCenter.current().requestAuthorization(
                    options: [.alert, .badge, .sound]
                )
            } catch {
                Logger.reminders.failure("Couldn't ask for notification permission", error)
            }
        }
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
