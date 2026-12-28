import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// What the habit form says and allows, and what it saves.
@Suite struct HabitFormTests {
    let store = TestStore()

    func makeHabit(_ type: CheckInType = .success, target: Int = 5, activeDays: [Int] = Array(0...6)) -> Habit {
        let habit = store.makeHabit(name: "Meditate", activeDays: activeDays)
        habit.checkInTypeRaw = type.rawValue
        habit.frequencyPerWeek = Int32(target)
        return habit
    }

    // MARK: - What's missing

    @Test func aNewHabitNeedsOnlyAName() {
        var form = HabitForm()
        #expect(form.missing == "Needs a name")
        form.values.name = "Meditate"
        #expect(form.missing == nil)
        #expect(form.target == 1)
        #expect(form.daysWords == "Every day")
        #expect(form.timeOfDayWords == "All day")
        #expect(form.cooldownWords == "Off")
    }

    @Test func itSaysEverythingMissing() {
        var form = HabitForm()
        form.values.name = "  \n"
        form.values.days = []
        #expect(form.missing == "Needs a name and a day")
        #expect(form.daysWords == "None")
        form.values.name = "Meditate"
        #expect(form.missing == "Needs a day")
    }

    // MARK: - When a new one starts

    /// When a new habit starts, on a day of the week of Sunday, March 8, 2026.
    func startWords(_ form: HabitForm, on day: DayOfWeek.Day) -> String? {
        form.startWords(today: Calendar.newYork.day(2026, 3, 8 + day.rawValue), calendar: .newYork)
    }

    @Test func aNewHabitStartsTodayOrOnTheNextOfItsDays() {
        var form = HabitForm()
        #expect(startWords(form, on: .wed) == nil)
        form.values.name = "Meditate"
        #expect(startWords(form, on: .wed) == "Save it, and it starts today.")
        form.values.days = [.mon, .fri]
        #expect(startWords(form, on: .fri) == "Save it, and it starts today.")
        #expect(startWords(form, on: .wed) == "Save it, and it starts Friday.")
        // Over the end of the week.
        #expect(startWords(form, on: .sat) == "Save it, and it starts Monday.")
        form.values.days = []
        #expect(startWords(form, on: .wed) == nil)
    }

    /// The weekday is the one where the phone is: late on a Wednesday in New York it's already Thursday in Tokyo.
    @Test func todaysWeekdayIsTheCalendars() throws {
        var form = HabitForm()
        form.values.name = "Meditate"
        form.values.days = [.wed]
        let late = Calendar.newYork.day(2026, 3, 11).addingTimeInterval(22 * 60 * 60)
        #expect(form.startWords(today: late, calendar: .newYork) == "Save it, and it starts today.")
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
        #expect(form.startWords(today: late, calendar: tokyo) == "Save it, and it starts Wednesday.")
    }

    @Test func aSavedHabitHasNoStartToSay() {
        #expect(startWords(HabitForm(habit: makeHabit()), on: .wed) == nil)
    }

    // MARK: - Whether leaving loses anything

    @Test func aFormIsChangedOnlyWhileItDiffersFromWhatItOpenedWith() {
        var form = HabitForm(habit: makeHabit())
        #expect(!form.isChanged)

        form.values.days[contains: .sun] = false
        #expect(form.isChanged)
        form.values.days[contains: .sun] = true
        #expect(!form.isChanged)

        form.target = 6
        #expect(form.isChanged)
        form.target = 5
        #expect(!form.isChanged)
    }

    @Test func aNewFormIsUnchangedUntilSomethingIsTyped() {
        var form = HabitForm()
        #expect(!form.isChanged)
        form.values.name = "M"
        #expect(form.isChanged)
    }

    // MARK: - The target

    @Test func aTypeWithOneAnswerADayBringsTheTargetDownAndSaysSo() {
        var form = HabitForm(habit: makeHabit(target: 14))
        #expect(form.targetNotes.isEmpty)

        form.type = .letterGrade
        #expect(form.target == 7)
        #expect(form.targetNotes == ["Was 14. A grade habit takes one answer a day, so 7 is the most."])

        form.type = .successOrFailure
        #expect(form.targetNotes == ["Was 14. A pass or fail habit takes one answer a day, so 7 is the most."])

        // Changing back loses nothing.
        form.type = .success
        #expect(form.target == 14)
        #expect(form.targetNotes.isEmpty)
        #expect(!form.isChanged)
    }

