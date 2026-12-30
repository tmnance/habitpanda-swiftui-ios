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

/// Keeps the reminders' notifications scheduled, and the evening's one for today's priorities (`PriorityNudge`). Each is
/// for one date, not repeating, so a check-in can silence that day's alone; `ReminderSchedule` decides which. They're
/// scheduled again after anything that changes them, when the app opens, and in the background now and then. The ones
/// already delivered go once there's nothing left to do about them, and an answer given on one is recorded, here too.
enum ReminderNotificationService {
    /// Whether a reminder may say its habit's why, when the habit's own switch is on: only while this iPhone hides what
    /// notifications say when it's locked (Show Previews, in its settings). The app isn't told when that changes, so it's
    /// read as the app comes forward and before a refresh in the background, and no why is said until it has been.
    private(set) static var showsWhys = false

    /// Reads the iPhone's setting again. Returns whether `showsWhys` changed, for which the caller refreshes.
    @discardableResult
    static func readPreviewSetting() async -> Bool {
        let setting = await UNUserNotificationCenter.current().notificationSettings().showPreviewsSetting
        let before = showsWhys
        showsWhys = WhyForm.isHiddenWhileLocked(setting)
        return showsWhys != before
    }

    /// Builds the schedule before removing anything, so when the store can't be read the notifications already
    /// pending stay as they were.
    static func refreshNotificationsForAllReminders() {
        let schedule: ReminderSchedule
        do {
            schedule = try currentSchedule()
        } catch {
            Logger.reminders.failure("Kept the pending notifications: the schedule couldn't be built", error)
            return
        }
        // Every notification the app sends is in the schedule, so all of them go and come back.
        NotificationHelper.removeAllPendingNotifications()
        for entry in schedule.entries {
            if let request = request(for: entry, showsWhys: showsWhys, calendar: .current) {
                add(request)
            }
        }
        if let nudge = schedule.nudge {
            add(nudge.request(calendar: .current))
        }
    }

    static func currentSchedule() throws -> ReminderSchedule {
        guard let context = ModelContainer.app?.mainContext else { throw StoreNotOpenError() }
        return try schedule(context: context, now: Date(), calendar: .current)
    }

    static func schedule(context: ModelContext, now: Date, calendar: Calendar) throws -> ReminderSchedule {
        // A habit set aside keeps its reminders, and sends none.
        let reminders = try Reminder.getAll(context: context).filter { !$0.habit.isSetAside }
        let today = Day(now, calendar: calendar)
        let priorities = try Habit.onGrid(context: context).filter { $0.isPriority(on: today) }
        return ReminderSchedule(
            reminders: reminders,
            priorities: priorities,
            todaysCheckIns: reminders.isEmpty && priorities.isEmpty
                ? [] : try CheckIn.onDay(today, context: context),
            now: now,
            calendar: calendar)
    }

    private static func add(_ request: UNNotificationRequest) {
        let identifier = request.identifier
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                Logger.reminders.failure("Couldn't schedule notification \(identifier)", error)
            }
        }
    }

    static func request(
        for entry: ReminderSchedule.Entry, showsWhys: Bool, calendar: Calendar
    ) -> UNNotificationRequest? {
        let date = calendar.dateComponents([.calendar, .year, .month, .day, .hour, .minute], from: entry.date)
        return request(
            for: entry, showsWhys: showsWhys, calendar: calendar,
            trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: false))
    }

    private static func request(
        for entry: ReminderSchedule.Entry, showsWhys: Bool, calendar: Calendar, trigger: UNNotificationTrigger
    ) -> UNNotificationRequest? {
        guard let reminderUUID = entry.reminder.uuid else { return nil }
        let id = ReminderNotificationID(
            reminderUUID: reminderUUID, date: entry.date, minutes: entry.reminder.getTimeInMinutes(),
            calendar: calendar)
        return UNNotificationRequest(
            identifier: id.identifier, content: content(for: entry.reminder, showsWhys: showsWhys),
            trigger: trigger)
    }

    /// Marks a notification that says a why, so it can be taken back from Notification Center.
    static let saysWhyKey = "saysWhy"

    private static func content(for reminder: Reminder, showsWhys: Bool) -> UNNotificationContent {
        let habit = reminder.habit
        let content = UNMutableNotificationContent()
        content.title = habit.nameWithPicture
        content.body = ReminderWords.body(for: habit, showsWhys: showsWhys)
        // The buttons, for a type that has any.
        content.categoryIdentifier = ReminderAnswer.category(for: habit.checkInType) ?? ""
        content.userInfo = [
            "reminderUUID": reminder.uuid?.uuidString ?? ""
        ]
        if ReminderWords.why(of: habit, showsWhys: showsWhys) != nil {
            content.userInfo[saysWhyKey] = true
        }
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
        await readPreviewSetting()
        // What Apple Health checks in needs no reminder.
        await HealthCheckIns.shared.run()
        refreshNotificationsForAllReminders()
        // The system may suspend the app once this returns. The answers come after the requests are handled.
        await removeOutdatedDeliveredNotifications()
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests().count
        Logger.reminders.notice("Refreshed in the background: \(pending, privacy: .public) notifications pending")
    }
}

// MARK: - Answers
extension Notification.Name {
    /// A check-in was recorded with no screen's doing, from a reminder's notification or from Apple Health, so one that's
    /// open reads its check-ins again.
    static let checkedInElsewhere = Notification.Name("nyc.tmn.HabitPandaSwiftUI.checkedInElsewhere")
}

