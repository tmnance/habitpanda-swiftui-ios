import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The days on a form, at the default text size.
@Suite struct DaysOfWeekPickerTests {
    /// The seven circles go from where a row's words start to where they end, as the chips over them start, in a card on
    /// a phone 402 wide and one 390 wide.
    @Test(arguments: [402, 390])
    func theDaysLineUpWithTheRowsWords(phone: CGFloat) throws {
        let card = phone - 32
        let days = Set(DayOfWeek.Day.allCases)
        let picture = try Picture(
            of: DaysOfWeekPicker(days: .constant(days)).background(.card).fontDesign(.rounded), width: card)
        // Across the middle of the circles, which are the last 44 points over the room under them.
        let y = picture.height - (12 + 22) * picture.scale
        let filled = (0..<picture.width).filter { picture.shows(.mainButton, x: $0, y: y) }
        let first = CGFloat(try #require(filled.first)) / CGFloat(picture.scale)
        let last = CGFloat(try #require(filled.last) + 1) / CGFloat(picture.scale)
        #expect(abs(first - FormRowMetrics.inset) < 1)
        #expect(abs(last - (card - FormRowMetrics.inset)) < 1)
        // One line of seven, under the line of chips.
        #expect(picture.height < 130 * picture.scale)
    }
}