    @Test func choosingAnotherTargetForgetsTheOneBroughtDown() {
        var form = HabitForm(habit: makeHabit(target: 14))
        form.type = .sentimentEmoji
        form.target = 6
        #expect(form.targetNotes.isEmpty)
        form.type = .success
        #expect(form.target == 6)
    }

    /// Set before 7 was the limit for the type. Opening the form alone changes nothing.
    @Test func aStoredTargetOverTheLimitOpensAtIt() {
        let form = HabitForm(habit: makeHabit(.letterGrade, target: 10))
        #expect(form.target == 7)
        #expect(form.targetNotes == ["Was 10. A grade habit takes one answer a day, so 7 is the most."])
        #expect(!form.isChanged)
    }

    @Test func itSaysWhenTheDaysCantReachTheTarget() {
        var form = HabitForm(habit: makeHabit(.letterGrade, target: 5, activeDays: [0, 6]))
        #expect(form.targetNotes == ["It has 2 days a week, so 5 can't be reached."])
        #expect(form.missing == nil)
        form.values.days = [.mon]
        #expect(form.targetNotes == ["It has 1 day a week, so 5 can't be reached."])
        // With no days, that's what it says.
        form.values.days = []
        #expect(form.targetNotes.isEmpty)
        // A plain habit can be done more than once a day.
        form.values.days = [.mon]
        form.type = .success
        #expect(form.targetNotes.isEmpty)
    }

    @Test(arguments: [
        ("5", "5", 5), ("05", "5", 5), ("42", "42", 42), ("123", "12", 12), ("7x", "7", 7), ("", "", 3), ("0", "", 3),
    ])
    func typingATargetKeepsItsDigits(typed: String, shown: String, target: Int) {
        var form = HabitForm(habit: makeHabit(target: 3))
        #expect(form.typeTarget(typed) == shown)
        #expect(form.target == target)
    }

    @Test func typingMoreThanTheTypeAllowsStopsAtItsLimit() {
        var form = HabitForm(habit: makeHabit(.sentimentEmoji, target: 3))
        #expect(form.typeTarget("12") == "7")
        // The field then says 7, which isn't a new target.
        #expect(form.typeTarget("7") == "7")
        #expect(form.targetNotes == ["Was 12. A mood habit takes one answer a day, so 7 is the most."])
    }

    @Test func theTargetsWordsCount() {
        var form = HabitForm()
        #expect(form.targetUnit == "time a week")
        form.target = 2
        #expect(form.targetUnit == "times a week")
        form.target = 0
        #expect(form.target == 1)
    }

    // MARK: - The name

    /// Return adds a line to a field that grows with its text, wherever the cursor is.
    @Test(arguments: ["Make the bed\n", "Make\n the bed", "\nMake the bed"])
    func returnEndsTheTyping(typed: String) {
        let (name, isDone) = HabitForm.name(typing: typed, over: "Make the bed")
        #expect(name == "Make the bed")
        #expect(isDone)
    }

    /// Typed fast, the last letters and Return come in one change, at the name's end, inside it, and as the iPhone corrects
    /// the word they end.
    @Test(arguments: [
        ("Water the plant", "Water the plants\n", "Water the plants"), ("", "Read\n", "Read"),
        ("Water plants", "Water the \nplants", "Water the plants"),
        ("Water the plnt", "Water the plants\n", "Water the plants"), ("Read", "Reads\n\n", "Reads"),
    ])
    func returnRightBehindALetterEndsTheTyping(before: String, typed: String, held: String) {
        let (name, isDone) = HabitForm.name(typing: typed, over: before)
        #expect(name == held)
        #expect(isDone)
    }

    /// Text pasted over several lines isn't Return, wherever it goes and whether or not it ends with one.
    @Test(arguments: [
        ("", "Make\nthe bed\n", "Make the bed"), ("", "Make\nthe bed", "Make the bed"),
        ("Water plants", "Water the\nbig plants", "Water the big plants"),
        ("Water ", "Water the\nbig\nplants\n", "Water the big plants"),
        ("Water", "Water\nthe plants", "Water the plants"),
    ])
    func pastedLinesGoOnOne(before: String, typed: String, held: String) {
        let (name, isDone) = HabitForm.name(typing: typed, over: before)
        #expect(name == held)
        #expect(!isDone)
    }

    /// The picture is the whole name's once Return ends it, though its last letters came with Return.
    @Test func returnRightBehindALetterFindsTheWholeNamesPicture() {
        var form = HabitForm()
        for end in "Water the plant".indices {
            let before = form.values.name
            form.values.name = String("Water the plant"[...end])
            _ = form.nameChanged(from: before)
        }
        #expect(form.values.name == "Water the plant" && form.picture.picture == "💧")
        form.values.name = "Water the plants\n"
        // The field puts the keyboard away, as it's told to, and hears that it was left.
        if form.nameChanged(from: "Water the plant") { form.picture.left() }
        #expect(form.values.name == "Water the plants" && form.picture.picture == "🪴")
    }

