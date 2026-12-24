import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// What Current Focus's taps and Finish Up do. A tap on a ring checks in on the day shown, yesterday's too, and the
/// habit stays for a moment with its mark before it leaves, taking no taps, so a quick second tap can't land on the
/// habit that moves up into its place. The finished windows go to defaults of their own here, never the app's.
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

    /// From today's first window, one back is yesterday's last. The message names the window that shows then, not the one
    /// that counts as finished.
    @Test func undoLastFinishGoesBackOneWindow() throws {
        finished.markCompleted(timeWindowID: try #require(morning.uuid), on: today, calendar: calendar)
        try load([habit("Read")])
        #expect(model.plan?.window?.name == "Afternoon")
        #expect(model.plan?.canUndo == true)

        model.undoLastFinish()

        #expect(finished.getMostRecent(calendar: calendar)?.date == yesterday)
        #expect(model.plan?.window?.name == "Morning")
        #expect(model.grid.toast?.message == "Back to Morning.")
        #expect(model.plan?.canUndo == false)
    }

    /// From the end of the day it goes back to the last window.
    @Test func undoLastFinishFromTheEndOfTheDay() throws {
        finished.markCompleted(timeWindowID: try #require(afternoon.uuid), on: today, calendar: calendar)
        try load([habit("Read")])
        #expect(model.plan?.window == nil)

        model.undoLastFinish()

        #expect(model.plan?.window?.name == "Afternoon")
        #expect(model.grid.toast?.message == "Back to Afternoon.")
    }

    /// With no window before the one undone, none counts as finished, and it still says which one shows. Morning is a
    /// weekend's here, and Afternoon was made for Wednesdays alone, so neither yesterday nor the week before has one.
    @Test func undoLastFinishWithNoWindowBeforeIt() throws {
        morning.applicableDayIndexes = [0, 6]
        afternoon.applicableDayIndexes = [3]
        finished.markCompleted(timeWindowID: try #require(afternoon.uuid), on: today, calendar: calendar)
        try load([habit("Read")])

        model.undoLastFinish()

        #expect(finished.getMostRecent(calendar: calendar) == nil)
        #expect(model.plan?.window?.name == "Afternoon")
        #expect(model.grid.toast?.message == "Back to Afternoon.")
    }

    /// It goes back only over what was finished today. Yesterday's is over.
    @Test func undoLastFinishLeavesYesterdays() throws {
        try finishYesterday()
        try load([habit("Read")])
        #expect(model.plan?.canUndo == false)
        let before = finished.getMostRecent(calendar: calendar)

        model.undoLastFinish()

        #expect(finished.getMostRecent(calendar: calendar) == before)
        #expect(model.plan?.isForYesterday == false)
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
