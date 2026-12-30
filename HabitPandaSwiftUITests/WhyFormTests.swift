import Foundation
import SwiftData
import Testing
import UserNotifications

@testable import HabitPandaSwiftUI

/// What the sheet for a habit's why starts with, what it says about who can see it, what it saves, and what removing one
/// does.
@Suite struct WhyFormTests {
    let store = TestStore()

    func makeHabit(why: String? = nil, showsInReminders: Bool = false) throws -> Habit {
        let habit = store.makeHabit()
        habit.why = why
        habit.showsWhyInReminders = showsInReminders
        try store.save()
        return habit
    }

    @Test func aNewWhyStartsEmptyAndPrivate() throws {
        var form = WhyForm(habit: try makeHabit())
        #expect(form.title == "Add a Why" && form.isNew)
        #expect(form.values == .init(text: "", showsInReminders: false))
        #expect(!form.isChanged)
        #expect(form.missing == "Needs a few words")
        form.values.text = " \n "
        #expect(form.missing == "Needs a few words")
        form.values.text = "So I'm not stiff."
        #expect(form.missing == nil && form.isChanged)
    }

    /// The ends are trimmed. The lines between are the owner's.
    @Test func itSavesTheWordsAndTheSwitchInOneSave() throws {
        let habit = try makeHabit()
        var form = WhyForm(habit: habit)
        form.values.text = "\n So I'm not stiff.\n\nAnd for the trip in May. \n"
        #expect(habit.why == nil)

        let saves = try store.saveCount { try form.save(context: store.context) }

        #expect(saves == 1)
        #expect(habit.why == "So I'm not stiff.\n\nAnd for the trip in May.")
        #expect(!habit.showsWhyInReminders)

        var again = WhyForm(habit: habit)
        #expect(again.title == "Edit Why" && !again.isNew && !again.isChanged)
        again.values.showsInReminders = true
        #expect(again.isChanged)
        try again.save(context: store.context)
        #expect(habit.showsWhyInReminders && habit.why == "So I'm not stiff.\n\nAnd for the trip in May.")
    }

    /// The note is what tells its owner who else could read it.
    @Test func theNoteSaysWhoCanSeeIt() throws {
        var form = WhyForm(habit: try makeHabit(why: "So I'm not stiff."))
        for previews in [UNShowPreviewsSetting.always, .whenAuthenticated, .never] {
            #expect(form.note(previews: previews) == "Only the habit's page shows it.")
        }
        form.values.showsInReminders = true
        #expect(
            form.note(previews: .whenAuthenticated)
                == "The habit's reminders say it, but not while your iPhone is locked.")
        #expect(
            form.note(previews: .always)
                == "Your iPhone shows what notifications say while it's locked, so the habit's reminders leave this out."
        )
        #expect(
            form.note(previews: .never)
                == "Your iPhone never shows what notifications say, so it won't show in the habit's reminders.")
    }

    @Test func onlyASettingThatHidesTheWordsCountsAsHidden() throws {
        #expect(!WhyForm.isHiddenWhileLocked(.always))
        #expect(WhyForm.isHiddenWhileLocked(.whenAuthenticated))
        #expect(WhyForm.isHiddenWhileLocked(.never))
        #expect(!WhyForm.isHiddenWhileLocked(try #require(UNShowPreviewsSetting(rawValue: 99))))
    }

    /// The next one written starts private, whatever this one was. Undo brings both back.
    @Test func removingOneTurnsItsSwitchOffAndUndoBringsBothBack() throws {
        let habit = try makeHabit(why: "So I'm not stiff.", showsInReminders: true)

        var removed: Habit.RemovedWhy?
        let saves = try store.saveCount { removed = try habit.removeWhy(context: store.context) }

        #expect(saves == 1)
        #expect(habit.why == nil && !habit.showsWhyInReminders)
        #expect(WhyForm(habit: habit).values == .init(text: "", showsInReminders: false))

        try habit.restoreWhy(try #require(removed), context: store.context)
        #expect(habit.why == "So I'm not stiff." && habit.showsWhyInReminders)
    }

    @Test func undoDoesNothingOnceTheHabitIsGone() throws {
        let habit = try makeHabit(why: "So I'm not stiff.")
        let removed = try habit.removeWhy(context: store.context)
        try Habit.delete(habit, context: store.context)
        try habit.restoreWhy(removed, context: store.context)
        #expect(try Habit.getAll(context: store.context).isEmpty)
    }

    /// A why isn't part of a target, and neither is the form that changes one.
    @Test func aWhyIsApartFromTheTargetAndItsForm() throws {
        let habit = try makeHabit()
        let records = try TargetRecord.all(of: habit, context: store.context).count
        var form = WhyForm(habit: habit)
        form.values = .init(text: "So I'm not stiff.", showsInReminders: true)
        try form.save(context: store.context)
        #expect(try TargetRecord.all(of: habit, context: store.context).count == records)

        var habitForm = HabitForm(habit: habit)
        habitForm.values.name = "Stretch"
        _ = try habitForm.save(on: Day(2026, 3, 10), context: store.context)
        #expect(habit.name == "Stretch" && habit.why == "So I'm not stiff." && habit.showsWhyInReminders)
    }
}
