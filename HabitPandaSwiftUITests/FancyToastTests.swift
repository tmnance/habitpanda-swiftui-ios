import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What each toast says, and its color and mark, as `docs/THEME-GUIDELINES.md` lists them under Toasts.
struct FancyToastTests {
    let calendar = Calendar.newYork
    let today = Calendar.newYork.day(2026, 3, 10)

    func recorded(_ type: CheckInType, _ value: String? = nil, on day: Date? = nil) -> FancyToast {
        .recorded(type, value: value, habit: "Meditate", on: day ?? today, today: today, calendar: calendar) {}
    }

    @Test func aCheckInGradeOrMoodIsInTheDoneColorWithItsMark() {
        for toast in [recorded(.success), recorded(.successOrFailure, "✅")] {
            #expect(toast.tone == .done)
            #expect(toast.mark == .check)
            #expect(toast.title == "Checked In")
        }
        let grade = recorded(.letterGrade, "B")
        #expect(grade.tone == .done)
        #expect(grade.mark == .value("B"))
        #expect(grade.title == "B")
        let mood = recorded(.sentimentEmoji, "😟")
        #expect(mood.tone == .done)
        #expect(mood.mark == .value("😟"))
        #expect(mood.title == "Bad")
    }

    /// A miss is neutral, so it doesn't scold, and so is a removal.
    @Test func aMissOrARemovalIsNeutralWithTheCross() {
        let miss = recorded(.successOrFailure, "❌")
        #expect(miss.tone == .missed)
        #expect(miss.mark == .cross)
        #expect(miss.title == "Missed")
        let removed = FancyToast.removed(habit: "Meditate", on: today, today: today, calendar: calendar) {}
        #expect(removed.tone == .missed)
        #expect(removed.mark == .cross)
        #expect(removed.title == "Removed")
    }

    @Test func aDayOffHasItsOwnColorAndTheZs() {
        let dayOff = recorded(.dayOff)
        #expect(dayOff.tone == .dayOff)
        #expect(dayOff.mark == .dayOff)
        #expect(dayOff.title == "Day Off")
    }

    /// Every check-in, day off, miss, and removal offers Undo, and stays long enough to reach it.
    @Test func whatCanBeUndoneOffersUndo() {
        let toasts = [
            recorded(.success), recorded(.letterGrade, "A"), recorded(.successOrFailure, "❌"), recorded(.dayOff),
            .removed(habit: "Meditate", on: today, today: today, calendar: calendar) {},
        ]
        for toast in toasts {
            #expect(toast.undo != nil)
            #expect(toast.duration == 4.5)
        }
    }

    struct Failure: Error {}

    /// An error says what happened and that nothing was changed, and stays until it's closed.
    @Test func anErrorStaysAndSaysNothingChanged() {
        for toast in [FancyToast.couldNotSave(Failure()), .couldNotLoad(Failure())] {
            #expect(toast.tone == .error)
            #expect(toast.mark == .warning)
            #expect(toast.duration == 0)
            #expect(toast.undo == nil)
            #expect(toast.message.contains("Nothing was changed."))
        }
        #expect(FancyToast.couldNotSave(Failure()).title == "Couldn't Save")
        #expect(FancyToast.couldNotLoad(Failure()).title == "Couldn't Load")
    }

    /// Each is a new toast, so the same error twice shows twice.
    @Test func theSameErrorTwiceIsTwoToasts() {
        #expect(FancyToast.couldNotSave(Failure()) != FancyToast.couldNotSave(Failure()))
    }

    @Test func theDayIsSaidAsInASentence() {
        func said(_ day: Date) -> String {
            FancyToast.habitAndDay("Meditate", day, today: today, calendar: calendar)
        }
        #expect(said(today) == "Meditate, today")
        // A check-in's time of day doesn't matter.
        #expect(said(today.addingTimeInterval(23 * 3600)) == "Meditate, today")
        #expect(said(calendar.day(2026, 3, 9)) == "Meditate, yesterday")
        // 2026-03-08 is 23 hours long in New York.
        #expect(said(calendar.day(2026, 3, 8)) == "Meditate, Mar 8")
        #expect(said(calendar.day(2025, 12, 12)) == "Meditate, Dec 12, 2025")
    }
}
