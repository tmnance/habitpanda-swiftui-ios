//
//  ReminderNotificationService.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/19/22.
//

import BackgroundTasks
import Foundation
import OSLog
import SwiftData
import UserNotifications

/// Keeps the reminders' notifications scheduled. Each is for one date, not repeating, so a check-in can silence that
/// day's alone; `ReminderSchedule` decides which. They're scheduled again after anything that changes them, when the
/// app opens, and in the background now and then.
enum ReminderNotificationService {
    static func refreshNotificationsForAllReminders() {
        // TODO: may eventually have other non-reminder notifications that shouldn't be cleared
        NotificationHelper.removeAllPendingNotifications()
        for entry in currentSchedule().entries {
            schedule(entry)
        }
    }

    static func currentSchedule() -> ReminderSchedule {
        let context = ModelContainer.app.mainContext
        let now = Date()
        let reminders = Reminder.getAll(context: context)
        return ReminderSchedule(
            reminders: reminders,
            todaysCheckIns: reminders.isEmpty ? [] : CheckIn.onDay(now, calendar: .current, context: context),
            now: now,
            calendar: .current)
    }

    private static func schedule(_ entry: ReminderSchedule.Entry) {
        guard let request = request(for: entry, calendar: .current) else { return }
        let identifier = request.identifier
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                Logger.reminders.failure("Couldn't schedule notification \(identifier)", error)
            }
        }
    }

    static func request(for entry: ReminderSchedule.Entry, calendar: Calendar) -> UNNotificationRequest? {
        guard let reminderUUID = entry.reminder.uuid else { return nil }
        let date = calendar.dateComponents([.calendar, .year, .month, .day, .hour, .minute], from: entry.date)
        let day = String(format: "%04d-%02d-%02d", date.year ?? 0, date.month ?? 0, date.day ?? 0)
        return UNNotificationRequest(
            identifier: "\(reminderUUID.uuidString).\(day).\(entry.reminder.getTimeInMinutes())",
            content: content(for: entry.reminder),
            trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: false))
    }

    private static func content(for reminder: Reminder) -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        let frequencyPerWeek = Int(reminder.habit.frequencyPerWeek)
        content.title = "Habit check-in reminder!"
        content.body =
            "Friendly reminder regarding your habit \"\(reminder.habit.name)\" that you are "
            + "aiming to perform \(frequencyPerWeek) time\(frequencyPerWeek == 1 ? "" : "s") / week."
        content.userInfo = [
            "reminderUUID": reminder.uuid?.uuidString ?? ""
        ]
        return content
    }
}

// MARK: - Background Refresh
extension ReminderNotificationService {
    /// Also listed in `HabitPandaSwiftUI-Info.plist`, without which the system refuses the request.
    nonisolated static let backgroundRefreshID = "nyc.tmn.HabitPandaSwiftUI.reminders"

    /// Asks the system to run `refreshInBackground()` tomorrow or later. It picks the time, and may never do it for
    /// an app that isn't opened, which is why the schedule reaches well past a day.
    ///
    /// Off the main actor, as the scheduler asks.
    @concurrent nonisolated static func requestBackgroundRefresh() async {
        let request = BGAppRefreshTaskRequest(identifier: backgroundRefreshID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 24 * 60 * 60)
        do {
            try await BGTaskScheduler.shared.submitTaskRequest(request)
        } catch BGTaskScheduler.Error.unavailable {
            // The simulator, or Background App Refresh is off in Settings.
        } catch {
            Logger.reminders.failure("Couldn't ask for a background refresh", error)
        }
    }

    static func refreshInBackground() async {
        await requestBackgroundRefresh()
        refreshNotificationsForAllReminders()
        // The system may suspend the app once this returns. The answer comes after the requests above are handled.
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests().count
        Logger.reminders.notice("Refreshed in the background: \(pending, privacy: .public) notifications pending")
    }
}

// MARK: - Cleanup Methods
extension ReminderNotificationService {
    static func removeOrphanedDeliveredNotifications() {
        Task {
            let center = UNUserNotificationCenter.current()
            let modelContext = ModelContainer.app.mainContext
            let identifiersToRemove = await center.deliveredNotifications()
                .map(\.request)
                .filter { request in
                    guard
                        let reminderUUIDString = request.content.userInfo["reminderUUID"] as? String,
                        let reminderUUID = UUID(uuidString: reminderUUIDString)
                    else { return true }
                    return Reminder.get(withUUID: reminderUUID, context: modelContext) == nil
                }
                .map(\.identifier)

            if !identifiersToRemove.isEmpty {
                center.removeDeliveredNotifications(withIdentifiers: identifiersToRemove)
            }
        }
    }
}

// MARK: - Testing Methods
extension ReminderNotificationService {
    static func sendTestNotification() {
        guard
            let reminder = Reminder.getAll(
                withLimit: 1,
                context: ModelContainer.app.mainContext
            ).first
        else {
            return
        }

        let identifier = "testIdentifier"
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)

        let request = UNNotificationRequest(
            identifier: identifier,
            content: content(for: reminder),
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
