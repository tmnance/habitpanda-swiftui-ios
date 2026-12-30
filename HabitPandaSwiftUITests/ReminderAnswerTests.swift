import Foundation
import SwiftData
import Testing
import UserNotifications

@testable import HabitPandaSwiftUI

/// What a reminder's notification says, the buttons it has, what they record, and when it goes from Notification
/// Center.
@Suite struct ReminderAnswerTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Tuesday.
    let today = Calendar.newYork.day(2026, 3, 10)
    var yesterday: Date { calendar.adding(days: -1, to: today) }

    func remind(_ type: CheckInType = .success, target: Int = 7) throws -> Reminder {
        let habit = store.makeHabit(name: type.rawValue)
        habit.checkInTypeRaw = type.rawValue
        habit.frequencyPerWeek = Int32(target)
        let reminder = Reminder(habit: habit)
        reminder.hour = 21
        reminder.frequencyDays = Array(0...6)
        store.context.insert(reminder)
        try store.save()
        return reminder
    }

    func id(_ reminder: Reminder, on day: Date) throws -> ReminderNotificationID {
        ReminderNotificationID(
            reminderUUID: try #require(reminder.uuid), date: day, minutes: reminder.getTimeInMinutes(),
            calendar: calendar)
    }

    /// `showsWhys` is whether the iPhone keeps what notifications say hidden while it's locked.
    func request(_ reminder: Reminder, on day: Date, showsWhys: Bool = true) throws -> UNNotificationRequest {
        let date = try #require(calendar.date(bySettingHour: 21, minute: 0, second: 0, of: day))
        return try #require(
            ReminderNotificationService.request(
                for: ReminderSchedule.Entry(reminder: reminder, date: date), showsWhys: showsWhys, calendar: calendar))
    }

    // MARK: - The identifier

    @Test func anIdentifierReadsBackAsItsReminderAndDay() throws {
        let reminder = try remind()
        let request = try request(reminder, on: today)
        let read = try #require(ReminderNotificationID(request.identifier, calendar: calendar))
        #expect(read == (try id(reminder, on: today)))
        #expect(read.reminderUUID == reminder.uuid)
        #expect(read.day == today)
    }

    /// An iPhone set to another calendar counts other years, and can be set to it while a notification waits.
    @Test(arguments: [Calendar.Identifier.buddhist, .japanese, .hebrew])
    func theDayIsTheSameInAnyCalendar(identifier: Calendar.Identifier) throws {
        var other = Calendar(identifier: identifier)
        other.timeZone = calendar.timeZone
        let uuid = UUID()
        let id = ReminderNotificationID(reminderUUID: uuid, date: today, minutes: 545, calendar: other)
        #expect(id.identifier == "\(uuid.uuidString).2026-03-10.545")
        #expect(ReminderNotificationID(id.identifier, calendar: calendar)?.day == today)
        #expect(ReminderNotificationID(id.identifier, calendar: other)?.day == today)
    }

    /// The last is the one Settings > Admin used to send.
    @Test(arguments: [
        "", "test", "A.B.C", "6F1D8B1E-7D2C-4B7A-9E53-0C1B6A3B2F10", "6F1D8B1E-7D2C-4B7A-9E53-0C1B6A3B2F10.2026-03.545",
        "6F1D8B1E-7D2C-4B7A-9E53-0C1B6A3B2F10.test",
    ])
    func anotherIdentifierIsNotAReminders(identifier: String) {
        #expect(ReminderNotificationID(identifier, calendar: calendar) == nil)
    }

    // MARK: - What it says and offers

    @Test func aReminderNamesItsHabitAndSaysTheTarget() throws {
        let reminder = try remind(target: 5)
        let content = try request(reminder, on: today).content
        #expect(content.title == reminder.habit.name)
        // Its picture comes first, as nothing out there draws one beside the name.
        reminder.habit.picture = "🧘"
        #expect(try request(reminder, on: today).content.title == "🧘 \(reminder.habit.name)")
        #expect(content.body == "Time to check in. Your target is 5 times a week.")

        reminder.habit.frequencyPerWeek = 1
        #expect(
            ReminderWords.body(for: reminder.habit, showsWhys: true)
                == "Time to check in. Your target is 1 time a week.")

        let graded = try remind(.letterGrade, target: 4)
        graded.habit.lowestCounting = "B"
        #expect(
            ReminderWords.body(for: graded.habit, showsWhys: true)
                == "Time to check in. Your target is 4 times a week, B or better.")
    }

    /// A why can be private, so a reminder says one, in place of the time and the target, only with the habit's switch on
    /// and an iPhone that hides it while it's locked. Any other way, nothing of it is in the notification.
    @Test func aReminderSaysAWhyOnlyWhenItMay() throws {
        let reminder = try remind(.letterGrade, target: 4)
        let target = "Time to check in. Your target is 4 times a week."
        reminder.habit.why = "So I'm not stiff at my desk."
        for (isOn, showsWhys) in [(false, false), (false, true), (true, false)] {
            reminder.habit.showsWhyInReminders = isOn
            let content = try request(reminder, on: today, showsWhys: showsWhys).content
            #expect(content.body == target, "switch \(isOn), hidden while locked \(showsWhys)")
            #expect(content.userInfo["saysWhy"] == nil && !content.userInfo.description.contains("stiff"))
        }

        reminder.habit.showsWhyInReminders = true
        let content = try request(reminder, on: today).content
        #expect(content.title == reminder.habit.name && content.body == "So I'm not stiff at my desk.")
        #expect(content.userInfo["saysWhy"] as? Bool == true)

        reminder.habit.why = nil
        #expect(try request(reminder, on: today).content.body == target)
    }

    /// Grades and moods have none: a tap opens the habit, with its values on the first screen.
    @Test func theButtonsFollowHowTheHabitIsTracked() {
        #expect(ReminderAnswer.offered(for: .success) == [.checkIn])
        #expect(ReminderAnswer.offered(for: .successOrFailure) == [.checkIn, .missed])
        #expect(ReminderAnswer.offered(for: .letterGrade).isEmpty)
        #expect(ReminderAnswer.offered(for: .sentimentEmoji).isEmpty)
    }

    /// A notification has buttons only when its category is one the app told the system about, which it does at launch.
    @Test func everyCategoryIsRegisteredWithItsButtons() async throws {
        let registered = await UNUserNotificationCenter.current().notificationCategories()
        for type in [CheckInType.success, .successOrFailure, .number] {
            let content = try request(try remind(type), on: today).content
            let category = try #require(registered.first { $0.identifier == content.categoryIdentifier })
            #expect(category.actions.map(\.identifier) == ReminderAnswer.offered(for: type).map(\.rawValue))
            // Without options, a button answers without opening the app or asking for the passcode.
            #expect(category.actions.allSatisfy { $0.options.isEmpty })
            // A number is typed in the notification.
            #expect(category.actions.allSatisfy { ($0 is UNTextInputNotificationAction) == (type == .number) })
        }
        #expect(try request(try remind(.letterGrade), on: today).content.categoryIdentifier.isEmpty)
    }

    // MARK: - What an answer records

    @Test(arguments: [
        (CheckInType.success, ReminderAnswer.checkIn, nil), (.successOrFailure, .checkIn, "✅"),
        (.successOrFailure, .missed, "❌"),
    ])
    func anAnswerIsRecordedInOneSave(type: CheckInType, answer: ReminderAnswer, value: String?) throws {
        let reminder = try remind(type)
        let id = try id(reminder, on: today)
        var recorded = false
        let saves = try store.saveCount {
            recorded = try answer.record(for: id, calendar: calendar, context: store.context)
        }
        #expect(recorded)
        #expect(saves == 1)
        let checkIn = try #require(try store.checkIns(of: reminder.habit).first)
        #expect(checkIn.day == Day(today, calendar: calendar))
        #expect(checkIn.type == type)
        #expect(checkIn.valueRaw == value)
        #expect(reminder.habit.firstCheckInDay == Day(today, calendar: calendar))
    }

    /// A reminder at 9 in the evening, answered after midnight or the next morning.
    @Test func anAnswerGoesToTheDayOfItsReminder() throws {
        let reminder = try remind()
        try ReminderAnswer.checkIn.record(for: id(reminder, on: yesterday), calendar: calendar, context: store.context)
        #expect(try store.checkIns(of: reminder.habit).map(\.day) == [Day(yesterday, calendar: calendar)])
    }

    /// Two reminders for one habit, or one answered after a check-in in the app. A miss is an answer too, and a day off
    /// stays one.
    @Test func aSettledDayIsNotAnsweredAgain() throws {
        let plain = try remind()
        let passOrFail = try remind(.successOrFailure)
        let snoozed = try remind()
        store.makeCheckIn(for: plain.habit, on: today, type: .success, value: nil)
        store.makeCheckIn(for: passOrFail.habit, on: today, type: .successOrFailure, value: "❌")
        store.makeCheckIn(for: snoozed.habit, on: today, type: .dayOff, value: nil)
        try store.save()

        for reminder in [plain, passOrFail, snoozed] {
            let id = try id(reminder, on: today)
            #expect(try !ReminderAnswer.checkIn.record(for: id, calendar: calendar, context: store.context))
        }
        #expect(try store.checkIns().map(\.valueRaw).filter { $0 == "❌" }.count == 1)
        #expect(try store.checkIns().count == 3)
    }

    /// 14 a week is two a day, so the second reminder of the day still counts, and a third doesn't.
    @Test func aTargetAboveSevenTakesItsShareOfADay() throws {
        let reminder = try remind(target: 14)
        let id = try id(reminder, on: today)
        let recorded = try (1...3).map { _ in
            try ReminderAnswer.checkIn.record(for: id, calendar: calendar, context: store.context)
        }
        #expect(recorded == [true, true, false])
        #expect(try store.checkIns(of: reminder.habit).count == 2)
    }

    @Test func anAnswerWithNothingToAnswerRecordsNothing() throws {
        let reminder = try remind(.successOrFailure)
        let id = try id(reminder, on: today)
        // Tracked another way since the notification was sent.
        reminder.habit.checkInTypeRaw = CheckInType.letterGrade.rawValue
        #expect(try !ReminderAnswer.missed.record(for: id, calendar: calendar, context: store.context))
        reminder.habit.checkInTypeRaw = CheckInType.success.rawValue
        #expect(try !ReminderAnswer.missed.record(for: id, calendar: calendar, context: store.context))

        try Reminder.delete(reminder, context: store.context)
        #expect(try !ReminderAnswer.checkIn.record(for: id, calendar: calendar, context: store.context))
        #expect(try store.checkIns().isEmpty)
    }

    /// It takes the place of the one it answers, with the same buttons to try again.
    @Test func anAnswerThatWasNotSavedComesBackSayingSo() throws {
        let request = try request(try remind(), on: today)
        let again = ReminderNotificationService.unsaved(request)
        #expect(again.identifier == request.identifier)
        #expect(again.trigger == nil)
        #expect(again.content.title == request.content.title)
        #expect(again.content.body == "That wasn't saved. Open the habit to check in.")
        #expect(again.content.categoryIdentifier == request.content.categoryIdentifier)
        #expect(
            again.content.userInfo["reminderUUID"] as? String == request.content.userInfo["reminderUUID"] as? String)
    }

    /// It no longer says the why, so it isn't taken back as one that does.
    @Test func anAnswerThatWasNotSavedLeavesTheWhyOut() throws {
        let reminder = try remind()
        reminder.habit.why = "So I'm not stiff at my desk."
        reminder.habit.showsWhyInReminders = true
        let again = ReminderNotificationService.unsaved(try request(reminder, on: today))
        #expect(again.content.body == "That wasn't saved. Open the habit to check in.")
        #expect(again.content.userInfo["saysWhy"] == nil)
        reminder.habit.showsWhyInReminders = false
        #expect(try outdated([again]).isEmpty)
    }

    // MARK: - Leaving Notification Center

    /// The identifiers of the requests that go, of those delivered.
    func outdated(_ delivered: [UNNotificationRequest], showsWhys: Bool = true) throws -> [String] {
        try store.save()
        let evening = try #require(calendar.date(bySettingHour: 22, minute: 0, second: 0, of: today))
        return ReminderNotificationService.outdated(
            delivered, showsWhys: showsWhys, now: evening, calendar: calendar, context: store.context)
    }

    @Test func aDeliveredReminderGoesOnceItsDayIsDone() throws {
        let done = try remind()
        let left = try remind()
        let delivered = try [done, left].flatMap { try [request($0, on: yesterday), request($0, on: today)] }
        #expect(try outdated(delivered).isEmpty)

        store.makeCheckIn(for: done.habit, on: today, type: .success, value: nil)
        #expect(try outdated(delivered) == [delivered[1].identifier], "only today's, yesterday's is still open")
    }

    @Test func aDeliveredReminderGoesOnceNothingIsLeftToDoAboutIt() throws {
        let old = try request(try remind(), on: calendar.adding(days: -2, to: today))
        let gone = try remind()
        let ofGone = try request(gone, on: today)
        try Reminder.delete(gone, context: store.context)
        let changed = try remind(.successOrFailure)
        let ofChanged = try request(changed, on: today)
        changed.habit.checkInTypeRaw = CheckInType.letterGrade.rawValue
        let stranger = UNNotificationRequest(identifier: "test", content: UNNotificationContent(), trigger: nil)

        let delivered = [old, ofGone, ofChanged, stranger]
        #expect(try outdated(delivered) == delivered.map(\.identifier))
    }

    /// Grade reminders, and those sent before there were buttons, have no category, and stay until the day is done.
    @Test func aDeliveredReminderWithoutButtonsStays() throws {
        let grades = try remind(.letterGrade)
        let old = try remind()
        let content = UNMutableNotificationContent()
        content.title = "An older one"
        let ofOld = UNNotificationRequest(identifier: try id(old, on: today).identifier, content: content, trigger: nil)
        #expect(try outdated([request(grades, on: today), ofOld]).isEmpty)
    }

    /// Whatever takes the why's leave to be there: the switch, the iPhone's setting, another why, or none.
    @Test func aDeliveredReminderGoesOnceItSaysAWhyItMayNot() throws {
        let reminder = try remind()
        let habit = reminder.habit
        habit.why = "So I'm not stiff at my desk."
        habit.showsWhyInReminders = true
        let delivered = try request(reminder, on: today)
        // The same reminder without the why stays all along.
        let plain = try request(reminder, on: yesterday, showsWhys: false)
        #expect(try outdated([delivered, plain]).isEmpty)
        #expect(try outdated([delivered, plain], showsWhys: false) == [delivered.identifier])

        habit.showsWhyInReminders = false
        #expect(try outdated([delivered, plain]) == [delivered.identifier])
        habit.showsWhyInReminders = true
        habit.why = "For the trip in May."
        #expect(try outdated([delivered, plain]) == [delivered.identifier])
        habit.why = nil
        #expect(try outdated([delivered, plain]) == [delivered.identifier])
    }

    /// Before there was a switch, every reminder said its habit's why, and none was marked as saying one.
    @Test func aDeliveredReminderFromBeforeTheSwitchGoesToo() throws {
        let reminder = try remind()
        reminder.habit.why = "So I'm not stiff at my desk."
        let content = UNMutableNotificationContent()
        content.body = "So I'm not stiff at my desk."
        content.categoryIdentifier = try #require(ReminderAnswer.category(for: .success))
        let request = UNNotificationRequest(
            identifier: try id(reminder, on: today).identifier, content: content, trigger: nil)
        #expect(try outdated([request]) == [request.identifier])
        reminder.habit.showsWhyInReminders = true
        #expect(try outdated([request]).isEmpty)
    }

    @Test func aDeliveredReminderThatCannotBeCheckedStays() throws {
        let broken = TestStore(onDisk: true)
        let reminder = Reminder(habit: broken.makeHabit())
        broken.context.insert(reminder)
        try broken.save()
        let request = try request(reminder, on: today)
        try broken.breakFile()
        #expect(
            ReminderNotificationService.outdated(
                [request], showsWhys: true, now: today, calendar: calendar, context: broken.context
            ).isEmpty)
    }
}