    /// The field's text and the picture change together, by the rules `PictureFieldTests` holds.
    @Test func aChangeOfTheNameTellsThePicture() {
        var form = HabitForm()
        /// Types over what the field holds, as the view does, and returns whether Return ended the typing.
        func type(_ name: String) -> Bool {
            let before = form.values.name
            form.values.name = name
            return form.nameChanged(from: before)
        }
        var isDone = type("Meditate ")
        #expect(!isDone && form.picture.picture == "🧘")
        // Return isn't a new name.
        isDone = type("Meditate \n")
        #expect(isDone && form.values.name == "Meditate " && form.picture.picture == "🧘")

        // An emoji at the start goes to the picture. The field then changes to what's left, which is nothing new.
        isDone = type("🎸Meditate ")
        #expect(!isDone && form.values.name == "Meditate " && form.picture.picture == "🎸")
        let picture = form.picture
        isDone = form.nameChanged(from: "🎸Meditate ")
        #expect(!isDone && form.values.name == "Meditate " && form.picture == picture)
        #expect(form.missing == nil)
        _ = type("")
        _ = type("🎸")
        #expect(form.missing == "Needs a name")
    }

    /// The caret is where the typing goes on, though the field is given another name than was typed.
    @Test(arguments: [
        // An emoji typed at the start, before a name, after spaces, and alone.
        ("Guitar", "🎹Guitar", "", "Guitar"),
        ("Guitar", "🎹 Guitar", "", "Guitar"),
        ("", "🎹", "", ""),
        // Chosen above the keyboard, in place of the word it's for.
        ("Guitar", "🎸", "", ""),
        // Pasted at the start, and over the first word.
        ("the plants", "🪴 Water the plants", "Water ", "the plants"),
        ("Water the plants", "🪴 Soak the plants", "Soak", " the plants"),
        // What was left alone reaches into the space that went with the emoji.
        ("A guitar", "🎸 guitar", "", "guitar"),
        // One that comes to the start when what was before it is deleted.
        ("My 🎸 guitar", "🎸 guitar", "", "guitar"),
        // Words that end as what follows them does.
        ("na", "🍌nana", "na", "na"),
        // Return, and lines pasted in the middle.
        ("Water plants", "Water \nplants", "Water ", "plants"),
        ("Water plants", "Water the\nbig plants", "Water the big", " plants"),
    ])
    func theCaretStaysWhereTheTypingIs(before: String, typed: String, upTo: String, after: String) {
        var form = HabitForm()
        form.values.name = before
        _ = form.nameChanged(from: "")
        form.values.name = typed
        _ = form.nameChanged(from: before)
        let name = form.values.name
        #expect(name == upTo + after)
        let caret = HabitForm.caret(in: name, typing: typed, over: before)
        #expect(name[..<caret] == upTo && name[caret...] == after)
    }

    // MARK: - The words

    @Test func timesOfDayAreSaidInTheirOrder() throws {
        let evening = store.makeTimeWindow(name: "Evening", order: 2)
        let morning = store.makeTimeWindow(name: "Morning", order: 0)
        try store.save()
        var form = HabitForm()
        form.values.timeWindows[contains: evening] = true
        form.values.timeWindows[contains: morning] = true
        #expect(form.timeOfDayWords == "Morning, Evening")
        form.values.timeWindows[contains: morning] = false
        #expect(form.timeOfDayWords == "Evening")
    }

    @Test func aSetOfDaysIsChosenInOneTapAndStaysChosen() {
        var days = DayOfWeek.WeekSubset.all.days
        days[isExactly: DayOfWeek.WeekSubset.weekends.days] = true
        #expect(days == [.sat, .sun])
        #expect(FormWords.days(days) == "Weekends")
        // Tapped again.
        days[isExactly: DayOfWeek.WeekSubset.weekends.days] = false
        #expect(days == [.sat, .sun])
    }

    @Test func theCooldownIsInWords() {
        #expect(HabitForm.cooldownChoices.map(HabitForm.cooldownWords).prefix(3) == ["Off", "1 day off", "2 days off"])
    }

    // MARK: - Saving

