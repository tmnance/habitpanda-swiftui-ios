import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// Which days meet a habit's Apple Health rule, and how the store keeps one.
@Suite struct HealthRuleTests {
    static let kept: [(rule: HealthRule, stored: String, words: String)] = [
        (.workout(nil, minutes: nil), "workout", "Any workout"),
        (.workout(.run, minutes: nil), "workout:run", "Running"),
        (.workout(.run, minutes: 20), "workout:run:20", "Running, 20 minutes or more"),
        (.workout(nil, minutes: 20), "workout::20", "Any workout, 20 minutes or more"),
        (.steps(8_000), "steps:8000", "\(8_000.formatted()) steps or more"),
    ]

    @Test func aRuleIsKeptAsTextAndSaidInWords() {
        for (rule, stored, words) in Self.kept {
            #expect(rule.stored == stored)
            #expect(HealthRule(stored: stored) == rule)
            #expect(rule.words == words)
        }
    }

    /// The text is in the store and in backups, so a kind's name never changes.
    @Test func everyKindOfWorkoutKeepsItsName() {
        #expect(
            HealthWorkout.allCases.map(\.rawValue) == [
                "walk", "run", "hike", "ride", "swim", "strength", "core", "intervals", "yoga", "pilates", "rowing",
                "elliptical", "stairs", "dance",
            ])
        for workout in HealthWorkout.allCases {
            #expect(HealthRule(stored: "workout:\(workout.rawValue)") == .workout(workout, minutes: nil))
        }
        #expect(Set(HealthWorkout.allCases.map(\.name)).count == HealthWorkout.allCases.count)
    }

    @Test(arguments: [
        "", "steps", "steps:", "steps:0", "steps:-5", "steps:many", "steps:8000:2", "workout:juggling", "workout:run:",
        "workout:run:0", "workout:run:20:1", "sleep:8",
    ])
    func whatIsntARuleIsNone(_ text: String) {
        #expect(HealthRule(stored: text) == nil)
    }

    @Test func aWorkoutMeetsItWithItsKindAndLength() {
        let day = HealthDay(
            workouts: [.init(kind: .walk, minutes: 45), .init(kind: .run, minutes: 19.9)], steps: 20_000)
        #expect(HealthRule.workout(nil, minutes: nil).isMet(by: day))
        #expect(HealthRule.workout(nil, minutes: 45).isMet(by: day))
        #expect(HealthRule.workout(.run, minutes: nil).isMet(by: day))
        // Neither a run that's too short nor a walk that's long enough is a run of 20 minutes.
        #expect(!HealthRule.workout(.run, minutes: 20).isMet(by: day))
        #expect(!HealthRule.workout(.swim, minutes: nil).isMet(by: day))
        #expect(!HealthRule.workout(nil, minutes: nil).isMet(by: HealthDay(steps: 20_000)))
        // A kind the app has no name for is still a workout.
        let other = HealthDay(workouts: [.init(kind: nil, minutes: 30)])
        #expect(HealthRule.workout(nil, minutes: 30).isMet(by: other))
        #expect(!HealthRule.workout(.run, minutes: nil).isMet(by: other))
    }

    @Test func stepsMeetItAtTheNumber() {
        #expect(HealthRule.steps(8_000).isMet(by: HealthDay(steps: 8_000)))
        #expect(!HealthRule.steps(8_000).isMet(by: HealthDay(steps: 7_999)))
        #expect(!HealthRule.steps(8_000).isMet(by: HealthDay(workouts: [.init(kind: .walk, minutes: 90)])))
    }

    // MARK: - The sheet

    let store = TestStore()
    let today = Day(2026, 3, 10)

    /// It opens with a choice that can be saved, and each kind of rule keeps its own choices while the other shows.
    @Test func theSheetHoldsARule() throws {
        let habit = store.makeHabit()
        var form = HealthRuleForm(habit: habit)
        #expect(form.isNew && !form.isChanged)
        #expect(form.values.rule == .workout(nil, minutes: nil))
        form.values.workout = .run
        form.values.minutes = 20
        form.values.isSteps = true
        form.values.steps = 10_000
        #expect(form.values.rule == .steps(10_000))
        form.values.isSteps = false
        #expect(form.values.rule == .workout(.run, minutes: 20) && form.isChanged)
        #expect(habit.healthRule == nil)

        let saves = try store.saveCount { try form.save(today: today, context: store.context) }

        #expect(saves == 1 && habit.healthRule == .workout(.run, minutes: 20))
        let again = HealthRuleForm(habit: habit)
        #expect(!again.isNew && !again.isChanged && again.values.rule == .workout(.run, minutes: 20))
    }

    @Test func itsNoteSaysWhenItChecksInAndWhereToLookIfItDoesnt() throws {
        let habit = store.makeHabit()
        let note = "Checks in once a day, from today on. A day you've already answered stays as it is."
        #expect(HealthRuleForm(habit: habit).note == note)
        try habit.setHealthRule(.steps(8_000), today: today, context: store.context)
        #expect(
            HealthRuleForm(habit: habit).note
                == note + " If it never checks in, see what HabitPanda can read in the Health app.")
    }

    @Test func everyChoiceHasItsOwnWords() {
        #expect(HealthRuleForm.workouts.count == HealthWorkout.allCases.count + 1)
        #expect(HealthRuleForm.name(of: HealthRuleForm.workouts[0]) == "Any Workout")
        #expect(HealthRuleForm.minutes.map(HealthRuleForm.name(ofMinutes:)).prefix(2) == ["Any Length", "5 Minutes"])
        // What a new rule for steps starts at is one of the choices.
        #expect(HealthRuleForm.steps.contains(HealthRuleForm.Values().steps))
    }
}

