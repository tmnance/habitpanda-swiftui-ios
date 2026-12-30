import Foundation
import SwiftData
import UserNotifications

/// The one notification at 8 PM for today's priorities that are still open: with nothing recorded, which is when their
/// stars are hollow. With one open it's that habit's, with the buttons a reminder has. With several it's still one
/// notification, which names them and has no buttons, since a button couldn't say which it's for. Built from rows
/// already loaded; it doesn't fetch.
struct PriorityNudge: Equatable {
    /// 8 PM, late enough that the day is mostly over and early enough to still do something about it.
    static let hour = 20

    /// The priorities still open, in the owner's order. Never empty.
    let habits: [Habit]
    /// How many priorities the day has, the ones done included.
    let count: Int
    let date: Date

    /// Nil when there's nothing to send: no priority is open, or it's past 8 PM.
    /// - Parameters:
    ///   - priorities: the habits that are priorities on the day of `now`, in the owner's order.
    ///   - todaysCheckIns: every habit's check-ins for that day, days off among them.
    init?(priorities: [Habit], todaysCheckIns: [CheckIn], now: Date, calendar: Calendar) {
        let answered = Set(todaysCheckIns.map(\.habit.persistentModelID))
        let open = priorities.filter { !answered.contains($0.persistentModelID) }
        guard !open.isEmpty,
            let date = calendar.date(bySettingHour: Self.hour, minute: 0, second: 0, of: now), date > now
        else { return nil }
        habits = open
        count = priorities.count
        self.date = date
    }

    private var onlyHabit: Habit? { habits.count == 1 ? habits[0] : nil }

    var title: String {
        onlyHabit?.nameWithPicture ?? "\(habits.count) Priorities Are Still Open"
    }

    var body: String {
        guard onlyHabit != nil else {
            return habits.map(\.nameWithPicture).formatted(.list(type: .and))
        }
        return count == 1 ? "Today's priority is still open." : "One of today's priorities is still open."
    }

    func request(calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = onlyHabit.flatMap { ReminderAnswer.category(for: $0.checkInType) } ?? ""
        content.userInfo = [Sent.habitUUIDsKey: habits.map(\.uuid.uuidString)]
        let time = calendar.dateComponents([.calendar, .year, .month, .day, .hour, .minute], from: date)
        return UNNotificationRequest(
            identifier: Sent.identifierPrefix + NotificationDay.text(date, calendar: calendar), content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: false))
    }

    /// One already sent, read back from its request: which day it was for, and the habits it named. Its identifier is
    /// "priorities.<yyyy-MM-dd>", so a day never has two.
    struct Sent {
        fileprivate static let identifierPrefix = "priorities."
        fileprivate static let habitUUIDsKey = "habitUUIDs"

        /// The start of the day it was for.
        let day: Date
        let habitUUIDs: [UUID]

        /// Nil for a request that isn't a nudge's.
        init?(_ request: UNNotificationRequest, calendar: Calendar) {
            guard request.identifier.hasPrefix(Self.identifierPrefix),
                let day = NotificationDay.date(
                    request.identifier.dropFirst(Self.identifierPrefix.count), calendar: calendar)
            else { return nil }
            self.day = day
            habitUUIDs = (request.content.userInfo[Self.habitUUIDsKey] as? [String] ?? []).compactMap(UUID.init)
        }

        /// The habits it named that are still there.
        func habits(context: ModelContext) throws -> [Habit] {
            try habitUUIDs.compactMap { try Habit.get(withUUID: $0, context: context) }
        }

        /// Whether any habit it named is still on the grid and one of the day's priorities with nothing recorded, and can still be
        /// answered with its buttons, if it has any.
        func isStillOpen(category: String, calendar: Calendar, context: ModelContext) throws -> Bool {
            try habits(context: context).contains { habit in
                guard !habit.isSetAside, habit.isPriority(on: Day(day, calendar: calendar)),
                    category.isEmpty || category == ReminderAnswer.category(for: habit.checkInType)
                else { return false }
                return try Self.isUnanswered(habit, on: day, calendar: calendar, context: context)
            }
        }

        fileprivate static func isUnanswered(
            _ habit: Habit, on day: Date, calendar: Calendar, context: ModelContext
        ) throws -> Bool {
            try context.checkedCount(CheckIn.onDay(Day(day, calendar: calendar), of: habit)) == 0
        }
    }
}

extension ReminderAnswer {
    /// Records the answer given on a nudge, on the nudge's own day. Does nothing when it named several habits, when its
    /// habit is gone, or once the day has anything recorded. Returns whether it recorded anything. `typed` is what was
    /// typed for `.amount`.
    @discardableResult
    func record(
        for nudge: PriorityNudge.Sent, typed: String? = nil, calendar: Calendar, context: ModelContext
    ) throws -> Bool {
        guard nudge.habitUUIDs.count == 1, let habit = try nudge.habits(context: context).first,
            Self.offered(for: habit.checkInType).contains(self),
            try PriorityNudge.Sent.isUnanswered(habit, on: nudge.day, calendar: calendar, context: context)
        else { return false }
        try record(of: habit, on: nudge.day, typed: typed, calendar: calendar, context: context)
        return true
    }
}
