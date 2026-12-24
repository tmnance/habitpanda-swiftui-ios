import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The words that sit right on the sky, against what is drawn behind them: every point of where they are, in each of
/// the six skies, on the narrowest iPhone, the one the sky was drawn on, the largest that doesn't fold, and the one
/// that folds, closed and open. Text needs 4.5 to 1 (`docs/UX.md`). Current Focus's are in `FocusContrastTests`.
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
        /// How far below the top bar the horizon is, for words that put it lower than it was drawn.
        var horizon: CGFloat?
        /// For words at the top of a habit's page that go on until they have to stop: the room they leave at the end.
        var room: HabitRoom?

        enum HabitRoom {
            case besideName(hasTimesOfDay: Bool, isAccessibilitySize: Bool)
            case besideTimesOfDay(isAccessibilitySize: Bool)
            /// In the top bar, which has Edit at its end.
            case besideEdit

            func width(on width: Int) -> CGFloat {
                switch self {
                case .besideName(let hasTimesOfDay, let isAccessibilitySize):
                    HabitHeaderRoom(
                        width: CGFloat(width), hasTimesOfDay: hasTimesOfDay, isAccessibilitySize: isAccessibilitySize
                    ).besideName
                case .besideTimesOfDay(let isAccessibilitySize):
                    HabitHeaderRoom(
                        width: CGFloat(width), hasTimesOfDay: true, isAccessibilitySize: isAccessibilitySize
                    ).besideTimesOfDay
                case .besideEdit: 80
                }
            }
        }
        /// The phones it's there on, by how wide they are.
        var phones = 0...Int.max

        /// The same place on a phone of another size.
        func place(width: Int, height: Int) -> (x: Range<Int>, y: Range<Int>) {
            if let room {
                return (x.lowerBound..<width - Int(room.width(on: width)), y)
            }
            let wider = width - 402
            let across = side == .leading ? 0 : side == .trailing ? wider : wider / 2
            let down = isOverTheFoot ? height - 874 : 0
            return (x.lowerBound + across..<x.upperBound + across, y.lowerBound + down..<y.upperBound + down)
        }
    }

    static let words =
        [
            // As the iPhone lays out the top bar, measured at 402 wide: in the middle at the default text size, and after the
            // moon at the largest. A wider phone has room for them in the middle then too. The line under the name is as wide
            // as "All done today".
            Words(name: "The app's name", screen: .allHabits, color: .text, side: .center, x: 141..<235, y: 65..<87),
            Words(
                name: "What's left today", screen: .allHabits, color: .skySmallText, side: .center, x: 158..<244,
                y: 87..<103),
            Words(
                name: "The app's name, larger", screen: .allHabits, color: .text, side: .leading, x: 98..<209,
                y: 62..<86,
                phones: 0...402),
            Words(
                name: "What's left today, larger", screen: .allHabits, color: .skySmallText, side: .leading,
                x: 98..<206,
                y: 85..<106, phones: 0...402),
            Words(
                name: "The app's name, larger", screen: .allHabits, color: .text, side: .center, x: 146..<256,
                y: 62..<86,
                phones: 403...Int.max),
            Words(
                name: "What's left today, larger", screen: .allHabits, color: .skySmallText, side: .center,
                x: 161..<268,
                y: 85..<106, phones: 403...Int.max),
            // In the middle of the bar, and as wide as it has room for.
            Words(
                name: "A habit's name in the top bar, once its own has scrolled away", screen: .habit, color: .text,
                side: .leading, x: 76..<322, y: 73..<96, room: .besideEdit),
            Words(
                name: "A habit's name", screen: .habit, color: .text, side: .leading, x: 73..<322, y: 121..<154,
                room: .besideName(hasTimesOfDay: true, isAccessibilitySize: false)),
            Words(
                name: "A habit's times of day", screen: .habit, color: .skySmallText, side: .leading, x: 73..<288,
                y: 157..<175, room: .besideTimesOfDay(isAccessibilitySize: false)),
            Words(
                name: "The name of a habit with no picture or times of day", screen: .habit, color: .text,
                side: .leading,
                x: 20..<288, y: 131..<165, room: .besideName(hasTimesOfDay: false, isAccessibilitySize: false)),
            Words(
                name: "A name on two lines", screen: .habit, color: .text, side: .leading, x: 73..<322, y: 120..<186,
                horizon: 100, room: .besideName(hasTimesOfDay: true, isAccessibilitySize: false)),
            Words(
                name: "The times of day under two lines", screen: .habit, color: .skySmallText, side: .leading,
                x: 73..<288, y: 188..<207, horizon: 100, room: .besideTimesOfDay(isAccessibilitySize: false)),
            // The name is over the sun or moon there, not beside it.
            Words(
                name: "A name at an accessibility size", screen: .habit, color: .text, side: .leading, x: 20..<382,
                y: 160..<299, horizon: 240, room: .besideName(hasTimesOfDay: true, isAccessibilitySize: true)),
        ]
        // Under the name, at the largest text size: one of these lines to a time of day, down to the horizon.
        + [243, 301, 360].map { y in
            Words(
                name: "A time of day at the largest text size", screen: .habit, color: .skySmallText, side: .leading,
                x: 20..<322, y: y..<y + 58, horizon: 313, room: .besideTimesOfDay(isAccessibilitySize: true))
        }

    @Test(arguments: SkyHour.allCases, [ColorScheme.light, .dark])
    func wordsOnTheSkyMeetTheFloor(hour: SkyHour, scheme: ColorScheme) throws {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        for (width, height) in [(375, 812), (402, 874), (440, 956), (466, 678), (669, 951)] {
            for screen in [SkyScreen.allHabits, .habit] {
                let onScreen = Self.words.filter { $0.screen == screen }
                for horizon in Set(onScreen.map { $0.horizon ?? screen.horizon }) {
                    let sky = try Self.luminances(
                        of: hour, on: screen, horizon: horizon, in: scheme, width: width, height: height)
                    for words in onScreen
                    where (words.horizon ?? screen.horizon) == horizon && words.phones.contains(width) {
                        let color = ThemeContrastTests.luminance(words.color.resolve(in: environment))
                        let place = words.place(width: width, height: height)
                        let ratio = Self.contrast(of: color, on: sky, x: place.x, y: place.y, width: width)
                        #expect(
                            ratio >= 4.5,
                            "\(words.name), \(hour), \(scheme), \(width) wide: \(ratio.formatted(.number.precision(.fractionLength(2)))) to 1"
                        )
                    }
                }
            }
        }
    }

    /// A heading between a habit page's cards is anywhere from the top bar to the foot, as the page scrolls over the
    /// sky and the land.
    @Test(arguments: SkyHour.allCases, [ColorScheme.light, .dark])
    func aHeadingMeetsTheFloorWhereverItScrolls(hour: SkyHour, scheme: ColorScheme) throws {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let color = ThemeContrastTests.luminance(Color.text.resolve(in: environment))
        for (width, height) in [(375, 812), (402, 874), (440, 956), (466, 678), (669, 951)] {
            let sky = try Self.luminances(
                of: hour, on: .habit, horizon: SkyScreen.habit.horizon, in: scheme, width: width, height: height)
            for top in stride(from: 116, through: height - 21, by: 7) {
                // The longest, Last 7 Days.
                let ratio = Self.contrast(of: color, on: sky, x: 32..<123, y: top..<top + 21, width: width)
                #expect(
                    ratio >= 4.5,
                    "\(top) down, \(hour), \(scheme), \(width) wide: \(ratio.formatted(.number.precision(.fractionLength(2)))) to 1"
                )
            }
        }
    }

    /// All Check-Ins has its title and the habit under it in the top bar, words in the middle with no check-ins, and
    /// each month's heading, with its count, anywhere from the top bar to the foot as the list scrolls.
    static func onAllCheckIns(width: Int, height: Int) -> [(name: String, color: Color, x: Range<Int>, y: Range<Int>)] {
        // Between the top bar's buttons, as far as a long name goes.
        let bar = 76..<width - 114
        // Between the top bar and the tab bar.
        let middle = (116 + height - 83) / 2
        let line = width / 2 - 147..<width / 2 + 147
        // To the sun or moon, where a heading stops.
        let heading = 32..<width - Int(HabitHeaderRoom.besideSun(width: CGFloat(width)))
        return [
            ("The title", .text, bar, 66..<87),
            ("The habit under it", .skySmallText, bar, 86..<102),
            ("No Check-Ins Yet", .text, line, middle - 27..<middle - 1),
            ("The line under it", .skySmallText, line, middle + 6..<middle + 27),
        ]
            + stride(from: 116, through: height - 21, by: 7).map { top in
                ("A month \(top) down", .text, heading, top..<top + 21)
            }
    }

    @Test(arguments: SkyHour.allCases, [ColorScheme.light, .dark])
    func theWordsOnAllCheckInsMeetTheFloorWhereverTheyScroll(hour: SkyHour, scheme: ColorScheme) throws {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        for (width, height) in [(375, 812), (402, 874), (440, 956), (466, 678), (669, 951)] {
            let sky = try Self.luminances(
                of: hour, on: .checkIns, horizon: SkyScreen.checkIns.horizon, in: scheme, width: width, height: height)
            for words in Self.onAllCheckIns(width: width, height: height) {
                let color = ThemeContrastTests.luminance(words.color.resolve(in: environment))
                let ratio = Self.contrast(of: color, on: sky, x: words.x, y: words.y, width: width)
                #expect(
                    ratio >= 4.5,
                    "\(words.name), \(hour), \(scheme), \(width) wide: \(ratio.formatted(.number.precision(.fractionLength(2)))) to 1"
                )
            }
        }
    }

    /// The least contrast of a color with what's behind it in a place on the sky.
    private static func contrast(of color: Double, on sky: [Double], x: Range<Int>, y: Range<Int>, width: Int) -> Double
    {
        let ratios = y.flatMap { y in
            x.map { x in
                let behind = sky[y * width + x]
                return (max(color, behind) + 0.05) / (min(color, behind) + 0.05)
            }
        }.sorted()
        // The tip of a fir or a tree's edge may be behind a letter: a speck of what they cover.
        return ratios[ratios.count / 100]
    }

    /// How bright each point of a sky is, row by row.
    static func luminances(
        of hour: SkyHour, on screen: SkyScreen, horizon: CGFloat? = nil, isOpen: Bool = false, in scheme: ColorScheme,
        width: Int, height: Int
    ) throws -> [Double] {
        let renderer = ImageRenderer(
            content: SkyDrawing(
                hour: hour, screen: screen, horizon: SkyScreen.drawnBarBottom + (horizon ?? screen.horizon),
                barBottom: SkyScreen.drawnBarBottom, isOpen: isOpen
            )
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
