import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The top of a day's options at the largest text size, where a name beside the picture and Close was so narrow that its
/// words were broken.
@Suite struct DaySheetHeaderTests {
    let store = TestStore()

    /// On the narrowest and the widest iPhone, a long word takes one line, as a short one does.
    @Test(arguments: [375, 402, 440])
    func aLongWordIsNotBroken(width: CGFloat) throws {
        let habit = store.makeHabit()
        habit.picture = "🧘"
        let day = try #require(
            GridDay.days(
                from: Calendar.newYork.day(2026, 3, 9), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork
            ).first)
        #expect(day.shortTitle == "Yesterday, Mon, Mar 9")
        func height(_ name: String) -> CGFloat {
            habit.name = name
            let header = DaySheetHeader(habit: habit, day: day) {}
                .fontDesign(.rounded)
                .environment(\.dynamicTypeSize, .accessibility5)
            let host = UIHostingController(rootView: header)
            return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
        }
        #expect(height("Meditate") == height("Run"))
        #expect(height("Meditate twice a day") > height("Run"))
    }
}
