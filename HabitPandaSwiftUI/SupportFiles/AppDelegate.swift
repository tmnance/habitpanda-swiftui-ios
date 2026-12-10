//
//  AppDelegate.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/20/22.
//

import CoreData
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

    func applicationWillResignActive(_ application: UIApplication) {
        // TODO: may not work anymore; see https://www.hackingwithswift.com/books/ios-swiftui/how-to-be-notified-when-your-swiftui-app-moves-to-the-background
        ReminderNotificationService.refreshNotificationsForAllReminders()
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

    // The notification center may call its delegate off the main thread, so these two are nonisolated and hop to
    // the main actor for anything that touches the store or navigation.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        // enables local notifications to be viewed when the app is focused
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let request = response.notification.request
        let reminderUUID = (request.content.userInfo["reminderUUID"] as? String).flatMap(UUID.init(uuidString:))
        await handleNotificationResponse(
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
        print("Did receive response: \(actionIdentifier)")

        if let reminderUUID,
            let reminder = Reminder.get(
                withUUID: reminderUUID,
                context: PersistenceController.shared.container.viewContext
            ),
            let habit = reminder.habit
        {
            // TODO: find a way to do this without relying on a class singleton
            Router.shared.navigateToHabit(habit)
        }

        if requestIdentifier == "testIdentifier" {
            print("handling testIdentifier")
        }
        if actionIdentifier == "clear.repeat.action" {
            UNUserNotificationCenter.current().removePendingNotificationRequests(
                withIdentifiers: [requestIdentifier]
            )
        }
    }
}
