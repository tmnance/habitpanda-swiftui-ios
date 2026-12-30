import Foundation
import SwiftData
import SwiftUI
import Testing
import UserNotifications

@testable import HabitPandaSwiftUI

/// A habit set aside is off the grid, Current Focus, and the notifications, and comes back with all it had.
@Suite struct SetAsideTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Tuesday.
    let today = Day(2026, 3, 10)
    var context: ModelContext { store.context }

    func at(_ hour: Int) -> Date {
        calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today.start(in: calendar))!
    }

    func makeHabits(_ names: [String]) throws -> [Habit] {
        let habits = names.enumerated().map { index, name in
            let habit = store.makeHabit(name: name)
            habit.order = Int32(index)
            return habit
        }
        try store.save()
        return habits
    }

    @Test func itKeepsEverythingAndComesBackToItsPlace() throws {
        let habits = try makeHabits(["Meditate", "Read", "Stretch"])
        store.makeCheckIn(for: habits[1], on: at(9), type: .success, value: nil)
        try store.save()

        let saves = try store.saveCount { try habits[1].setAside(on: today, context: context) }

        #expect(saves == 1 && habits[1].isSetAside && habits[1].setAsideDay == today)
        #expect(try Habit.onGrid(context: context).map(\.name) == ["Meditate", "Stretch"])
        #expect(try store.checkIns(of: habits[1]).count == 1)

        try habits[1].bringBack(today: today.adding(days: 30), context: context)
        #expect(!habits[1].isSetAside)
        #expect(try Habit.onGrid(context: context).map(\.name) == ["Meditate", "Read", "Stretch"])
    }

    /// Reordering the others while it's away leaves it near where it was, and a new habit still goes last.
    @Test func theOthersCanMoveWhileItsAway() throws {
        let habits = try makeHabits(["Meditate", "Read", "Stretch", "Walk"])
        try habits[1].setAside(on: today, context: context)
        var order = HabitOrder(try Habit.onGrid(context: context))
        order.move(from: [2], to: 0)
        try order.save(context: context)
        #expect(try Habit.onGrid(context: context).map(\.name) == ["Walk", "Meditate", "Stretch"])
        try habits[1].bringBack(today: today, context: context)
        #expect(try Habit.onGrid(context: context).first?.name == "Walk")
        #expect(try Habit.onGrid(context: context).last?.name == "Stretch")
    }

    /// Its reminders stay as they are, on or off, and none is sent until it's back.
    @Test func itsRemindersWait() throws {
        let habits = try makeHabits(["Meditate", "Read"])
        for habit in habits {
            let reminder = Reminder(habit: habit)
            reminder.hour = 20
            reminder.frequencyDays = Array(0...6)
            context.insert(reminder)
        }
        func reminded() throws -> Set<String> {
            try store.save()
            return Set(
                try ReminderNotificationService.schedule(context: context, now: at(9), calendar: calendar).entries
                    .map(\.reminder.habit.name))
        }
        #expect(try reminded() == ["Meditate", "Read"])
        try habits[0].setAside(on: today, context: context)
        #expect(try reminded() == ["Read"])
        #expect(habits[0].reminders?.first?.isEnabled == true)
        try habits[0].bringBack(today: today, context: context)
        #expect(try reminded() == ["Meditate", "Read"])
    }

    /// One already delivered leaves Notification Center, and the 8 PM one doesn't wait for it.
    @Test func whatWasSentAboutItGoes() throws {
        let habit = try #require(try makeHabits(["Meditate"]).first)
        let reminder = Reminder(habit: habit)
        reminder.hour = 10
        reminder.frequencyDays = Array(0...6)
        context.insert(reminder)
        try habit.setPriority(true, on: today, context: context)
        let schedule = try ReminderNotificationService.schedule(context: context, now: at(9), calendar: calendar)
        let entry = try #require(schedule.entries.first)
        let sent = [
            try #require(ReminderNotificationService.request(for: entry, showsWhys: false, calendar: calendar)),
            try #require(schedule.nudge).request(calendar: calendar),
        ]
        func outdated() -> [String] {
            ReminderNotificationService.outdated(
                sent, showsWhys: false, now: at(21), calendar: calendar, context: context)
        }
        #expect(outdated().isEmpty)

        try habit.setAside(on: today, context: context)

        #expect(outdated() == sent.map(\.identifier))
        #expect(try ReminderNotificationService.schedule(context: context, now: at(9), calendar: calendar).nudge == nil)
    }

    /// Apple Health leaves it alone, and the days it was away stay empty once it's back.
    @Test func appleHealthWaitsToo() throws {
        let habit = try #require(try makeHabits(["Run"]).first)
        try habit.setHealthRule(.workout(nil, minutes: nil), today: today, context: context)
        try habit.setAside(on: today, context: context)
        let workout = HealthDay(workouts: [.init(kind: .run, minutes: 30)])
        #expect(try Habit.checkInFromHealth([today: workout], today: today, context: context) == 0)

        let back = today.adding(days: 3)
        try habit.bringBack(today: back, context: context)
        let found = Dictionary(uniqueKeysWithValues: (0...3).map { (today.adding(days: $0), workout) })
        #expect(try Habit.checkInFromHealth(found, today: back, context: context) == 1)
        #expect(try store.checkIns().map(\.day) == [back])
    }

    @Test func itIsntInTheTabsCount() throws {
        let window = store.makeTimeWindow(name: "Morning", order: 0)
        let habits = try makeHabits(["Meditate", "Read"])
        for habit in habits { habit.timeWindows = [window] }
        try store.save()
        let suite = "SetAsideTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let finished = MostRecentTimeWindowStore(defaults: defaults)
        let count = FocusCount()
        count.refresh(today: at(9), calendar: calendar, finished: finished, context: context)
        #expect(count.left == 2)
        try habits[0].setAside(on: today, context: context)
        count.refresh(today: at(9), calendar: calendar, finished: finished, context: context)
        #expect(count.left == 1)
    }

    @Test func theWordsSaySinceWhen() {
        let english = Locale(identifier: "en_US")
        func since(_ day: Day) -> String {
            SetAsideWords.since(day, today: today, calendar: calendar, locale: english)
        }
        #expect(since(Day(2026, 1, 5)) == "Since January 5")
        #expect(since(Day(2025, 12, 29)) == "Since December 29, 2025")
        #expect(SetAsideWords.count(2) == "2 Set Aside")
        let toast = FancyToast.setAside("Read") {}
        #expect(toast.title == "Set Aside" && toast.message == "Read" && toast.undo != nil)
    }
}