    @Test func aNewHabitIsSavedLastWithWhatWasChosen() throws {
        let morning = store.makeTimeWindow(name: "Morning", order: 0)
        store.makeHabit(name: "First")
        try store.save()
        var form = HabitForm()
        form.values.name = " Meditate "
        form.type = .letterGrade
        form.target = 4
        form.values.days = [.fri, .mon]
        form.values.timeWindows = [morning]
        form.values.cooldownDays = 2

        let saves = try store.saveCount { try form.save(on: Day(2026, 3, 10), context: store.context) }

        #expect(saves == 1)
        let habits = try Habit.getAll(context: store.context)
        #expect(habits.map(\.name) == ["First", "Meditate"])
        let habit = try #require(habits.last)
        #expect(habit.order == 1)
        #expect(habit.checkInType == .letterGrade)
        #expect(habit.frequencyPerWeek == 4)
        #expect(habit.applicableDayIndexes == [1, 5])
        #expect(habit.timeWindows == [morning])
        #expect(habit.checkInCooldownDays == 2)
    }

    @Test func thePictureIsSavedInTheSameSave() throws {
        var form = HabitForm()
        form.values.name = "Meditate"
        _ = form.nameChanged(from: "")
        // Save tapped straight from the field.
        let saves = try store.saveCount { try form.save(on: Day(2026, 3, 10), context: store.context) }
        #expect(saves == 1)
        let habit = try #require(try Habit.getAll(context: store.context).first)
        #expect(habit.picture == "🧘" && habit.name == "Meditate")

        // Renaming leaves it.
        var rename = HabitForm(habit: habit)
        rename.values.name = "Go for a run"
        _ = rename.nameChanged(from: "Meditate")
        rename.picture.left()
        try rename.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.picture == "🧘" && habit.name == "Go for a run")

