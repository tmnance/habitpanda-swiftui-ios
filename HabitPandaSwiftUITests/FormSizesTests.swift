import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The sizes the theme guidelines draw for a button and a form's row, at the default, the largest standard, and the
/// largest accessibility text size.
@Suite struct FormSizesTests {
    @Test(arguments: [(DynamicTypeSize.large, 50, 52), (.xxxLarge, 60, 64), (.accessibility5, 88, 88)])
    func aButtonAndARowAreAsHighAsDrawn(size: DynamicTypeSize, button: CGFloat, row: CGFloat) {
        #expect(Theme.buttonHeight(size) == button)
        #expect(FormRowMetrics(size).height == row)
    }

    @Test func theyGrowWithTheTextAndStayLargeEnoughToTouch() {
        let sizes = DynamicTypeSize.allCases
        for (smaller, larger) in zip(sizes, sizes.dropFirst()) {
            #expect(Theme.buttonHeight(smaller) <= Theme.buttonHeight(larger))
            #expect(FormRowMetrics(smaller).height <= FormRowMetrics(larger).height)
        }
        #expect(Theme.buttonHeight(.xSmall) >= 44)
        #expect(FormRowMetrics(.xSmall).height >= 44)
    }

    /// One line of the name, with the field's room over and under it, is as high as the row is drawn, so the picture's
    /// place, which has the row's height, is beside the middle of that line. Measured, not worked out again.
    @Test(arguments: [(DynamicTypeSize.large, 52), (.xxxLarge, 64), (.accessibility5, 88)])
    func oneLineOfAFieldFillsItsRow(size: DynamicTypeSize, row: CGFloat) {
        #expect(abs(oneLine(at: size) - row) < 0.5)
    }

    @Test(arguments: DynamicTypeSize.allCases)
    func oneLineOfAFieldFillsItsRowBetweenTheDrawnSizesToo(size: DynamicTypeSize) {
        #expect(abs(oneLine(at: size) - FormRowMetrics(size).height) < 0.5)
    }

    private func oneLine(at size: DynamicTypeSize) -> CGFloat {
        let field = TextField("Name", text: .constant("Meditate"), axis: .vertical)
            .padding(.vertical, FormRowMetrics(size).room)
            .fontDesign(.rounded)
            .environment(\.dynamicTypeSize, size)
        return UIHostingController(rootView: field).sizeThatFits(in: CGSize(width: 1000, height: 1000)).height
    }

    /// The line under the name's field keeps one height whatever it says and offers, so nothing below it moves as a picture comes or
    /// goes. The widths are the line's on the narrowest and the widest iPhone, at every text size.
    @Test(arguments: DynamicTypeSize.allCases, [375, 440])
    func theLineUnderTheNameKeepsItsHeight(size: DynamicTypeSize, screen: CGFloat) {
        let shown = PictureField.Note.allCases.flatMap { note in
            (note.canOffer ? [nil, .first, .again] : [PictureField.Offer?.none]).map { (note, $0) }
        }
        let heights = shown.map { note, offer in
            let line = PictureNote(note: note, offer: offer) {}.fontDesign(.rounded).environment(
                \.dynamicTypeSize, size)
            let room = CGSize(width: screen - 32, height: .greatestFiniteMagnitude)
            return UIHostingController(rootView: line).sizeThatFits(in: room).height
        }
        #expect(Set(heights).count == 1, "\(heights)")
        #expect(heights[0] > 7)
    }
}
