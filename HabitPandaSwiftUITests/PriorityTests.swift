import Foundation
import SwiftData
import SwiftUI
import Testing
import UserNotifications

@testable import HabitPandaSwiftUI

/// A habit made one of a day's priorities: what's stored, the stars each day shows, the two ways to set it, and what
/// plays.
@Suite struct PriorityTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// 2026-03-04 through Tuesday, 2026-03-10, across a change to daylight saving on the 8th.
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 3, 4), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork)
    let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})

    var today: GridDay { days[6] }
    var yesterday: GridDay { days[5] }

    func makeHabit(_ type: CheckInType = .success, name: String = "Habit", activeDays: [Int] = Array(0...6)) throws
        -> Habit
    {
        let habit = store.makeHabit(name: name, activeDays: activeDays)
        habit.checkInTypeRaw = type.rawValue
        try store.save()
        load()
        return habit
    }

    func load(_ days: [GridDay]? = nil) {
        grid.load(habits: try! Habit.getAll(context: store.context), days: days ?? self.days, context: store.context)
    }

    func priority(_ habit: Habit, _ day: GridDay? = nil) -> GridReport.Priority? {
        grid.report.row(for: habit).priority((day ?? today).offset)
    }

    // MARK: - What's stored

    @Test func aDayIsStoredOnceInOneSaveAndInOrder() throws {
        let habit = try makeHabit()
        let noon = try #require(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: today.date))
        let saves = try store.saveCount {
            try habit.setPriority(true, on: Day(noon, calendar: calendar), context: store.context)
        }
        #expect(saves == 1)
        #expect(habit.priorityDays == [today.day])
        #expect(habit.priorityDaysRaw == ["2026-03-10"], "as its day, wherever it was set")
        try habit.setPriority(true, on: yesterday.day, context: store.context)
        #expect(habit.priorityDays == [yesterday.day, today.day])

        // So already.
        #expect(
            try store.saveCount {
                try habit.setPriority(true, on: Day(noon, calendar: calendar), context: store.context)
            }
                == 0)
        #expect(habit.priorityDays.count == 2)
    }

    @Test func takingItOffADayLeavesTheOthers() throws {
        let habit = try makeHabit()
        for day in days.suffix(3) {
            try habit.setPriority(true, on: day.day, context: store.context)
        }
        try habit.setPriority(false, on: today.day, context: store.context)
        #expect(habit.priorityDays == days[4...5].map(\.day))
        #expect(!habit.isPriority(on: today.day))
        #expect(habit.isPriority(on: yesterday.day))

        for day in days[4...5] {
            try habit.setPriority(false, on: day.day, context: store.context)
        }
        #expect(habit.priorityDaysRaw == nil)
    }

    // MARK: - The stars each day shows

    @Test func theStarsFillOnceTheDayHasItsAnswer() throws {
        let habit = try makeHabit(.successOrFailure)
        #expect(priority(habit) == nil)
        grid.setPriority(true, for: habit, context: store.context)
        #expect(priority(habit) == .toDo)
        grid.checkIn(habit, on: today, value: "❌", context: store.context)
        #expect(priority(habit) == .answered, "a miss is an answer")
        let undo = try #require(grid.toast?.undo)
        undo()
        #expect(priority(habit) == .toDo)
        grid.takeDayOff(habit, on: today, context: store.context)
        #expect(priority(habit) == .answered, "so is a day off taken by hand")
    }

    /// 2026-03-10 is a Tuesday. Nobody answered for the habit's own schedule.
    @Test func aDayTheHabitSkipsIsStillToDo() throws {
        let habit = try makeHabit(activeDays: [1, 3, 5])
        grid.setPriority(true, for: habit, context: store.context)
        #expect(grid.report.row(for: habit).cell(today.offset) == .dayOff)
        #expect(priority(habit) == .toDo)
        grid.checkIn(habit, on: today, value: nil, context: store.context)
        #expect(priority(habit) == .answered)
    }

    /// Every day it was a priority, done or not, and also before the habit's first check-in.
    @Test func aPastDayKeepsAStar() throws {
        let habit = try makeHabit()
        for day in [days[1], days[3], yesterday, today] {
            try habit.setPriority(true, on: day.day, context: store.context)
        }
        store.makeCheckIn(for: habit, on: days[3].date, type: .success, value: nil)
        try store.save()
        load()
        #expect(days.map { priority(habit, $0) } == [nil, .past, nil, .past, nil, .past, .toDo])

        // The next day, today's becomes a past day's.
        let nextDays = GridDay.days(
            from: calendar.day(2026, 3, 5), through: calendar.day(2026, 3, 11), calendar: calendar)
        load(nextDays)
        #expect(nextDays.map { priority(habit, $0) } == [.past, nil, .past, nil, .past, .past, nil])
    }

    // MARK: - Setting it

    @Test func settingItSavesOnceClosesTheDayAndShowsNoToast() throws {
        let habit = try makeHabit()
        var refreshes = 0
        let grid = HabitGridModel(calendar: calendar, refreshReminders: { refreshes += 1 })
        grid.load(habits: [habit], days: days, context: store.context)
        grid.open(habit, on: today)

        let saves = store.saveCount { grid.setPriority(true, for: habit, context: store.context) }

        #expect(saves == 1)
        #expect(refreshes == 1, "the evening's notification follows")
        #expect(grid.openDay == nil)
        #expect(grid.toast == nil)
        #expect(habit.priorityDays == [today.day])
        grid.setPriority(false, for: habit, context: store.context)
        #expect(refreshes == 2)
        #expect(habit.priorityDaysRaw == nil)
    }

    @Test func aFailedSaveSaysSoAndPlaysNothing() throws {
        let habit = try makeHabit()
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        // A new check-in whose habit is deleted in the same save, which fails it.
        store.makeCheckIn(for: doomed, on: today.date, type: .success, value: nil)
        store.context.delete(doomed)
        grid.open(habit, on: today)

        grid.setPriority(true, for: habit, context: store.context)

        #expect(grid.openDay == nil)
        #expect(grid.toast?.title == "Couldn't Save")
        #expect(habit.priorityDaysRaw == nil)
        #expect(grid.effect(on: habit) == nil)
    }

    @Test func theButtonSaysWhatItDoes() {
        #expect(PriorityWords(isPriority: false).button == "Make Priority")
        #expect(PriorityWords(isPriority: true).button == "Remove Priority")
        #expect(PriorityWords(isPriority: false).symbol != PriorityWords(isPriority: true).symbol)
    }

    // MARK: - What plays

    @Test func settingItAndDoingItEachPlayOnThatHabitAlone() throws {
        let habit = try makeHabit()
        // Aiming above 7 a week, so each tap adds a check-in.
        habit.frequencyPerWeek = 14
        let other = try makeHabit(name: "Other")
        grid.tap(habit, on: today, context: store.context)
        #expect(grid.effect(on: habit) == nil, "it isn't a priority yet")

        grid.setPriority(true, for: habit, context: store.context)
        let made = try #require(grid.effect(on: habit))
        #expect(made.kind == .made)
        #expect(grid.effect(on: other) == nil)

        grid.tap(habit, on: today, context: store.context)
        let done = try #require(grid.effect(on: habit))
        #expect(done.kind == .done)
        grid.tap(habit, on: today, context: store.context)
        #expect(grid.effect(on: habit)?.kind == .done)
        #expect(grid.effect(on: habit)?.id != done.id, "a second check-in plays again")
    }

    /// Set off in the day's options, it waits for them to close. From the habit's menu or a tap it plays at once.
    @Test func itWaitsForTheOptionsToClose() throws {
        let habit = try makeHabit(.letterGrade)
        grid.setPriority(true, for: habit, context: store.context)
        #expect(grid.effect(on: habit)?.wait == 0)
        grid.setPriority(false, for: habit, context: store.context)

        grid.open(habit, on: today)
        grid.setPriority(true, for: habit, context: store.context)
        #expect(grid.effect(on: habit)?.wait == PriorityEffect.optionsClosing)

        grid.open(habit, on: today)
        grid.checkIn(habit, on: today, value: "A", context: store.context)
        let done = try #require(grid.effect(on: habit))
        #expect(done.kind == .done && done.wait == PriorityEffect.optionsClosing)

        // While it waits, new stars aren't there yet, and the rest is as it was.
        let made = StarMotion(.made, at: -0.1, reduceMotion: false)
        #expect((0...2).allSatisfy { made.star($0).scale == 0 } && made.sparksOpacity == 0)
        #expect(StarMotion(.made, at: -0.1, reduceMotion: true).starsOpacity == 0)
        let waiting = StarMotion(.done, at: -0.1, reduceMotion: false)
        #expect(waiting.star(0).scale == 1 && waiting.markScale == 1 && waiting.sparksOpacity == 0)
    }

    @Test func aMissADayOffAPastDayAndTakingItOffPlayNothing() throws {
        let habit = try makeHabit(.successOrFailure)
        try habit.setPriority(true, on: yesterday.day, context: store.context)
        try habit.setPriority(true, on: today.day, context: store.context)
        load()
        grid.checkIn(habit, on: yesterday, value: "✅", context: store.context)
        grid.checkIn(habit, on: today, value: "❌", context: store.context)
        grid.takeDayOff(habit, on: today, context: store.context)
        grid.setPriority(false, for: habit, context: store.context)
        #expect(grid.effect(on: habit) == nil)
    }

    /// An effect starts from nothing and ends at rest, and with Reduce Motion only fades.
    @Test func anEffectEndsAtRest() {
        for kind in [PriorityEffect.Kind.made, .done] {
            let start = StarMotion(kind, at: 0, reduceMotion: false)
            #expect(start.star(0).scale == 0)
            let middle = StarMotion(kind, at: 0.3, reduceMotion: false)
            #expect(middle.sparksOpacity == 1)
            #expect(middle.star(0).scale > 1)
            let end = StarMotion(kind, at: StarMotion.length, reduceMotion: false)
            #expect((0...2).allSatisfy { end.star($0).scale == 1 && end.star($0).turn == .zero })
            #expect(end.sparksOpacity == 0 && end.markScale == 1 && end.starsOpacity == 1)

            for time in [0, 0.1, 0.4, StarMotion.length] {
                let still = StarMotion(kind, at: time, reduceMotion: true)
                #expect(still.star(0).scale == 1 && still.markScale == 1 && still.sparksOpacity == 0)
            }
        }
        #expect(StarMotion(.made, at: 0, reduceMotion: true).starsOpacity == 0)
        #expect(StarMotion(.done, at: 0, reduceMotion: true).starsOpacity == 1)
        // The last moment is close to rest, so nothing jumps.
        let last = StarMotion(.made, at: StarMotion.length - 0.01, reduceMotion: false)
        #expect(abs(last.star(2).scale - 1) < 0.02 && last.sparksOpacity < 0.05)
    }

    /// At every text size the stars are over the ring's line, clear of what the ring says and of each other, and inside
    /// the cell. A past day's one star is inside it too, and clear of the day's check.
    @Test(arguments: DynamicTypeSize.allCases) func theStarsFitOverTheRing(size: DynamicTypeSize) {
        let metrics = GridMetrics(size)
        let stars = metrics.stars
        for star in stars {
            let reach = (star.x * star.x + star.y * star.y).squareRoot()
            // The face, the largest thing a ring says, is two thirds of the ring across.
            #expect(reach - star.radius >= metrics.disc * 0.33)
            #expect(abs(star.x) + star.radius <= metrics.cellWidth / 2)
            #expect(abs(star.y) + star.radius <= metrics.cellHeight / 2 + 0.01)
        }
        for (one, next) in zip(stars, stars.dropFirst()) {
            let apart = ((one.x - next.x) * (one.x - next.x) + (one.y - next.y) * (one.y - next.y)).squareRoot()
            #expect(apart > one.radius + next.radius)
        }
        // The largest is over the ring's line, not beside it.
        let main = stars[1]
        #expect((main.x * main.x + main.y * main.y).squareRoot() - main.radius < metrics.disc / 2)
        let past = metrics.pastStar
        #expect(abs(past.x) + past.radius <= metrics.cellWidth / 2)
        #expect(abs(past.y) + past.radius <= metrics.cellHeight / 2)
        // A mark is drawn in the middle three fifths of its box.
        #expect(-past.y - past.radius >= metrics.mark * 0.31 || -past.x - past.radius >= metrics.mark * 0.31)
    }
}