        // None is saved as none, and stays so.
        var none = HabitForm(habit: habit)
        none.picture.chooseNone()
        #expect(habit.picture == "🧘")
        try none.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.picture == nil)
        try HabitForm(habit: habit).save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.picture == nil)

        var again = HabitForm(habit: habit)
        again.picture.startSuggesting()
        try again.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.picture == "🏃")
    }

    /// The save is right even when nothing told the form of the name's changes.
    @Test func anEmojiAtTheStartIsSavedAsThePictureAndNotInTheName() throws {
        var form = HabitForm()
        form.values.name = "📖 Read"
        #expect(form.missing == nil)
        try form.save(on: Day(2026, 3, 10), context: store.context)
        let habit = try #require(try Habit.getAll(context: store.context).first)
        #expect(habit.name == "Read" && habit.picture == "📖")
        #expect(habit.nameWithPicture == "📖 Read")

        // Over a picture that was there.
        var edit = HabitForm(habit: habit)
        edit.values.name = "🎸Read more "
        try edit.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.name == "Read more" && habit.picture == "🎸")
        try HabitForm(habit: habit).save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.name == "Read more" && habit.picture == "🎸")

        // An emoji alone is a picture with no name, and a saved name that's one already stays.
        var only = HabitForm()
        only.values.name = " 📖 "
        #expect(only.missing == "Needs a name")
        habit.name = "📖"
        habit.picture = nil
        var saved = HabitForm(habit: habit)
        saved.target = 3
        #expect(saved.missing == nil)
        try saved.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.name == "📖" && habit.picture == nil)
    }

    @Test func aNewPictureIsAChangeUntilItsPutBack() {
        let habit = makeHabit()
        habit.picture = "🧘"
        var form = HabitForm(habit: habit)
        form.picture.placeTapped()
        #expect(!form.isChanged)
        form.picture.choose("🪷")
        #expect(form.isChanged)
        form.picture.choose("🧘")
        #expect(!form.isChanged)
        form.picture.chooseNone()
        #expect(form.isChanged)

        var new = HabitForm()
        new.picture.choose("🎸")
        #expect(new.isChanged)
    }

    // MARK: - What counts, and what each value means

    @Test func whatCountsAndTheLinesAreSaved() throws {
        let habit = makeHabit(.letterGrade)
        var form = HabitForm(habit: habit)
        #expect(form.whatCounts.choiceName == "Any grade")
        #expect(form.meaningsTitle == "What Grades Mean")
        #expect(form.meaningsWords == "None")
        form.whatCounts = WhatCounts(type: .letterGrade, lowest: "B")
        form.values[meaningOf: "A"] = " On time "
        #expect(form.meaningsWords == "1 line")
        form.values[meaningOf: "B"] = "A little late"
        form.values[meaningOf: "C"] = "  "
        #expect(form.meaningsWords == "2 lines")
        #expect(habit.lowestCounting == nil && habit.valueMeanings == nil)

        try form.save(on: Day(2026, 3, 10), context: store.context)

        #expect(habit.whatCounts.words == "B or better")
        #expect(habit.valueMeanings == ["A": "On time", "B": "A little late"])
        #expect(!HabitForm(habit: habit).isChanged)
    }

    /// Any value again, and every line taken out, leaves the columns empty, as a habit that never had them.
    @Test func takingThemOutLeavesNothing() throws {
        let habit = makeHabit(.sentimentEmoji)
        habit.lowestCounting = "🙂"
        habit.valueMeanings = ["🙂": "Wrote a page"]
        var form = HabitForm(habit: habit)
        #expect(form.meaningsTitle == "What Moods Mean")
        form.whatCounts = WhatCounts(type: .sentimentEmoji)
        form.values[meaningOf: "🙂"] = ""
        #expect(form.isChanged)

        try form.save(on: Day(2026, 3, 10), context: store.context)

        #expect(habit.lowestCounting == nil)
        #expect(habit.valueMeanings == nil)
    }

    /// A lowest grade means nothing to another type. Changing the type back before saving brings it back, and the lines
    /// stay with the habit whatever its type.
    @Test func changingTheTypeSetsWhatCountsAside() throws {
        let habit = makeHabit(.letterGrade)
        habit.lowestCounting = "B"
        habit.valueMeanings = ["A": "On time"]
        var form = HabitForm(habit: habit)
        form.type = .sentimentEmoji
        #expect(form.whatCounts.choiceName == "Any mood")
        #expect(form.meaningsWords == "None")
        form.type = .letterGrade
        #expect(form.whatCounts.choiceName == "B or better")
        #expect(!form.isChanged)

        form.type = .success
        try form.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.lowestCounting == nil)
        #expect(habit.valueMeanings == ["A": "On time"])
        #expect(!habit.hasMeanings)
    }

    // MARK: - Why

    @Test func aWhyIsSavedWithoutTheSpacesAroundIt() throws {
        var form = HabitForm()
        form.values.name = "Stretch"
        form.values.why = " So I'm not stiff at my desk. "

        let habit = try form.save(on: Day(2026, 3, 10), context: store.context)

        #expect(habit.why == "So I'm not stiff at my desk.")
        let opened = HabitForm(habit: habit)
        #expect(opened.values.why == "So I'm not stiff at my desk." && !opened.isChanged)
    }

    /// Emptied, or nothing but spaces, it's as a habit that never had one, so its page and its reminders don't show a
    /// blank.
    @Test(arguments: ["", "  "])
    func aWhyTakenOutLeavesNothing(typed: String) throws {
        let habit = makeHabit()
        habit.why = "So I'm not stiff at my desk."
        var form = HabitForm(habit: habit)
        form.values.why = typed
        #expect(form.isChanged)
        #expect(habit.why == "So I'm not stiff at my desk.")

        try form.save(on: Day(2026, 3, 10), context: store.context)

        #expect(habit.why == nil)
    }

    /// It isn't part of the target, so writing one starts no new record.
    @Test func aWhyIsNoNewTarget() throws {
        let habit = makeHabit(target: 5)
        try HabitForm(habit: habit).save(on: Day(2026, 3, 10), context: store.context)
        var form = HabitForm(habit: habit)
        form.values.why = "So I sleep."
        try form.save(on: Day(2026, 3, 20), context: store.context)
        #expect(try TargetRecord.all(of: habit, context: store.context).count == 1)
    }

    @Test func editingChangesTheHabitOnlyWhenSaved() throws {
        let habit = makeHabit(target: 5)
        try store.save()
        var form = HabitForm(habit: habit)
        form.values.name = "Meditate twice"
        form.target = 2
        #expect(habit.name == "Meditate")
        #expect(!store.context.hasChanges)

        try form.save(on: Day(2026, 3, 10), context: store.context)

        #expect(habit.name == "Meditate twice")
        #expect(habit.frequencyPerWeek == 2)
        #expect(try Habit.getCount(context: store.context) == 1)
    }

    @Test func aFailedSaveAddsNoHabitAndKeepsTheForm() throws {
        let store = TestStore(onDisk: true)
        store.makeHabit()
        try store.save()
        var form = HabitForm()
        form.values.name = "Meditate"
        try store.breakFile()

        #expect(throws: (any Error).self) { try form.save(on: Day(2026, 3, 10), context: store.context) }

        #expect(!store.context.hasChanges)
        #expect(form.values.name == "Meditate")
        #expect(form.isChanged)
    }
}