/// What Apple Health checks in, given what it holds.
@Suite struct HealthCheckInTests {
    let store = TestStore()
    let today = Day(2026, 3, 10)
    var context: ModelContext { store.context }

    static let run = HealthDay(workouts: [.init(kind: .run, minutes: 30)])

    func makeRunner(_ type: CheckInType = .success, name: String = "Run", since: Day? = nil) throws -> Habit {
        let habit = store.makeHabit(name: name)
        habit.checkInTypeRaw = type.rawValue
        try habit.setHealthRule(.workout(.run, minutes: nil), today: since ?? today, context: context)
        return habit
    }

    func check(_ found: [Day: HealthDay], today: Day? = nil) throws -> Int {
        try Habit.checkInFromHealth(found, today: today ?? self.today, context: context)
    }

    @Test(arguments: [(CheckInType.success, String?.none), (.successOrFailure, "✅")])
    func aDayThatMeetsTheRuleIsCheckedInOnce(type: CheckInType, value: String?) throws {
        let habit = try makeRunner(type)

        var made = 0
        let saves = try store.saveCount { made = try check([today: Self.run]) }

        #expect(made == 1 && saves == 1)
        let checkIn = try #require(try store.checkIns(of: habit).first)
        #expect(checkIn.day == today && checkIn.type == type && checkIn.value == value && checkIn.isFromHealth)
        #expect(habit.firstCheckInDay == today)
        // It's read again each time the app comes forward.
        let more = try store.saveCount { made = try check([today: Self.run]) }
        #expect(made == 0 && more == 0)
        #expect(try store.checkIns().count == 1)
    }

    @Test func aDayThatDoesntMeetItIsLeftOpen() throws {
        let habit = try makeRunner()
        #expect(try check([:]) == 0)
        #expect(try check([today: HealthDay(workouts: [.init(kind: .walk, minutes: 30)])]) == 0)
        // It's read again later the same day.
        #expect(try check([today: Self.run]) == 1)
        #expect(try store.checkIns(of: habit).count == 1)
    }

