import CoreText
import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// Titles and large numbers are drawn in the bundled typeface. One that isn't registered, or has no such weight, is
/// drawn as the iPhone's own without a word, so what's drawn is measured here.
@Suite struct ThemeTypeTests {
    /// Each title is drawn in Rubik at medium weight, at the size its text style has at the default text size, less 2
    /// percent, with nothing rounded off, and tightened by a hundredth: all four are in how wide a long line is.
    @Test(arguments: [
        (TitleStyle.bar, 16.66), (.sheet, 19.6), (.message, 21.56), (.page, 27.44), (.count, 27.44), (.entry, 33.32),
    ])
    func everyTitleIsDrawnAsTheThemeHasIt(style: TitleStyle, points: CGFloat) throws {
        let drawn = width(Text(Self.words).titleStyle(style))
        let expected = try rubikWidth(points: points)
        #expect(abs(drawn - expected) < 0.5)
        // A tenth of a point would show.
        #expect(try rubikWidth(points: points + 0.1) - expected > 1)
    }

    /// It grows with the text size as its text style does, its tracking with it, on a view and in a longer line.
    @Test(arguments: [DynamicTypeSize.xSmall, .xxxLarge, .accessibility5])
    func everyTitleGrowsWithTheTextSize(size: DynamicTypeSize) throws {
        let styles: [(TitleStyle, UIFont.TextStyle)] = [
            (.bar, .body), (.sheet, .title3), (.message, .title2), (.page, .title1), (.count, .title1),
            (.entry, .largeTitle),
        ]
        #expect(styles.map(\.0).count == TitleStyle.allCases.count)
        for (style, textStyle) in styles {
            let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
            let scale = UIFontMetrics(forTextStyle: textStyle).scaledValue(for: 100, compatibleWith: traits) / 100
            #expect((scale > 1) == (size > .large))
            let expected = try rubikWidth(points: style.size * scale)
            #expect(abs(width(Text(Self.words).titleStyle(style), at: size) - expected) < 0.5, "\(style)")
            #expect(abs(width(TitleInALine(style: style), at: size) - expected) < 0.5, "\(style)")
        }
    }

    @Test func boldTextMakesATitleHeavier() throws {
        for title in [AnyView(Text(Self.words).titleStyle(.page)), AnyView(TitleInALine(style: .page))] {
            let bold = width(title.environment(\.legibilityWeight, .bold))
            #expect(abs(bold - (try rubikWidth(points: TitleStyle.page.size, weight: 700))) < 0.5)
        }
    }

    /// Counts that change don't move what's beside them.
    @Test func digitsAreOneWidth() {
        #expect(width(Text("1111").titleStyle(.count)) == width(Text("8888").titleStyle(.count)))
    }

    /// The width the app gives a line, inside the root's rounded design, which would put the iPhone's typeface in the
    /// place of one that doesn't take it off.
    private func width(_ view: some View, at size: DynamicTypeSize = .large) -> CGFloat {
        let line = view.lineLimit(1).dynamicTypeSize(size).fontDesign(.rounded)
        return UIHostingController(rootView: line).sizeThatFits(in: UIView.layoutFittingExpandedSize).width
    }

    private static let words = String(repeating: "Deep work block of the day ", count: 8) + "again"

    /// The words as the start of a longer line, though nothing follows them.
    private struct TitleInALine: View {
        private let type: TitleType

        init(style: TitleStyle) { type = TitleType(style) }

        var body: some View { Text("\(Text(ThemeTypeTests.words).titleStyle(type))") }
    }

    /// The width CoreText gives the words in the bundled typeface at a weight, 500 being medium, and a size, tightened by a
    /// hundredth of the size.
    private func rubikWidth(points: CGFloat, weight: Int = 500) throws -> CGFloat {
        let weightAxis = 0x7767_6874  // "wght"
        let descriptor = CTFontDescriptorCreateWithAttributes(
            [kCTFontFamilyNameAttribute: "Rubik", kCTFontVariationAttribute: [weightAxis: weight]] as CFDictionary)
        let font = CTFontCreateWithFontDescriptor(descriptor, points, nil)
        try #require(CTFontCopyFamilyName(font) as String == "Rubik")
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: Self.words, attributes: [.font: font, .tracking: points * -0.01]))
        return CTLineGetTypographicBounds(line, nil, nil, nil)
    }

    /// The typeface's license asks that every copy of it comes with its copyright notice and the license itself.
    @Test func theLicenseShipsWithTheTypeface() throws {
        #expect(Bundle.main.url(forResource: "Rubik", withExtension: "ttf") != nil)
        let license = try String(
            contentsOf: #require(Bundle.main.url(forResource: "OFL", withExtension: "txt")), encoding: .utf8)
        #expect(license.contains("Copyright 2015 The Rubik Project Authors"))
        #expect(license.contains("SIL OPEN FONT LICENSE Version 1.1"))
    }
}
