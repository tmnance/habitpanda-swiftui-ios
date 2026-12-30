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
        await ReminderNotificationService.readPreviewSetting()
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }

    /// The buttons on a reminder, by how its habit is tracked. A number habit's opens a field to type the amount in.
    static func setCategories() {
        let categories = [CheckInType.success, .successOrFailure, .number].compactMap { type in
            ReminderAnswer.category(for: type).map { category in
                UNNotificationCategory(
                    identifier: category,
                    actions: ReminderAnswer.offered(for: type).map(action),
                    intentIdentifiers: [])
            }
        }
        UNUserNotificationCenter.current().setNotificationCategories(Set(categories))
    }

    private static func action(_ answer: ReminderAnswer) -> UNNotificationAction {
        let icon = UNNotificationActionIcon(systemImageName: answer.symbol)
        guard answer == .amount else {
            return UNNotificationAction(identifier: answer.rawValue, title: answer.title, options: [], icon: icon)
        }
        return UNTextInputNotificationAction(
            identifier: answer.rawValue, title: answer.title, options: [], icon: icon, textInputButtonTitle: "Save",
            textInputPlaceholder: "Amount")
    }

    static func removeAllPendingNotifications() {
        // remove all pending notifications which are scheduled but not yet delivered
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    static func removeAllDeliveredNotifications() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}
