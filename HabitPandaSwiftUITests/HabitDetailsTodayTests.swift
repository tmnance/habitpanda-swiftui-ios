import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// Today's card on a habit's page, laid out by SwiftUI and measured, and how its two buttons share their row.
@Suite struct HabitDetailsTodayTests {
    let store = TestStore()
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 3, 4), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork)
    let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})

    var today: GridDay { days[6] }

    /// The card's height, with the owner's screen's width for what's in it.
    func height(of habit: Habit, at size: DynamicTypeSize) -> CGFloat {
        let card = HabitDetailsToday(
            habit: habit, row: grid.report.row(for: habit), today: today, effect: nil,
            celebration: grid.celebration(of: habit), grid: grid
        )
        .fontDesign(.rounded)
        .dynamicTypeSize(size)
        .modelContext(store.context)
        return UIHostingController(rootView: card)
            .sizeThatFits(in: CGSize(width: 338, height: CGFloat.greatestFiniteMagnitude)).height
    }

    /// "Remove Check-In" is longer than "Check In", and once took two lines beside "Day Options", so the card grew under
    /// the finger that had just tapped and the two buttons weren't one height.
    @Test(arguments: [DynamicTypeSize.xSmall, .large, .xLarge]) func aCheckInLeavesTodaysCardItsHeight(
        size: DynamicTypeSize
    ) throws {
        let habit = store.makeHabit()
        habit.frequencyPerWeek = 7
        store.makeCheckIn(for: habit, on: days[5].date, type: .success, value: nil)
        try store.save()
        grid.load(habits: [habit], days: days, context: store.context)
        let before = height(of: habit, at: size)
        grid.tap(habit, on: today, context: store.context)
        #expect(grid.celebration(of: habit) != nil)
        #expect(height(of: habit, at: size) == before)
    }

    /// A pair of buttons with words as wide as these is as high as one button in a row, or as two of them.
    func pairHeight(_ words: [String], isStacked: Bool, at size: DynamicTypeSize) -> CGFloat {
        let pair = ButtonPair(isStacked: isStacked) {
            ForEach(words, id: \.self) { word in
                Button {
                } label: {
                    Text(word).frame(maxWidth: .infinity)
                }
                .buttonStyle(.second)
            }
        }
        .fontDesign(.rounded)
        .dynamicTypeSize(size)
        return UIHostingController(rootView: pair)
            .sizeThatFits(in: CGSize(width: 338, height: CGFloat.greatestFiniteMagnitude)).height
    }

    /// At every standard text size the words stay on one line: side by side, or one button under the other where they
    /// don't fit. At the accessibility sizes one is always under the other.
    @Test(arguments: DynamicTypeSize.allCases) func theWordsStayOnOneLine(size: DynamicTypeSize) {
        let button = Theme.buttonHeight(size)
        let stacked = 2 * button + ButtonPair.spacing
        let pair = pairHeight(["Remove Check-In", "Day Options"], isStacked: size.isAccessibilitySize, at: size)
        if size.isAccessibilitySize {
            #expect(pair >= stacked)
        } else {
            #expect(abs(pair - button) < 1 || abs(pair - stacked) < 1, "\(pair) with \(button) a button")
        }
        if size <= .large {
            #expect(abs(pair - button) < 1, "side by side at the default size")
        }
    }

    /// Half the row each, while both fit in half. Then what each needs, and the same more. Then no row.
    @Test func howTwoButtonsShareARow() throws {
        let halves = try #require(ButtonPair.widths(in: 210, needing: (100, 60)))
        #expect(halves == (100, 100))
        let shared = try #require(ButtonPair.widths(in: 210, needing: (130, 60)))
        #expect(shared == (135, 65))
        let full = try #require(ButtonPair.widths(in: 210, needing: (130, 70)))
        #expect(full == (130, 70))
        #expect(ButtonPair.widths(in: 210, needing: (130, 71)) == nil)
    }
}