    /// A miss, a day off, or a check-in: whatever the owner gave the day stays, and taking it back doesn't let Apple Health
    /// in.
    @Test(arguments: [
        (CheckInType.successOrFailure, String?.some("❌")), (.dayOff, nil), (.successOrFailure, "✅"),
    ])
    func anAnswerOfTheOwnersStays(type: CheckInType, value: String?) throws {
        let habit = try makeRunner(.successOrFailure)
        store.makeCheckIn(for: habit, on: today.start(in: .newYork), type: type, value: value)
        try store.save()

        #expect(try check([today: Self.run]) == 0)

        let kept = try store.checkIns(of: habit)
        #expect(kept.count == 1 && kept[0].type == type && kept[0].value == value && !kept[0].isFromHealth)
        try habit.removeCheckIns(through: today, context: context)
        #expect(try check([today: Self.run]) == 0)
        #expect(try store.checkIns().isEmpty)
    }

    @Test func aCheckInTakenBackDoesntComeAgain() throws {
        let habit = try makeRunner()
        #expect(try check([today: Self.run]) == 1)
        try habit.removeCheckIns(through: today, context: context)
        #expect(try check([today: Self.run]) == 0)
        #expect(try store.checkIns().isEmpty)
        // The next day is its own.
        let tomorrow = today.adding(days: 1)
        #expect(try check([today: Self.run, tomorrow: Self.run], today: tomorrow) == 1)
        #expect(try store.checkIns().map(\.day) == [tomorrow])
    }

    /// A run from before the rule was set isn't filled in. One that reaches Apple Health a few days late is.
    @Test func itStartsTheDayItsSetAndReadsAWeekBack() throws {
        let habit = try makeRunner()
        let found = Dictionary(uniqueKeysWithValues: (-9...9).map { (today.adding(days: $0), Self.run) })
        #expect(try check(found) == 1)
        #expect(try store.checkIns(of: habit).map(\.day) == [today])
        // Not opened for nine days: the last seven are read, and the two before them stay open.
        let later = today.adding(days: 9)
        #expect(try check(found, today: later) == 7)
        #expect(try store.checkIns(of: habit).map(\.day) == [today] + (3...9).map { today.adding(days: $0) })
        // It remembers no more days than it reads.
        #expect(habit.healthDaysRaw?.count == 7)
    }

    /// Changing the rule doesn't go back over the days before it, or check the same day in twice.
    @Test func aChangedRuleStartsToday() throws {
        let habit = try makeRunner(since: today.adding(days: -3))
        #expect(try check([today: Self.run]) == 1)
        try habit.removeCheckIns(through: today, context: context)
        try habit.setHealthRule(.workout(nil, minutes: nil), today: today, context: context)
        #expect(try check([today: Self.run, today.adding(days: -1): Self.run]) == 0)
    }

    /// A grade, a mood, or an amount is the owner's to give. The rule is kept, for if the habit is done or not again.
    @Test(arguments: [CheckInType.letterGrade, .sentimentEmoji, .number]) func onlyAHabitThatsDoneOrNotDoes(
        type: CheckInType
    ) throws {
        let habit = try makeRunner()
        habit.checkInTypeRaw = type.rawValue
        try store.save()
        #expect(!habit.canCheckItselfIn && habit.healthRule == nil && habit.healthRuleRaw != nil)
        #expect(try check([today: Self.run]) == 0)
        #expect(try store.checkIns().isEmpty)
    }

    @Test func removingTheRuleKeepsWhatItRecordedAndUndoBringsItBack() throws {
        let habit = try makeRunner()
        #expect(try check([today: Self.run]) == 1)
        let removed = try habit.removeHealthRule(context: context)
        #expect(habit.healthRule == nil && habit.healthDaysRaw == nil)
        #expect(try store.checkIns().count == 1)
        #expect(try check([today.adding(days: 1): Self.run], today: today.adding(days: 1)) == 0)

        try habit.restoreHealthRule(removed, context: context)
        #expect(habit.healthRule == .workout(.run, minutes: nil) && habit.healthDays.contains(today))
    }

