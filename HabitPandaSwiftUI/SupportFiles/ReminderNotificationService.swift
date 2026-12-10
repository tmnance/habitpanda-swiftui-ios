//
//  ReminderNotificationService.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/19/22.
//

import Foundation
import UserNotifications

struct ReminderNotificationService {
    typealias WeekdayIndex = Int
    typealias TimeInMinutes = Int
    typealias RemindersByDay = [WeekdayIndex: RemindersForDay]

    struct RemindersForDay {
        var value: [TimeInMinutes: [Reminder]] = [:]

        mutating func addReminder(_ reminder: Reminder) {
            let time = reminder.getTimeInMinutes()
            value[time, default: []].append(reminder)
        }

        func getSortedTimes() -> [TimeInMinutes] {
            return [TimeInMinutes](value.keys).sorted(by: <)
        }

        func getForTime(_ time: TimeInMinutes) -> [Reminder] {
            return value[time] ?? []
        }
    }

    struct RemindersForWeek {
        private var value: [WeekdayIndex: RemindersForDay] = [:]

        init(forReminders reminders: [Reminder]) {
            // stub out each day
            [WeekdayIndex](0...6).forEach { value[$0] = RemindersForDay() }

            reminders.forEach { reminder in
                reminder.frequencyDays.forEach { reminderWeekdayIndex in
                    if value[reminderWeekdayIndex] != nil {
                        value[reminderWeekdayIndex]?.addReminder(reminder)
                    }
                }
            }
        }

        func getForWeekdayIndex(_ weekdayIndex: WeekdayIndex) -> RemindersForDay {
            return value[weekdayIndex] ?? RemindersForDay()
        }
    }
}


// MARK: - Weekday Index Methods
extension ReminderNotificationService {
    static func getNext7DayWeekdayIndexLoop(
        startingFromWeekdayIndex startingWeekdayIndex: WeekdayIndex = getCurrentWeekdayIndex()
    ) -> [WeekdayIndex] {
        return [WeekdayIndex](startingWeekdayIndex...6) + [WeekdayIndex](0..<startingWeekdayIndex)
    }

    static func getCurrentWeekdayIndex() -> WeekdayIndex {
        return Calendar.current.component(.weekday, from: Date()) - 1
    }
}


// MARK: - Notification Setup Methods
extension ReminderNotificationService {
    static func setupNotificationsForReminders(_ reminders: [Reminder]) {
        var notificationCount = 0
        var habitUUIDs = Set<UUID>()

        let remindersByDay = RemindersForWeek(forReminders: reminders)

        let currentWeekdayIndex = getCurrentWeekdayIndex()
        let weekdayIndexLoop = getNext7DayWeekdayIndexLoop()
        let currentTimeInMinutes = TimeOfDay.generateFromCurrentTime().getTimeInMinutes()

        outerLoop: for (i, weekdayIndex) in weekdayIndexLoop.enumerated() {
            let remindersForDay = remindersByDay.getForWeekdayIndex(weekdayIndex)
            let sortedTimes = remindersForDay.getSortedTimes()

            for time in sortedTimes {
                if i == 0 && weekdayIndex == currentWeekdayIndex && time <= currentTimeInMinutes {
                    continue
                }
                let remindersForDayAndTime = remindersForDay.getForTime(time)
                for reminder in remindersForDayAndTime {
                    guard let habit = reminder.habit, let habitUUID = habit.uuid else { continue }
                    setupNotificationForReminder(reminder, forWeekdayIndex: weekdayIndex)
                    habitUUIDs.insert(habitUUID)
                    notificationCount += 1
                    if notificationCount >= Constants.Reminder.maxReminderNotificationCount {
                        break outerLoop
                    }
                }
            }
        }
    }

    static func setupNotificationForReminder(
        _ reminder: Reminder,
        forWeekdayIndex weekdayIndex: WeekdayIndex
    ) {
        guard let reminderUUID = reminder.uuid else { return }
        let time = reminder.getTimeInMinutes()

        let identifier = "\(reminderUUID.uuidString).\(weekdayIndex).\(time)"
        let content = getNotificationContentForReminder(reminder)
        let trigger = getNotificationTriggerForReminder(reminder, forWeekdayIndex: weekdayIndex)
        let habitName = reminder.habit?.name ?? "Habit"
        let debugIdentifier = "(Habit: \"\(habitName)\", Time:\(weekdayIndex):\(time))"

        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("Error scheduling notification for \(debugIdentifier) -> \(error)")
            }
        }
    }

    static func getNotificationContentForReminder(_ reminder: Reminder) -> UNNotificationContent {
        let content = UNMutableNotificationContent()

        let habitName = reminder.habit?.name ?? "Habit"
        let frequencyPerWeek = Int(reminder.habit?.frequencyPerWeek ?? 1)

        // setup title, subtitle, body, badge, userInfo
        content.title = "Habit check-in reminder!"
        content.body = "Friendly reminder regarding your habit \"\(habitName)\" that you are " +
        "aiming to perform \(frequencyPerWeek) time\(frequencyPerWeek == 1 ? "" : "s") / week."
        content.userInfo = [
            "reminderUUID": reminder.uuid?.uuidString ?? ""
        ]

        return content
    }

    static func getNotificationTriggerForReminder(
        _ reminder: Reminder,
        forWeekdayIndex weekdayIndex: WeekdayIndex
    ) -> UNCalendarNotificationTrigger {
        var dateComponents = DateComponents()
        dateComponents.calendar = Calendar.current
        dateComponents.weekday = weekdayIndex + 1
        dateComponents.hour = Int(reminder.hour)
        dateComponents.minute = Int(reminder.minute)

        return UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)
    }
}


// MARK: - Cleanup Methods
extension ReminderNotificationService {
    static func refreshNotificationsForAllReminders() {
        // TODO: may eventually have other non-reminder notifications that shouldn't be cleared
        NotificationHelper.removeAllPendingNotifications()

        setupNotificationsForReminders(Reminder.getAll(context: PersistenceController.shared.container.viewContext))
    }

    static func removeOrphanedDeliveredNotifications() {
        UNUserNotificationCenter.current().getDeliveredNotifications { notifications in
            // send to main thread
            DispatchQueue.main.async {
                var identifiersToRemove: [String] = []

                notifications.forEach { notification in
                    let userInfo = notification.request.content.userInfo
                    guard
                        let reminderUUIDString = userInfo["reminderUUID"] as? String,
                        let reminderUUID = UUID(uuidString: reminderUUIDString),
                        Reminder.get(
                            withUUID: reminderUUID,
                            context: PersistenceController.shared.container.viewContext
                        ) != nil
                    else {
                        identifiersToRemove.append(notification.request.identifier)
                        return
                    }
                }

                if !identifiersToRemove.isEmpty {
                    UNUserNotificationCenter.current().removeDeliveredNotifications(
                        withIdentifiers: identifiersToRemove
                    )
                }
            }
        }
    }
}


// MARK: - Testing Methods
extension ReminderNotificationService {
    static func sendTestNotification() {
        guard let reminder = Reminder.getAll(
            withLimit: 1,
            context: PersistenceController.shared.container.viewContext
        ).first else {
            return
        }

        let identifier = "testIdentifier"
        let content = getNotificationContentForReminder(reminder)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)

        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
