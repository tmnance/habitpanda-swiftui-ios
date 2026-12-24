import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// Which check-ins are celebrated, what the badge says, which mark the sparks are around, and how each piece moves
/// (`docs/UX.md`, The Celebration).
@Suite struct CelebrationTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 3, 1), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork)
    let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})

    var today: GridDay { days[9] }
    var yesterday: GridDay { days[8] }

    func makeHabit(
        _ type: CheckInType = .success, name: String = "Habit", timesAWeek: Int = 5, lowest: String? = nil
    ) throws -> Habit {
        let habit = store.makeHabit(name: name)
        habit.checkInTypeRaw = type.rawValue
        habit.frequencyPerWeek = Int32(timesAWeek)
        habit.lowestCounting = lowest
        try store.save()
        load()
        return habit
    }

    func makeNumberHabit(_ rule: AmountRule, amount: Double) throws -> Habit {
        let habit = try makeHabit(.number)
        habit.amount = amount
        habit.amountRule = rule.rawValue
        try store.save()
        load()
        return habit
    }

    func load() {
        grid.load(habits: try! Habit.getAll(context: store.context), days: days, context: store.context)
    }

    /// What a check-in with the value, made in the grid, sets off.
    func celebration(_ habit: Habit, _ value: String?, on day: GridDay? = nil) -> Celebration? {
        grid.checkIn(habit, on: day ?? today, value: value, context: store.context)
        return grid.celebration
    }

    // MARK: - Which check-ins

    @Test func aCheckInOnTodayIsCelebrated() throws {
        let habit = try makeHabit()
        grid.tap(habit, on: today, context: store.context)
        let celebration = try #require(grid.celebration)
        #expect(celebration.badge == "+1 this week")
        #expect(celebration.day == today.day)
        #expect(celebration.place == .main)
        #expect(celebration.hasSparks)
        #expect(celebration.wait == 0)
    }

    /// Today and the six days before it, the ones the habit's progress counts. A day before them, or after today, adds
    /// nothing to the week.
    @Test func onlyTheLastSevenDaysAre() throws {
        let habit = try makeHabit().persistentModelID
        let today = Day(2026, 3, 10)
        func isCelebrated(_ day: Day) -> Bool { Celebration(gain: 1, habit: habit, day: day, today: today) != nil }
        // Across the start of daylight saving, on the 8th.
        for day in 4...10 {
            #expect(isCelebrated(Day(2026, 3, day)), "March \(day)")
        }
        #expect(!isCelebrated(Day(2026, 3, 3)))
        #expect(!isCelebrated(Day(2026, 3, 11)))
    }

    @Test func aPastDayIsWhileItsInTheWeek() throws {
        let habit = try makeHabit()
        #expect(celebration(habit, nil, on: days[3])?.badge == "+1 this week")
        #expect(celebration(habit, nil, on: days[2]) == nil)
        #expect(grid.toast?.title == "Checked In", "it still says what was done")
    }

    @Test func aMissADayOffAndTakingOneBackArent() throws {
        let habit = try makeHabit(.successOrFailure)
        #expect(celebration(habit, "❌") == nil)
        #expect(celebration(habit, "✅") != nil)
        grid.takeDayOff(habit, on: today, context: store.context)
        #expect(grid.celebration == nil)

        let plain = try makeHabit()
        grid.tap(plain, on: today, context: store.context)
        #expect(grid.celebration != nil)
        grid.tap(plain, on: today, context: store.context)
        #expect(grid.toast?.title == "Removed")
        #expect(grid.celebration == nil)
    }

    /// Past the target, and each one of a habit done several times a day.
    @Test func everyOneThatCountsIs() throws {
        let often = try makeHabit(timesAWeek: 14)
        for _ in 1...3 {
            grid.tap(often, on: today, context: store.context)
            #expect(grid.celebration?.badge == "+1 this week")
        }
        let once = try makeHabit(timesAWeek: 1)
        store.makeCheckIn(for: once, on: days[6].date, type: .success, value: nil)
        try store.save()
        load()
        #expect(celebration(once, nil) != nil)
    }

    /// A grade or mood too low to count adds nothing, and neither does an amount short of the habit's.
    @Test func oneThatDoesntCountIsnt() throws {
        let graded = try makeHabit(.letterGrade, lowest: "B")
        #expect(celebration(graded, "C") == nil)
        #expect(celebration(graded, "B") != nil)
        let mood = try makeHabit(.sentimentEmoji, lowest: "🙂")
        #expect(celebration(mood, "😐") == nil)
        #expect(celebration(mood, "😄") != nil)
        let sleep = try makeNumberHabit(.orMore, amount: 7)
        #expect(celebration(sleep, "6.5") == nil)
        #expect(celebration(sleep, "7") != nil)
        let coffee = try makeNumberHabit(.orFewer, amount: 2)
        #expect(celebration(coffee, "3") == nil)
        #expect(celebration(coffee, "0")?.badge == "+1 this week")
    }

    /// An answer in place of another adds what it counts for less what that one did: nothing, when both count or it's
    /// worse.
    @Test func anAnswerInPlaceOfAnotherAddsTheDifference() throws {
        let graded = try makeHabit(.letterGrade, lowest: "B")
        #expect(celebration(graded, "B") != nil)
        #expect(celebration(graded, "A") == nil)
        #expect(celebration(graded, "D") == nil)
        #expect(celebration(graded, "A") != nil)

        let pages = try makeNumberHabit(.weeklyTotal, amount: 100)
        #expect(celebration(pages, "30")?.badge == "+30 this week")
        #expect(celebration(pages, "42.5")?.badge == "+12.5 this week")
        #expect(celebration(pages, "42.5") == nil)
        #expect(celebration(pages, "10") == nil)
        // A day off counts for nothing, so what takes its place adds all of itself.
        grid.takeDayOff(pages, on: yesterday, context: store.context)
        #expect(celebration(pages, "7", on: yesterday)?.badge == "+7 this week")
    }

    /// Amounts have a tenth at most, and what one adds is said to a tenth too.
    @Test func whatItAddsIsToATenth() throws {
        let water = try makeNumberHabit(.weeklyTotal, amount: 10)
        #expect(celebration(water, "0.1")?.badge == "+0.1 this week")
        #expect(celebration(water, "0.3")?.gain == 0.2)
    }

    // MARK: - Where, when, and for how long

    @Test func itsForTheOneHabitsRowAndTheOneMark() throws {
        let habit = try makeHabit(name: "Read")
        let other = try makeHabit(name: "Run")
        grid.tap(habit, on: today, context: store.context)
        let celebration = try #require(grid.celebration(of: habit))
        #expect(grid.celebration(of: other) == nil)
        #expect(celebration.on(today.day, in: .main) == celebration)
        #expect(celebration.on(yesterday.day, in: .main) == nil)
        // A habit's page shows today in its card, among the recent days, and in the month.
        #expect(celebration.on(today.day, in: .recentDays) == nil)
        #expect(celebration.on(today.day, in: .month) == nil)
    }

    /// Around the mark that was tapped, or whose options it was made in.
    @Test(arguments: [Celebration.Place.main, .recentDays, .month]) func itsAroundTheMarkTapped(
        place: Celebration.Place
    ) throws {
        let habit = try makeHabit()
        grid.tap(habit, on: today, in: place, context: store.context)
        #expect(grid.celebration?.place == place)

        // A past day's tap opens its options.
        grid.tap(habit, on: yesterday, in: place, context: store.context)
        #expect(grid.openDay?.place == place)
        grid.checkIn(habit, on: yesterday, value: nil, context: store.context)
        #expect(grid.celebration?.place == place)
        #expect(grid.celebration?.day == yesterday.day)
    }

    /// Made in a day's options, it waits for the sheet to close.
    @Test func itWaitsForTheOptionsToClose() throws {
        let habit = try makeHabit(.letterGrade)
        grid.tap(habit, on: today, context: store.context)
        #expect(grid.openDay != nil)
        #expect(celebration(habit, "A")?.wait == PriorityEffect.optionsClosing)
        #expect(grid.openDay == nil)
        // One of the values on the habit's page has no sheet to wait for.
        #expect(celebration(habit, nil, on: yesterday)?.wait == 0)
    }

    /// The next check-in takes the last one's place at once, the same habit's too.
    @Test func theNextOneTakesOver() throws {
        let read = try makeHabit(name: "Read", timesAWeek: 14)
        let run = try makeHabit(name: "Run")
        grid.tap(read, on: today, context: store.context)
        let first = try #require(grid.celebration)
        grid.tap(read, on: today, context: store.context)
        #expect(grid.celebration(of: read) != nil)
        #expect(grid.celebration?.id != first.id)
        grid.tap(run, on: today, context: store.context)
        #expect(grid.celebration(of: read) == nil)
        #expect(grid.celebration(of: run) != nil)
    }

    /// The badge and the panda stay as long as the message, and Undo takes them away with the check-in, whether or not
    /// what called it closed the message first. The Undo of an earlier check-in leaves the later one's.
    @Test func undoTakesItAway() throws {
        let habit = try makeHabit(name: "Read")
        let other = try makeHabit(name: "Run")
        grid.tap(habit, on: today, context: store.context)
        let undo = try #require(grid.toast?.undo)
        #expect(grid.celebration(of: habit) != nil)

        undo()

        #expect(grid.toast == nil)
        #expect(grid.celebration == nil)

        grid.tap(habit, on: today, context: store.context)
        let undoTheFirst = try #require(grid.toast?.undo)
        grid.tap(other, on: today, context: store.context)
        undoTheFirst()
        #expect(grid.celebration(of: other) != nil)
        #expect(try store.checkIns().map(\.habit) == [other])
    }

    /// A priority done today has its own stars in place of the sparks, and the rest is the same. On a past day it has no
    /// stars that fly, so it has the sparks.
    @Test func aPriorityHasItsStarsInPlaceOfTheSparks() throws {
        let habit = try makeHabit()
        try habit.setPriority(true, on: today.day, context: store.context)
        try habit.setPriority(true, on: yesterday.day, context: store.context)
        load()
        let done = try #require(celebration(habit, nil))
        #expect(!done.hasSparks)
        #expect(done.badge == "+1 this week")
        #expect(grid.effect(on: habit)?.kind == .done)
        #expect(celebration(habit, nil, on: yesterday)?.hasSparks == true)
    }

    /// A check-in that couldn't be saved isn't celebrated, and neither is the one before it any longer.
    @Test func aFailedSaveIsnt() throws {
        let habit = try makeHabit(timesAWeek: 14)
        let doomed = store.makeHabit(name: "Doomed")
        try store.save()
        grid.tap(habit, on: today, context: store.context)
        #expect(grid.celebration != nil)
        // A new check-in whose habit is deleted in the same save, which fails it.
        store.makeCheckIn(for: doomed, on: today.date, type: .success, value: nil)
        store.context.delete(doomed)

        grid.tap(habit, on: today, context: store.context)

        #expect(grid.toast?.title == "Couldn't Save")
        #expect(grid.celebration == nil)
        #expect(try store.checkIns(of: habit).count == 1)
    }

    /// A read that fails after the save says so, and nothing is celebrated over it: the grid couldn't show it.
    @Test(arguments: [CheckInType.success, .dayOff]) func aFailedReadIsnt(type: CheckInType) throws {
        let disk = TestStore(onDisk: true)
        let habit = disk.makeHabit()
        try habit.setPriority(true, on: today.day, context: disk.context)
        // The reminders are refreshed between the save and the read.
        let grid = HabitGridModel(calendar: .newYork, refreshReminders: { try? disk.breakFile() })
        grid.load(habits: [habit], days: days, context: disk.context)
        #expect(grid.toast == nil)

        let saves = disk.saveCount {
            if type == .dayOff {
                grid.takeDayOff(habit, on: today, context: disk.context)
            } else {
                grid.tap(habit, on: today, context: disk.context)
            }
        }

        #expect(saves == 1)
        #expect(grid.toast?.title == "Couldn't Load")
        #expect(grid.toast?.message == "Your change was saved. What's shown may be out of date.")
        #expect(grid.celebration == nil)
        #expect(grid.effect(on: habit) == nil)
    }

    // MARK: - How it moves

    /// Out of the mark, growing all the way to their places, then fading. Nothing shows before or after.
    @Test func theSparksFlyOutAndFade() {
        #expect(SparkFlight(progress: 0).opacity == 0)
        #expect(abs(SparkFlight(progress: 0).scale - SparkFlight.start) < 0.001)
        #expect(SparkFlight(progress: 1).opacity == 0)
        // Taken away by the next check-in, or once it's over.
        #expect(SparkFlight(progress: 2).opacity == 0)
        let steps = stride(from: 0.01, to: 1, by: 0.01).map { SparkFlight(progress: $0) }
        for (earlier, later) in zip(steps, steps.dropFirst()) {
            #expect(earlier.scale <= later.scale)
            #expect(earlier.opacity >= later.opacity)
        }
        #expect(SparkFlight(progress: SparkFlight.landing).scale == 1)
        #expect(SparkFlight(progress: SparkFlight.landing).opacity == 1)
    }

    /// The mark isn't there while the day's options close, comes in small, goes a little past its size, and is at rest at
    /// the end.
    @Test func theMarkLandsAtRest() {
        #expect(Landing(at: -0.1).opacity == 0)
        #expect(abs(Landing(at: 0).scale - Landing.start) < 0.001)
        let scales = stride(from: 0, through: Landing.length, by: 0.01).map { Landing(at: $0).scale }
        let largest = scales.max() ?? 0
        #expect(largest > 1.02 && largest < 1.2)
        let end = Landing(at: Landing.length)
        #expect(end.scale == 1 && end.opacity == 1)
        #expect(abs(Landing(at: Landing.length - 0.01).scale - 1) < 0.02, "so nothing jumps")
    }
}