    // MARK: - Saying so

    /// What it did since the last time it said, oldest day first, and not what the owner did.
    @Test func whatItDidSinceIsReadForTheMessage() throws {
        let habit = try makeRunner(since: today.adding(days: -2))
        #expect(try check([today: Self.run, today.adding(days: -1): Self.run]) == 2)
        store.makeCheckIn(for: habit, on: today.start(in: .newYork), type: .success, value: nil)
        try store.save()

        let made = try CheckIn.fromHealth(after: .distantPast, today: today, context: context)
        #expect(made.map(\.day) == [today.adding(days: -1), today])
        // Once said, they aren't said again.
        let last = try #require(made.map(\.createdAt).max())
        #expect(try CheckIn.fromHealth(after: last, today: today, context: context).isEmpty)
    }

    @Test func theMessageNamesTheDayOrEachHabitOnce() throws {
        let runner = try makeRunner(since: today.adding(days: -2))
        #expect(try check([today: Self.run]) == 1)
        let calendar = Calendar.newYork
        let one = FancyToast.fromHealth(
            try store.checkIns(), today: today.start(in: calendar), calendar: calendar
        ) {}
        #expect(one.title == "Checked In" && one.tone == .done && one.undo != nil)
        #expect(one.message == "Run, today, from Apple Health")

        _ = try makeRunner(name: "Move", since: today.adding(days: -2))
        #expect(try check([today: Self.run, today.adding(days: -1): Self.run]) == 3)
        let several = FancyToast.fromHealth(
            try store.checkIns(sortBy: [SortDescriptor(\.dayRaw), SortDescriptor(\.createdAt)]),
            today: today.start(in: calendar), calendar: calendar
        ) {}
        #expect(several.message.hasSuffix(", from Apple Health"))
        #expect(several.message.components(separatedBy: runner.name).count == 2)
    }

    @Test func undoTakesBackAllOfThemInOneSaveForGood() throws {
        let runner = try makeRunner()
        let mover = try makeRunner(name: "Move")
        store.makeCheckIn(for: mover, on: today.adding(days: -4).start(in: .newYork), type: .success, value: nil)
        try store.save()
        #expect(try check([today: Self.run]) == 2)
        let made = try store.checkIns().filter(\.isFromHealth)

        let saves = try store.saveCount { try Habit.takeBackFromHealth(made, context: context) }

        #expect(saves == 1)
        #expect(try store.checkIns().map(\.day) == [today.adding(days: -4)])
        #expect(runner.firstCheckInDay == nil && mover.firstCheckInDay == today.adding(days: -4))
        #expect(try check([today: Self.run]) == 0)
        // Again, as with a second tap or after its habit is gone, does nothing.
        try Habit.takeBackFromHealth(made, context: context)
        #expect(try store.checkIns().count == 1)
    }

    /// Undoing a delete brings one back as it was, still from Apple Health.
    @Test func aDeletedOneComesBackAsItWas() throws {
        let habit = try makeRunner()
        #expect(try check([today: Self.run]) == 1)
        let deleted = try habit.deleteCheckIns(try store.checkIns(), context: context)
        #expect(try store.checkIns().isEmpty)
        try habit.restore(deleted, context: context)
        #expect(try store.checkIns().map(\.isFromHealth) == [true])
    }

    @Test func theHistorySaysWhereItCameFrom() {
        let calendar = Calendar.newYork
        let added = today.start(in: calendar).addingTimeInterval(9 * 3600)
        let english = Locale(identifier: "en_US")
        #expect(
            HistoryWords.detail(
                name: "Done", day: today, addedAt: added, isFromHealth: true, calendar: calendar, locale: english)
                == "Done, from Apple Health")
    }
}