/// The evening's one notification for the priorities still open.
@Suite struct PriorityNudgeTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Tuesday.
    let today = Calendar.newYork.day(2026, 3, 10)

    func time(_ hour: Int, _ minute: Int = 0, on day: Date? = nil) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day ?? today)!
    }

    func makePriority(_ name: String, order: Int = 0, _ type: CheckInType = .success, on day: Date? = nil) throws
        -> Habit
    {
        let habit = store.makeHabit(name: name)
        habit.order = Int32(order)
        habit.checkInTypeRaw = type.rawValue
        try habit.setPriority(true, on: Day(day ?? today, calendar: calendar), context: store.context)
        return habit
    }

    /// As the service builds it, from its own fetches.
    func nudge(now: Date) throws -> PriorityNudge? {
        try store.save()
        return try ReminderNotificationService.schedule(context: store.context, now: now, calendar: calendar).nudge
    }

    func sent(_ now: Date? = nil) throws -> (request: UNNotificationRequest, nudge: PriorityNudge.Sent) {
        let request = try #require(try nudge(now: now ?? time(9))).request(calendar: calendar)
        return (request, try #require(PriorityNudge.Sent(request, calendar: calendar)))
    }

    // MARK: - When, and for which

    @Test func anOpenPriorityGetsOneAtEight() throws {
        _ = store.makeHabit(name: "Not one")
        let habit = try makePriority("Meditate")
        let request = try sent().request
        #expect(request.identifier == "priorities.2026-03-10")
        #expect(request.content.title == "Meditate")
        #expect(request.content.body == "Today's priority is still open.")
        habit.picture = "🧘"
        #expect(try sent().request.content.title == "🧘 Meditate")
        #expect(request.content.categoryIdentifier == ReminderAnswer.category(for: .success))
        #expect(request.content.userInfo["habitUUIDs"] as? [String] == [habit.uuid.uuidString])
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(!trigger.repeats)
        let date = trigger.dateComponents
        #expect([date.year, date.month, date.day, date.hour, date.minute] == [2026, 3, 10, 20, 0])
    }

    @Test func nothingIsSentFromEightOnOrForAnotherDay() throws {
        _ = try makePriority("Yesterday's", on: calendar.adding(days: -1, to: today))
        #expect(try nudge(now: time(9)) == nil)
        _ = try makePriority("Today's")
        #expect(try nudge(now: time(19, 59)) != nil)
        #expect(try nudge(now: time(20)) == nil)
        #expect(try nudge(now: time(22)) == nil)
    }

    /// Anything recorded is the day's answer, as it fills the stars, whatever the habit's target.
    @Test(
        arguments: [(CheckInType.success, nil), (.successOrFailure, "❌"), (.letterGrade, "F"), (.dayOff, nil)]
            as [(CheckInType, String?)])
    func anAnsweredPriorityIsLeftOut(type: CheckInType, value: String?) throws {
        let done = try makePriority("Done")
        done.frequencyPerWeek = 14
        store.makeCheckIn(for: done, on: today, type: type, value: value)
        #expect(try nudge(now: time(9)) == nil)

        _ = try makePriority("Open")
        let request = try sent().request
        #expect(request.content.title == "Open")
        #expect(request.content.body == "One of today's priorities is still open.")
    }

    /// One notification, whatever the number. A button couldn't say which habit it's for, so there are none.
    @Test func severalAreNamedInOneInTheOwnersOrder() throws {
        _ = try makePriority("Floss", order: 2)
        try makePriority("Meditate", order: 0).picture = "🧘"
        _ = try makePriority("Call family", order: 1)
        let content = try sent().request.content
        #expect(content.title == "3 Priorities Are Still Open")
        #expect(content.body == ["🧘 Meditate", "Call family", "Floss"].formatted(.list(type: .and)))
        #expect(content.categoryIdentifier.isEmpty)
    }

    /// It's apart from the reminders, whose limit it doesn't take a place in.
    @Test func theRemindersStayAsTheyAre() throws {
        let habit = try makePriority("Meditate")
        let reminder = Reminder(habit: habit)
        reminder.hour = 21
        reminder.frequencyDays = Array(0...6)
        store.context.insert(reminder)
        try store.save()
        let schedule = try ReminderNotificationService.schedule(
            context: store.context, now: time(9), calendar: calendar)
        #expect(schedule.entries.count == Constants.Reminder.daysAhead)
        #expect(schedule.nudge?.habits == [habit])
    }

    // MARK: - Reading one back

    @Test func anotherIdentifierIsNotANudges() throws {
        for identifier in [
            "", "priorities", "priorities.", "priorities.2026-03", "\(UUID().uuidString).2026-03-10.545",
        ] {
            let request = UNNotificationRequest(identifier: identifier, content: .init(), trigger: nil)
            #expect(PriorityNudge.Sent(request, calendar: calendar) == nil)
        }
        _ = try makePriority("Meditate")
        #expect(ReminderNotificationID(try sent().request.identifier, calendar: calendar) == nil)
    }

    // MARK: - Answering it

    @Test(arguments: [(ReminderAnswer.checkIn, "✅"), (.missed, "❌")])
    func anAnswerIsRecordedOnItsDayOnce(answer: ReminderAnswer, value: String) throws {
        let habit = try makePriority("No sugar", .successOrFailure)
        let nudge = try sent().nudge
        #expect(nudge.day == today)
        var recorded = false
        let saves = try store.saveCount {
            recorded = try answer.record(for: nudge, calendar: calendar, context: store.context)
        }
        #expect(recorded)
        #expect(saves == 1)
        #expect(try !answer.record(for: nudge, calendar: calendar, context: store.context))
        let checkIns = try store.checkIns(of: habit)
        #expect(checkIns.map(\.day) == [Day(2026, 3, 10)])
        #expect(checkIns.map(\.valueRaw) == [value])
    }

    @Test func oneThatNamesSeveralOrNoneRecordsNothing() throws {
        let first = try makePriority("Meditate")
        let single = try sent().nudge
        _ = try makePriority("Floss", order: 1)
        let several = try sent().nudge
        #expect(several.habitUUIDs.count == 2)
        #expect(try !ReminderAnswer.checkIn.record(for: several, calendar: calendar, context: store.context))
        try Habit.delete(first, context: store.context)
        #expect(try !ReminderAnswer.checkIn.record(for: single, calendar: calendar, context: store.context))
        #expect(try store.checkIns().isEmpty)
    }

    // MARK: - Leaving Notification Center

    func leaves(_ request: UNNotificationRequest, now: Date? = nil) throws -> Bool {
        try store.save()
        return ReminderNotificationService.outdated(
            [request], showsWhys: false, now: now ?? time(22), calendar: calendar, context: store.context) == [
                request.identifier
            ]
    }

    @Test func itGoesOnceNoneItNamedIsOpen() throws {
        let first = try makePriority("Meditate")
        let second = try makePriority("Floss", order: 1)
        let request = try sent().request
        #expect(try !leaves(request))
        store.makeCheckIn(for: first, on: today, type: .success, value: nil)
        #expect(try !leaves(request))
        try second.setPriority(false, on: Day(today, calendar: calendar), context: store.context)
        #expect(try leaves(request))
    }

    /// It says "today", so it goes with its day. A reminder stays another one.
    @Test func itGoesOnceItsDayIsOver() throws {
        _ = try makePriority("Meditate")
        let request = try sent().request
        #expect(try !leaves(request))
        #expect(try leaves(request, now: time(0, 1, on: calendar.adding(days: 1, to: today))))
    }

    @Test func itGoesOnceItsButtonsNoLongerFit() throws {
        let habit = try makePriority("Meditate")
        let request = try sent().request
        habit.checkInTypeRaw = CheckInType.letterGrade.rawValue
        #expect(try leaves(request))
    }
}