extension ReminderNotificationService {
    /// Records an answer given on a notification, a reminder's or the priorities', most often with the app in the
    /// background. There's no screen then to say it wasn't saved, so the notification comes back and says so. `typed`
    /// is what was typed in its field, for an amount.
    static func record(_ answer: ReminderAnswer, typed: String? = nil, from request: UNNotificationRequest) async {
        let center = UNUserNotificationCenter.current()
        do {
            guard let context = ModelContainer.app?.mainContext else { throw StoreNotOpenError() }
            if let id = ReminderNotificationID(request.identifier, calendar: .current) {
                try answer.record(for: id, typed: typed, calendar: .current, context: context)
            } else if let nudge = PriorityNudge.Sent(request, calendar: .current) {
                try answer.record(for: nudge, typed: typed, calendar: .current, context: context)
            } else {
                return
            }
        } catch {
            Logger.reminders.failure("Couldn't record a reminder's answer", error)
            do {
                try await center.add(unsaved(request, isNotAnAmount: error is ReminderAnswer.NotAnAmount))
            } catch {
                Logger.reminders.failure("Couldn't say that an answer wasn't recorded", error)
            }
            return
        }
        await checkedInElsewhere()
    }

    /// After a check-in with no screen's doing, for which the app may have been started: has the screens read theirs
    /// again, then the reminders follow, those waiting and those already sent.
    static func checkedInElsewhere() async {
        NotificationCenter.default.post(name: .checkedInElsewhere, object: nil)
        // Without it, a reminder that may say its habit's why would lose it until the app is opened.
        await readPreviewSetting()
        refreshNotificationsForAllReminders()
        // The system may suspend the app once this returns. The answers come after the requests are handled.
        await removeOutdatedDeliveredNotifications()
        _ = await UNUserNotificationCenter.current().pendingNotificationRequests()
    }

    /// The same notification again, at once, saying that its answer wasn't saved, and why when it was typed as
    /// something other than a number.
    static func unsaved(_ request: UNNotificationRequest, isNotAnAmount: Bool = false) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = request.content.title
        content.body =
            isNotAnAmount
            ? "That isn't a number, so it wasn't saved. Enter one, such as 7.5."
            : "That wasn't saved. Open the habit to check in."
        content.categoryIdentifier = request.content.categoryIdentifier
        content.userInfo = request.content.userInfo.filter { $0.key as? String != saysWhyKey }
        return UNNotificationRequest(identifier: request.identifier, content: content, trigger: nil)
    }
}

// MARK: - Cleanup Methods
extension ReminderNotificationService {
    /// Takes the notifications that nothing is left to do about out of Notification Center. It's called as the app comes
    /// forward or is left, not after each change, since one taken away can't be put back when the change is undone.
    static func removeOutdatedDeliveredNotifications() async {
        let center = UNUserNotificationCenter.current()
        let delivered = await center.deliveredNotifications().map(\.request)
        guard !delivered.isEmpty, let context = ModelContainer.app?.mainContext else { return }
        let outdated = outdated(
            delivered, showsWhys: showsWhys, now: Date(), calendar: .current, context: context)
        if !outdated.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: outdated)
        }
    }

    /// The identifiers of the delivered notifications nothing is left to do about: the reminder is gone, its day is
    /// settled or is before yesterday, its habit is set aside, or its buttons are for a way the habit is no longer tracked.
    /// One that says a why it may no longer say goes too: the habit's switch is off, the why is another or gone, or the
    /// iPhone now shows what notifications say while it's locked. The priorities' goes once its day is over, since it says
    /// "today", or once none it named is still open. One that can't be checked stays.
    static func outdated(
        _ delivered: [UNNotificationRequest], showsWhys: Bool, now: Date, calendar: Calendar, context: ModelContext
    ) -> [String] {
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        return delivered.filter { request in
            let category = request.content.categoryIdentifier
            if let nudge = PriorityNudge.Sent(request, calendar: calendar) {
                guard nudge.day == today else { return true }
                do {
                    return try !nudge.isStillOpen(category: category, calendar: calendar, context: context)
                } catch {
                    Logger.reminders.failure("Kept a delivered notification that couldn't be checked", error)
                    return false
                }
            }
            guard let id = ReminderNotificationID(request.identifier, calendar: calendar), id.day >= yesterday else {
                return true
            }
            do {
                guard let habit = try Reminder.get(withUUID: id.reminderUUID, context: context)?.habit,
                    !habit.isSetAside
                else { return true }
                // One from before reminders had buttons has no category, and is as good as it was.
                if !category.isEmpty, category != ReminderAnswer.category(for: habit.checkInType) { return true }
                // One from before the switch said a why without marking it.
                let body = request.content.body
                if request.content.userInfo[saysWhyKey] != nil || body == habit.why,
                    body != ReminderWords.why(of: habit, showsWhys: showsWhys)
                {
                    return true
                }
                return try ReminderSchedule.isSettled(habit, on: id.day, calendar: calendar, context: context)
            } catch {
                Logger.reminders.failure("Kept a delivered notification that couldn't be checked", error)
                return false
            }
        }
        .map(\.identifier)
    }
}

// MARK: - Testing Methods
extension ReminderNotificationService {
    /// The first reminder's notification, in 3 seconds, with its buttons working.
    static func sendTestNotification() {
        guard
            let context = ModelContainer.app?.mainContext,
            let reminder = try? Reminder.getAll(withLimit: 1, context: context).first,
            let request = request(
                for: ReminderSchedule.Entry(reminder: reminder, date: .now), showsWhys: showsWhys, calendar: .current,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false))
        else {
            return
        }
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
