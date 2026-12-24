import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The count over the Last 7 Days chart, and what's beside it: the week before never has its number on one line and its
/// words on the next.
@Suite struct ChartHeadlineTests {
    let steps = HabitTarget(
        whatCounts: WhatCounts(number: .init(amount: 60_000, rule: .weeklyTotal, unit: "steps")), timesAWeek: 7)
    let grade = HabitTarget(whatCounts: WhatCounts(type: .letterGrade, lowest: "B"), timesAWeek: 5)

    /// The card is 338 wide inside on a phone 402 wide, where a line of both is too long.
    @Test func whatDoesNotFitBesideTheCountGoesUnderItWhole() {
        let headline = ChartHeadline(progress: 8_000, target: steps, weekBefore: 0)
        let oneLine = size(headline, in: 2_000)
        let count = size(Text("8,000 of 60,000 steps").titleStyle(.count), in: 2_000)
        let words = size(Text("0 steps the week before").font(.subheadline).monospacedDigit(), in: 2_000)
        #expect(oneLine.width > 338)
        let wrapped = size(headline, in: 338)
        // As wide as the wider of the two, so neither has a word of the other on its line.
        #expect(abs(wrapped.width - max(count.width, words.width)) < 1)
        #expect(abs(wrapped.height - (count.height + 2 + words.height)) < 1)
    }

    @Test func whatFitsStaysBesideTheCount() {
        let headline = ChartHeadline(progress: 4, target: grade, weekBefore: 4)
        #expect(size(headline, in: 338) == size(headline, in: 2_000))
        // A habit never checked in has no week before, and one whose every check-in counts has nothing to say then.
        let plain = HabitTarget(whatCounts: WhatCounts(type: .success), timesAWeek: 5)
        #expect(
            size(ChartHeadline(progress: 0, target: plain, weekBefore: nil), in: 338)
                == size(Text("0 of 5").titleStyle(.count), in: 338))
    }

    private func size(_ view: some View, in width: CGFloat) -> CGSize {
        let host = UIHostingController(rootView: view.dynamicTypeSize(.large).fontDesign(.rounded))
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}
