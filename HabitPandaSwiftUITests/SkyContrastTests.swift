import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The words that sit right on the sky, against what is drawn behind them: every point of where they are, in each of
/// the six skies, on the narrowest iPhone, the one the sky was drawn on, the largest that doesn't fold, and the one
/// that folds, closed and open. Text needs 4.5 to 1 (`docs/UX.md`).
@Suite struct SkyContrastTests {
    /// Where a screen has words on the sky, on a phone 402 by 874, with room around them for longer ones.
    struct Words {
        let name: String
        let screen: SkyScreen
        let color: Color
        /// The side of the phone they keep their distance from.
        let side: HorizontalAlignment
        let x: Range<Int>
        let y: Range<Int>
        var isOverTheFoot = false

        /// The same place on a phone of another size.
        func place(width: Int, height: Int) -> (x: Range<Int>, y: Range<Int>) {
            let wider = width - 402
            let across = side == .leading ? 0 : side == .trailing ? wider : wider / 2
            let down = isOverTheFoot ? height - 874 : 0
            return (x.lowerBound + across..<x.upperBound + across, y.lowerBound + down..<y.upperBound + down)
        }
    }

    static let words = [
        Words(name: "The app's name", screen: .allHabits, color: .text, side: .center, x: 130..<272, y: 62..<88),
        Words(
            name: "What's left today", screen: .allHabits, color: .skySmallText, side: .center, x: 151..<251,
            y: 86..<106),
        Words(
            name: "The time of day before", screen: .currentFocus, color: .skySmallText, side: .leading, x: 14..<110,
            y: 102..<122),
        Words(
            name: "The time of day after", screen: .currentFocus, color: .skySmallText, side: .trailing, x: 292..<388,
            y: 102..<122),
        Words(
            name: "The time of day it is", screen: .currentFocus, color: .text, side: .center, x: 101..<301,
            y: 106..<130),
        Words(
            name: "What's left in it", screen: .currentFocus, color: .skySmallText, side: .center, x: 151..<251,
            y: 128..<146),
        Words(
            name: "What's next", screen: .currentFocus, color: .skySmallText, side: .leading, x: 32..<262,
            y: 634..<676, isOverTheFoot: true),
        // The name and what's under it end before the sun, which is 71 from the side.
        Words(name: "A habit's name", screen: .habit, color: .text, side: .leading, x: 66..<322, y: 120..<154),
        Words(
            name: "A habit's time of day", screen: .habit, color: .skySmallText, side: .leading, x: 66..<290,
            y: 154..<175),
        Words(
            name: "A heading between cards", screen: .habit, color: .text, side: .leading, x: 32..<200, y: 588..<616),
    ]

    @Test(arguments: SkyHour.allCases, [ColorScheme.light, .dark])
    func wordsOnTheSkyMeetTheFloor(hour: SkyHour, scheme: ColorScheme) throws {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        for (width, height) in [(375, 812), (402, 874), (440, 956), (466, 678), (669, 951)] {
            for screen in [SkyScreen.allHabits, .currentFocus, .habit] {
                let sky = try Self.luminances(of: hour, on: screen, in: scheme, width: width, height: height)
                for words in Self.words where words.screen == screen {
                    let color = ThemeContrastTests.luminance(words.color.resolve(in: environment))
                    let place = words.place(width: width, height: height)
                    let ratios = place.y.flatMap { y in
                        place.x.map { x in
                            let behind = sky[y * width + x]
                            return (max(color, behind) + 0.05) / (min(color, behind) + 0.05)
                        }
                    }.sorted()
                    // A star, the tip of a fir, or a tree's edge may be behind a letter: a speck of what they cover.
                    let ratio = ratios[ratios.count / 100]
                    #expect(
                        ratio >= 4.5,
                        "\(words.name), \(hour), \(scheme), \(width) wide: \(ratio.formatted(.number.precision(.fractionLength(2)))) to 1"
                    )
                }
            }
        }
    }

    /// How bright each point of a sky is, row by row.
    private static func luminances(
        of hour: SkyHour, on screen: SkyScreen, in scheme: ColorScheme, width: Int, height: Int
    ) throws -> [Double] {
        let renderer = ImageRenderer(
            content: SkyDrawing(hour: hour, screen: screen, horizon: screen.drawnHorizon)
                .frame(width: CGFloat(width), height: CGFloat(height))
                .environment(\.colorScheme, scheme))
        renderer.scale = 1
        let picture = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let bitmap = try #require(
            CGContext(
                data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        let linear = (0...255).map { value in
            let value = Double(value) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return stride(from: 0, to: bytes.count, by: 4).map { pixel in
            0.2126 * linear[Int(bytes[pixel])] + 0.7152 * linear[Int(bytes[pixel + 1])]
                + 0.0722 * linear[Int(bytes[pixel + 2])]
        }
    }
}
