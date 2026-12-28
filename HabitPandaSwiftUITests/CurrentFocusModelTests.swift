import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// What Current Focus's taps, its stops, and Finish Up do. A tap on a ring checks in on the day shown, yesterday's too,
/// and the habit stays for a moment with its mark before it leaves, taking no taps, so a quick second tap can't land on
/// the habit that moves up into its place. The last one's answer finishes the time of day. The finished windows go to
/// defaults of their own here, never the app's.
@Suite final class CurrentFocusModelTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Wednesday, so yesterday is a Tuesday.
    let today = Calendar.newYork.day(2026, 3, 11)
    var yesterday: Date { calendar.adding(days: -1, to: today) }
    let suite = "CurrentFocusModelTests.\(UUID())"
    let finished: MostRecentTimeWindowStore
    let model: CurrentFocusModel
    let morning: TimeWindow
    let afternoon: TimeWindow

    init() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        finished = MostRecentTimeWindowStore(defaults: defaults)
        // The tests let the habits just done leave themselves, with `settle()`.
        model = CurrentFocusModel(calendar: .newYork, store: finished, leaveAfter: .seconds(3600), refreshReminders: {})
        morning = store.makeTimeWindow(name: "Morning", order: 0)
        afternoon = store.makeTimeWindow(name: "Afternoon", order: 1)
    }

    deinit {
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
    }

    func habit(_ name: String, _ type: CheckInType = .success, cooldown: Int = 0) -> Habit {
        let habit = store.makeHabit(name: name)
        habit.checkInTypeRaw = type.rawValue
        habit.checkInCooldownDays = Int32(cooldown)
        habit.timeWindows = [morning]
        return habit
    }

    /// Yesterday is finished, so Current Focus shows today's Morning.
    func finishYesterday() throws {
        finished.markCompleted(timeWindowID: try #require(afternoon.uuid), on: yesterday, calendar: calendar)
    }

    func load(_ habits: [Habit]) throws {
        try store.save()
        model.load(timeWindows: [morning, afternoon], habits: habits, today: today, context: store.context)
    }

    var shown: [String] { model.plan?.habits.map(\.name) ?? [] }

    var leaving: [String] {
        (model.plan?.habits ?? []).filter { model.leaving.contains($0.persistentModelID) }.map(\.name)
    }

    // MARK: - Taps

    @Test func aTapChecksInOnTheDayShownYesterdaysToo() throws {
        let read = habit("Read")
        try load([read])
        #expect(model.plan?.isForYesterday == true)

        model.tap(read, context: store.context)

        #expect(try store.checkIns(of: read).map(\.day) == [Day(yesterday, calendar: .newYork)])
        #expect(model.grid.toast?.message == "Read, yesterday")
    }

    @Test func aHabitJustDoneStaysUntilItLeavesAndTakesNoTaps() throws {
        try finishYesterday()
        let read = habit("Read")
        let stretch = habit("Stretch")
        try load([read, stretch])
        #expect(shown == ["Read", "Stretch"])

        model.tap(read, context: store.context)

        #expect(shown == ["Read", "Stretch"])
        #expect(leaving == ["Read"])
        #expect(model.left == 1)
        #expect(model.grid.report.row(for: read).cell(6) == .done(1))
        let saves = store.saveCount { model.tap(read, context: store.context) }
        #expect(saves == 0)
        model.open(read)
        #expect(model.grid.openDay == nil)

        model.settle()

        #expect(shown == ["Stretch"])
        #expect(leaving.isEmpty)
    }

    /// A quick tap on the next habit keeps both shown, so the list doesn't move under the finger.
    @Test func eachHabitDoneInTurnStaysUntilTheyLeaveTogether() throws {
        try finishYesterday()
        let read = habit("Read")
        let stretch = habit("Stretch")
        let walk = habit("Walk")
        try load([read, stretch, walk])

        model.tap(read, context: store.context)
        model.tap(stretch, context: store.context)

        #expect(shown == ["Read", "Stretch", "Walk"])
        #expect(leaving == ["Read", "Stretch"])
        model.settle()
        #expect(shown == ["Walk"])
    }

    @Test func undoBringsTheHabitBackAtOnce() throws {
        try finishYesterday()
        let read = habit("Read")
        let stretch = habit("Stretch")
        try load([read, stretch])
        model.tap(read, context: store.context)

        let undo = try #require(model.grid.toast?.undo)
        undo()

        #expect(shown == ["Read", "Stretch"])
        #expect(leaving.isEmpty)
        #expect(try store.checkIns(of: read).isEmpty)
    }

    /// Doing the last of yesterday's habits moves Current Focus on to today, after the moment it stays.
    @Test func theLastHabitDoneKeepsItsWindowShownForAMoment() throws {
        let read = habit("Read")
        let stretch = habit("Stretch")
        store.makeCheckIn(for: stretch, on: yesterday, type: .success, value: nil)
        try load([read, stretch])
        #expect(model.plan?.isForYesterday == true)
        #expect(shown == ["Read"])

        model.tap(read, context: store.context)

        #expect(model.plan?.isForYesterday == true)
        #expect(leaving == ["Read"])
        #expect(model.left == 0)
        model.settle()
        #expect(model.plan?.isForYesterday == false)
        #expect(model.plan?.window?.name == "Morning")
        #expect(shown == ["Read", "Stretch"])
    }

    @Test(arguments: [CheckInType.letterGrade, .sentimentEmoji])
    func aGradeOrMoodOpensItsValuesOnTheDayShown(type: CheckInType) throws {
        let journal = habit("Journal", type)
        try load([journal])

        let saves = store.saveCount { model.tap(journal, context: store.context) }

        #expect(saves == 0)
        #expect(model.grid.openDay?.day.date == yesterday)
    }

    @Test func aHabitJustDoneLeavesOnItsOwn() async throws {
        let model = CurrentFocusModel(
            calendar: .newYork, store: finished, leaveAfter: .milliseconds(10), refreshReminders: {})
        try finishYesterday()
        let read = habit("Read")
        let stretch = habit("Stretch")
        try store.save()
        model.load(timeWindows: [morning, afternoon], habits: [read, stretch], today: today, context: store.context)
        model.tap(read, context: store.context)
        #expect(model.leaving.count == 1)

        try await Task.sleep(for: .milliseconds(300))

        #expect(model.leaving.isEmpty)
        #expect(model.plan?.habits.map(\.name) == ["Stretch"])
    }

    /// VoiceOver stays where it was: on the habit that takes a done one's place, or else the one before.
    @Test func voiceOverGoesToTheHabitThatTakesADoneOnesPlace() throws {
        let ids = [habit("A"), habit("B"), habit("C")].map(\.persistentModelID)

        #expect(CurrentFocusModel.neighbor(of: ids[0], in: ids, keeping: [ids[1], ids[2]]) == ids[1])
        #expect(CurrentFocusModel.neighbor(of: ids[0], in: ids, keeping: [ids[2]]) == ids[2])
        #expect(CurrentFocusModel.neighbor(of: ids[2], in: ids, keeping: [ids[0]]) == ids[0])
        #expect(CurrentFocusModel.neighbor(of: ids[1], in: ids, keeping: []) == nil)
    }

    /// A load whose read fails keeps the days, habits, and windows it had, with the check-ins read for them: on a new
    /// day, the rings would otherwise read the wrong day's column.
    @Test func aLoadThatCantReadKeepsWhatItShowed() throws {
        let disk = TestStore(onDisk: true)
        let morning = disk.makeTimeWindow(name: "Morning", order: 0)
        let read = disk.makeHabit(name: "Read")
        read.timeWindows = [morning]
        try disk.save()
        model.load(timeWindows: [morning], habits: [read], today: today, context: disk.context)
        #expect(model.days.last?.date == today)
        try disk.breakFile()

        model.load(
            timeWindows: [morning], habits: [read], today: calendar.adding(days: 1, to: today), context: disk.context)

        #expect(model.grid.toast?.title == "Couldn't Load")
        #expect(model.days.last?.date == today)
        model.finishUp()
        #expect(model.plan?.today == today)
    }

    // MARK: - Finish Up

    @Test func finishUpMovesOnAndItsUndoPutsBackWhatWasFinished() throws {
        try finishYesterday()
        let before = finished.getMostRecent(calendar: calendar)
        try load([habit("Read")])
        #expect(model.plan?.window?.name == "Morning")

        model.finishUp()

        #expect(model.plan?.window?.name == "Afternoon")
        #expect(model.grid.toast?.title == "Finished Up")
        #expect(model.grid.toast?.message == "Morning")
        let undo = try #require(model.grid.toast?.undo)
        undo()
        #expect(model.plan?.window?.name == "Morning")
        #expect(finished.getMostRecent(calendar: calendar) == before)
    }

    /// It says so once, by the last answer's message, however quickly Finish Up is tapped after it.
    @Test func finishUpWhileAClearedStopIsStillThereOnlyMovesOn() throws {
        try finishYesterday()
        let read = habit("Read")
        try load([read])
        model.tap(read, context: store.context)
        #expect(model.plan?.window?.name == "Morning")

        model.finishUp()

        #expect(model.plan?.window?.name == "Afternoon")
        #expect(model.grid.toast?.title == "Morning Cleared")
        #expect(finished.getMostRecent(calendar: calendar)?.timeWindowID == morning.uuid)
    }

    // MARK: - A stop that finishes itself

    /// The habits of both times of day: Read, Journal, and Stretch in the morning, and Walk in the afternoon.
    func loadTwoTimesOfDay(_ type: CheckInType = .success) throws -> (morning: [Habit], walk: Habit) {
        try finishYesterday()
        let habits = [habit("Read"), habit("Journal", .sentimentEmoji), habit("Stretch", type)]
        let walk = habit("Walk")
        walk.timeWindows = [afternoon]
        try load(habits + [walk])
        return (habits, walk)
    }

    /// The last habit's answer is a check-in, a miss, or a day off: all three finish the stop, a second after it.
    @Test(arguments: ["✅", "❌", "day off"]) func theLastAnswerFinishesTheStop(answer: String) throws {
        let (habits, _) = try loadTwoTimesOfDay(.successOrFailure)
        let day = try #require(model.day)
        model.tap(habits[0], context: store.context)
        #expect(model.grid.toast?.title == "Checked In")
        model.grid.checkIn(habits[1], on: day, value: "😄", context: store.context)
        #expect(model.grid.toast?.title == "Great")
        model.settle()
        #expect(finished.getMostRecent(calendar: calendar)?.date == yesterday)

        if answer == "day off" {
            model.grid.takeDayOff(habits[2], on: day, context: store.context)
        } else {
            model.grid.checkIn(habits[2], on: day, value: answer, context: store.context)
        }

        // Still here for a moment, with its mark.
        #expect(model.plan?.title == "Morning")
        #expect(shown == ["Stretch"] && leaving == ["Stretch"])
        #expect(model.left == 0)
        model.settle()
        #expect(model.plan?.stops.map(\.standing) == [.finished, .here])
        #expect(shown == ["Walk"])
        #expect(model.grid.toast?.title == "Morning Cleared")
        #expect(model.grid.toast?.tone == .done)
        #expect(finished.getMostRecent(calendar: calendar) == .init(date: today, timeWindowID: morning.uuid!))
    }

    /// Its marks are its habits' in their order, as their rows draw them, and a target is met as the row counts it: over
    /// the last 7 days, whatever today's answer is.
    @Test func theMessageHasEachHabitsMarkAndHowManyTargetsAreMet() throws {
        try finishYesterday()
        let read = habit("Read")
        read.frequencyPerWeek = 2
        store.makeCheckIn(for: read, on: yesterday, type: .success, value: nil)
        // Answered on the grid, before today's morning was.
        let mood = habit("Journal", .sentimentEmoji)
        mood.lowestCounting = "🙂"
        mood.frequencyPerWeek = 1
        store.makeCheckIn(for: mood, on: today, type: .sentimentEmoji, value: "😢")
        let water = habit("Drink water")
        water.frequencyPerWeek = 14
        // Due at any time of day.
        let anytime = habit("No phone", .successOrFailure)
        anytime.timeWindows = []
        anytime.frequencyPerWeek = 1
        store.makeCheckIn(for: anytime, on: yesterday, type: .successOrFailure, value: "✅")
        store.makeCheckIn(for: anytime, on: today, type: .successOrFailure, value: "❌")
        let walk = habit("Walk")
        walk.timeWindows = [afternoon]
        try load([read, mood, water, anytime, walk])
        #expect(shown == ["Read", "Drink water"])

        model.tap(water, context: store.context)
        model.tap(read, context: store.context)

        let toast = try #require(model.grid.toast)
        #expect(toast.title == "Morning Cleared")
        #expect(toast.marks.map(\.id) == [read, mood, water, anytime].map(\.persistentModelID))
        #expect(toast.marks.map(\.cell) == [.done(1), .mood("😢"), .done(1), .missed(1)])
        #expect(toast.marks.map(\.isLowMood) == [false, true, false, false])
        // Twice a day, so its ring is half filled.
        #expect(toast.marks.map { $0.ring?.isPartDone } == [nil, nil, true, nil])
        #expect(toast.message == "2 of 4 targets met")
    }

    /// One tap takes back the answer and opens the stop again, while its last habit is still there and after.
    @Test(arguments: [true, false]) func undoTakesBackTheAnswerAndOpensTheStop(settles: Bool) throws {
        let (habits, _) = try loadTwoTimesOfDay()
        let before = finished.getMostRecent(calendar: calendar)
        let day = try #require(model.day)
        model.tap(habits[0], context: store.context)
        model.grid.checkIn(habits[1], on: day, value: "😄", context: store.context)
        model.settle()
        model.tap(habits[2], context: store.context)
        if settles {
            model.settle()
        }

        let undo = try #require(model.grid.toast?.undo)
        let saves = store.saveCount { undo() }

        #expect(saves == 1)
        #expect(model.plan?.title == "Morning")
        #expect(shown == ["Stretch"] && leaving.isEmpty)
        #expect(try store.checkIns(of: habits[2]).isEmpty)
        #expect(try store.checkIns(of: habits[0]).count == 1)
        #expect(finished.getMostRecent(calendar: calendar) == before)
    }

    /// The day ends as it does from the button.
    @Test func theLastStopsLastAnswerEndsTheDay() throws {
        finished.markCompleted(timeWindowID: try #require(morning.uuid), on: today, calendar: calendar)
        let walk = habit("Walk")
        walk.timeWindows = [afternoon]
        walk.frequencyPerWeek = 3
        try load([walk])
        #expect(model.plan?.finishWords() == "End the Day")

        model.tap(walk, context: store.context)
        model.settle()

        #expect(model.plan?.window == nil)
        #expect(model.plan?.title == "Today")
        #expect(model.plan?.stops.map(\.standing) == [.finished, .finished])
        #expect(model.grid.toast?.title == "Afternoon Cleared")
        #expect(model.grid.toast?.message == "0 of 1 target met")
        let undo = try #require(model.grid.toast?.undo)
        undo()
        #expect(model.plan?.title == "Afternoon")
        #expect(shown == ["Walk"])
    }

    /// The message it's in changes, not whether it's celebrated: a check-in that adds to the week is, and a miss isn't.
    @Test(arguments: ["✅", "❌"]) func theClearedMessageCarriesTheCelebration(answer: String) throws {
        try finishYesterday()
        let read = habit("Read", .successOrFailure)
        try load([read])

        model.grid.checkIn(read, on: try #require(model.day), value: answer, context: store.context)

        let toast = try #require(model.grid.toast)
        #expect(toast.title == "Morning Cleared")
        #expect(toast.celebration?.badge == (answer == "✅" ? "+1 this week" : nil))
        #expect(model.celebration(of: read) == toast.celebration)
    }

    /// Nothing is finished by an answer that isn't in the store.
    @Test func anAnswerThatCantBeSavedFinishesNothing() throws {
        try finishYesterday()
        let read = habit("Read")
        try load([read])
        let before = finished.getMostRecent(calendar: calendar)
        // A new check-in whose habit is deleted in the same save makes it fail.
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        store.context.insert(CheckIn(day: Day(today, calendar: calendar), habit: doomed, typeRaw: nil, valueRaw: nil))
        store.context.delete(doomed)

        model.tap(read, context: store.context)

        #expect(model.grid.toast?.title == "Couldn't Save")
        #expect(model.grid.toast?.celebration == nil)
        #expect(finished.getMostRecent(calendar: calendar) == before)
        model.settle()
        #expect(model.plan?.title == "Morning" && shown == ["Read"])
    }

    /// The answer is saved, and what's left can't be read, so nobody knows the stop is done: it waits.
    @Test func anAnswerWhoseReadFailsFinishesNothing() throws {
        let disk = TestStore(onDisk: true)
        let morning = disk.makeTimeWindow(name: "Morning", order: 0)
        let read = disk.makeHabit(name: "Read")
        read.timeWindows = [morning]
        try disk.save()
        finished.markCompleted(timeWindowID: try #require(morning.uuid), on: yesterday, calendar: calendar)
        let before = finished.getMostRecent(calendar: calendar)
        // The store breaks between the save and the read that follows it.
        let model = CurrentFocusModel(
            calendar: .newYork, store: finished, leaveAfter: .seconds(3600), refreshReminders: { try? disk.breakFile() }
        )
        model.load(timeWindows: [morning], habits: [read], today: today, context: disk.context)
        #expect(model.plan?.title == "Morning")

        model.tap(read, context: disk.context)

        #expect(model.grid.toast?.title == "Couldn't Load")
        #expect(model.grid.toast?.celebration == nil)
        #expect(finished.getMostRecent(calendar: calendar) == before)
    }

    /// Yesterday goes on to today by itself once nothing is left in it, with the habit's own message.
    @Test func yesterdaysLastAnswerFinishesNoStop() throws {
        let read = habit("Read")
        try load([read])
        #expect(model.plan?.isForYesterday == true)

        model.tap(read, context: store.context)
        model.settle()

        #expect(model.grid.toast?.title == "Checked In")
        #expect(finished.getMostRecent(calendar: calendar) == nil)
        #expect(model.plan?.title == "Morning")
    }

    /// Checked in from the grid or a reminder, nobody would see it said here, so it waits with Finish Up.
    @Test func anAnswerFromElsewhereLeavesTheStopOpen() throws {
        try finishYesterday()
        let read = habit("Read")
        try load([read])
        store.makeCheckIn(for: read, on: today, type: .success, value: nil)

        try load([read])

        #expect(model.plan?.title == "Morning")
        #expect(shown.isEmpty)
        #expect(model.grid.toast == nil)
        #expect(finished.getMostRecent(calendar: calendar)?.date == yesterday)
    }

    // MARK: - Going back to a finished stop

    func stop(_ name: String) throws -> CurrentFocusPlan.Stop {
        try #require(model.plan?.stops.first { $0.name == name })
    }

    /// From today's first window, what's finished is yesterday's last again. Undo goes on to where the walk was.
    @Test func aTapOnAFinishedStopMakesItNowAgain() throws {
        finished.markCompleted(timeWindowID: try #require(morning.uuid), on: today, calendar: calendar)
        try load([habit("Read")])
        #expect(model.plan?.title == "Afternoon")
        let before = finished.getMostRecent(calendar: calendar)

        model.goBack(to: try stop("Morning"))

        #expect(finished.getMostRecent(calendar: calendar) == .init(date: yesterday, timeWindowID: afternoon.uuid!))
        #expect(model.plan?.title == "Morning")
        #expect(shown == ["Read"])
        let toast = try #require(model.grid.toast)
        #expect(toast.title == "Back to Morning" && toast.message == "1 left")
        #expect(toast.tone == .missed && toast.mark == .undo)
        let undo = try #require(toast.undo)
        undo()
        #expect(model.plan?.title == "Afternoon")
        #expect(finished.getMostRecent(calendar: calendar) == before)
    }

    /// From the end of the day, any stop that shows, in one tap.
    @Test(arguments: ["Morning", "Afternoon"]) func itWorksOnceTheDayHasEnded(name: String) throws {
        finished.markCompleted(timeWindowID: try #require(afternoon.uuid), on: today, calendar: calendar)
        try load([habit("Read")])
        #expect(model.plan?.window == nil)

        model.goBack(to: try stop(name))

        #expect(model.plan?.title == name)
        #expect(model.grid.toast?.title == "Back to \(name)")
    }

    /// With no window before it, none counts as finished. Morning is a weekend's here, and Afternoon was made for
    /// Wednesdays alone, so neither yesterday nor the week before has one.
    @Test func itWorksWithNoWindowBeforeIt() throws {
        morning.applicableDayIndexes = [0, 6]
        afternoon.applicableDayIndexes = [3]
        finished.markCompleted(timeWindowID: try #require(afternoon.uuid), on: today, calendar: calendar)
        try load([habit("Read")])

        model.goBack(to: try stop("Afternoon"))

        #expect(finished.getMostRecent(calendar: calendar) == nil)
        #expect(model.plan?.title == "Afternoon")
    }

    /// One that was cleared shows that nothing is left, and stays until Finish Up: it isn't finished again by itself.
    @Test func aClearedStopGoneBackToWaitsForFinishUp() throws {
        try finishYesterday()
        let read = habit("Read")
        let walk = habit("Walk")
        walk.timeWindows = [afternoon]
        try load([read, walk])
        model.tap(read, context: store.context)
        model.settle()

        model.goBack(to: try stop("Morning"))

        #expect(model.plan?.title == "Morning" && shown.isEmpty)
        #expect(model.grid.toast?.message == "None left")
        try load([read, walk])
        #expect(model.plan?.title == "Morning")
        model.finishUp()
        #expect(model.plan?.title == "Afternoon")
        #expect(model.grid.toast?.title == "Finished Up")
    }

    /// Only a finished stop goes anywhere.
    @Test func theOtherStopsAreNoWayAhead() throws {
        try finishYesterday()
        try load([habit("Read")])
        let before = finished.getMostRecent(calendar: calendar)

        for name in ["Morning", "Afternoon"] {
            model.goBack(to: try stop(name))
        }

        #expect(finished.getMostRecent(calendar: calendar) == before)
        #expect(model.plan?.title == "Morning")
        #expect(model.grid.toast == nil)
    }

    // MARK: - The celebration

    /// A tap on a ring is celebrated in the habit's row, with what it added to the week, and yesterday's while it's
    /// being wrapped up too.
    @Test(arguments: [true, false]) func aTapOnARingIsCelebrated(isYesterday: Bool) throws {
        if !isYesterday {
            try finishYesterday()
        }
        let read = habit("Read")
        let run = habit("Run")
        try load([read, run])
        #expect(model.plan?.isForYesterday == isYesterday)

        model.tap(read, context: store.context)

        let day = Day(isYesterday ? yesterday : today, calendar: calendar)
        let celebration = try #require(model.celebration(of: read))
        #expect(celebration.badge == "+1 this week")
        #expect(celebration.on(day, in: .main) == celebration)
        #expect(model.celebration(of: run) == nil)
    }

    /// The last of yesterday's habits done moves the list on to today, which has the same habit still to do: its row there
    /// isn't celebrated, though the message still says yesterday's was done.
    @Test func yesterdaysIsntCelebratedOnTodaysRow() throws {
        let read = habit("Read")
        try load([read])
        #expect(model.plan?.isForYesterday == true)
        model.tap(read, context: store.context)
        #expect(model.celebration(of: read) != nil)

        model.settle()

        #expect(model.plan?.isForYesterday == false)
        #expect(shown == ["Read"])
        #expect(model.grid.toast?.message == "Read, yesterday")
        #expect(model.celebration(of: read) == nil)
    }

    // MARK: - Days

    /// The last 7 days, for progress, and yesterday less the longest cooldown, which a cooldown still running needs.
    @Test(arguments: [(0, 7), (10, 12)]) func theDaysCoverAWeekAndTheLongestCooldown(cooldown: Int, count: Int) throws {
        try load([habit("Read", cooldown: cooldown)])
        #expect(model.days.count == count)
        #expect(model.days.last?.date == today)
        #expect(model.days.last?.isToday == true)
    }

    // MARK: - A row

    /// At the accessibility sizes the ring takes no width from the name: one that fits the card's width is on one line, as
    /// a short one is. It once wrapped beside the ring.
    @Test func theNameHasTheRowsWidthAtTheLargestText() throws {
        #expect(try height(ofRow: "Take vitamins") == height(ofRow: "Run"))
        #expect(try height(ofRow: "Take vitamins every day") > height(ofRow: "Run"))
    }

    /// As tall as a row is at the largest text on a card in a phone 402 wide.
    private func height(ofRow name: String) throws -> CGFloat {
        let habit = habit(name)
        try store.save()
        let size = DynamicTypeSize.accessibility5
        let row = CurrentFocusRow(
            habit: habit, picture: "💊", isNew: false, cell: .empty, ring: nil, isLowMood: false, tapHint: "",
            priority: nil, effect: nil, celebration: nil, progress: 5, isLeaving: false, isFirst: true, isLast: true,
            metrics: FocusMetrics(size), marks: GridMetrics(size).onCurrentFocus, focus: model
        )
        .modelContext(store.context)
        .environment(Router())
        .dynamicTypeSize(size)
        .fontDesign(.rounded)
        return UIHostingController(rootView: row)
            .sizeThatFits(in: CGSize(width: 370, height: CGFloat.greatestFiniteMagnitude)).height
    }
}
