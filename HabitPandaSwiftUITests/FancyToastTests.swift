import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// What each toast says, and its color and mark, as `docs/THEME-GUIDELINES.md` lists them under Toasts.
struct FancyToastTests {
    let calendar = Calendar.newYork
    let today = Calendar.newYork.day(2026, 3, 10)

    func recorded(
        _ type: CheckInType, _ value: String? = nil, counts: Bool = true, on day: Date? = nil
    ) -> FancyToast {
        .recorded(
            type, value: value, counts: counts, habit: "Meditate", on: day ?? today, today: today, calendar: calendar
        ) {}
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
        #expect(mood.mark == .mood(.bad, counts: true))
        #expect(mood.title == "Bad")
    }

    /// A mood too low to count is the gray face the grid gives it, in the same color as any other.
    @Test func aMoodTooLowToCountIsGray() {
        let mood = recorded(.sentimentEmoji, "😢", counts: false)
        #expect(mood.tone == .done)
        #expect(mood.mark == .mood(.awful, counts: false))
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

    /// Undo closes the toast and takes the check-in back in one step for whatever draws them. The toast once closed in
    /// an animation, which SwiftUI drew as the check-in went, before it had gone, and a row of the grid drawn then stayed
    /// done.
    @Test func undoIsDrawnOnce() async throws {
        let store = TestStore()
        let habit = store.makeHabit()
        try store.save()
        let grid = HabitGridModel(calendar: calendar, refreshReminders: {})
        let days = GridDay.days(from: calendar.day(2026, 3, 1), through: today, calendar: calendar)
        grid.load(habits: [habit], days: days, context: store.context)
        grid.tap(habit, on: try #require(days.last), context: store.context)
        let undo = try #require(grid.toast?.undo)

        let log = DrawingLog()
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: GridReaders(grid: grid, log: log))
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(200))
        #expect(log.drawn.last == .init(hasToast: true, leftToday: 0))

        log.drawn = []
        Binding {
            grid.toast
        } set: {
            grid.toast = $0
        }.close(undoing: undo)
        try await Task.sleep(for: .milliseconds(200))
        #expect(!log.drawn.isEmpty)
        #expect(log.drawn.allSatisfy { $0 == .init(hasToast: false, leftToday: 1) }, "\(log.drawn)")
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

/// What was drawn, each time.
private final class DrawingLog {
    struct Drawing: Equatable {
        var hasToast: Bool
        var leftToday: Int
    }

    var drawn: [Drawing] = []
}

/// Two views that read the grid's model, as its rows and the title over them do.
private struct GridReaders: View {
    let grid: HabitGridModel
    let log: DrawingLog

    var body: some View {
        VStack {
            Row(grid: grid, log: log)
            Title(grid: grid)
        }
    }

    private struct Row: View {
        let grid: HabitGridModel
        let log: DrawingLog

        var body: some View {
            let _ = log.drawn.append(.init(hasToast: grid.toast != nil, leftToday: grid.report.leftToday))
            Color.clear
        }
    }

    private struct Title: View {
        let grid: HabitGridModel

        var body: some View {
            Text("\(grid.report.leftToday) left today")
        }
    }
}
