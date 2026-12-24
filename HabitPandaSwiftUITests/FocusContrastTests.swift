import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// What Current Focus puts right on the sky, where the screen puts it at the default text size, against what's drawn
/// behind it: each of the six skies, on the sizes of iPhone `SkyContrastTests` uses, whichever stop the walk is at. Words
/// need 4.5 to 1, and the line between the stops 3 to 1 (`docs/UX.md`).
@Suite struct FocusContrastTests {
    /// Something on the sky: where it is, from the left and the top of the screen, and the least contrast it needs.
    struct Drawn {
        let name: String
        let color: Color
        let floor: Double
        let x: ClosedRange<CGFloat>
        let y: ClosedRange<CGFloat>
        /// Whether all of what's behind it is held to the floor, with no speck let by.
        var isClear = false
    }

    /// The top bar ends here on the phone the sky was drawn on, and the stops start above that.
    static let barBottom = SkyScreen.drawnBarBottom

    /// The stops' names, the count under the large one, and the lines, with the walk at the first, the second, the third,
    /// or past the last.
    static func stops(width: CGFloat) -> [Drawn] {
        (0...3).flatMap { now in
            let layout = StopsLayout(
                standings: (0..<3).map { $0 < now ? .finished : $0 == now ? .here : .ahead }, scale: 1, isNamed: true)
            let places = layout.places(width: width)
            let top = barBottom - FocusTop.rise
            let names = (0..<3).flatMap { index in
                let y = top + layout.nameTop(index)
                return index == now
                    ? [
                        Drawn(
                            name: "The time of day it is", color: .text, floor: 4.5, x: places.rooms[index],
                            y: y...y + 22),
                        // "Now, none left" is 86 wide.
                        Drawn(
                            name: "What's left in it", color: .skySmallText, floor: 4.5,
                            x: places.middles[index] - 45...places.middles[index] + 45, y: y + 22...y + 38),
                    ]
                    : [
                        // One line's room for a name as long as "Mid-morning".
                        Drawn(
                            name: "Another time of day", color: .skySmallText, floor: 4.5,
                            x: places.middles[index] - 42...places.middles[index] + 42, y: y...y + 16)
                    ]
            }
            let line = top + layout.line
            return names
                + places.lines.enumerated().map { index, x in
                    Drawn(
                        name: index < now ? "The line behind" : "The dots ahead",
                        color: index < now ? .doneDrawn : FocusTop.dots, floor: 3, x: x, y: line - 1.5...line + 1.5)
                }
        }
    }

    /// The rest, by the screen's size. Finish Up starts 141 above the foot of the screen. What's next has up to two lines
    /// of habits.
    static func others(width: CGFloat, height: CGFloat) -> [Drawn] {
        let next = height - 141 - FocusMetrics.roomUnderPanda - FocusMetrics.roomUnderNext
        // Undo Last Finish follows the list, so it can be anywhere from under one row to above what's next.
        let undo = barBottom + 40 + 64 + 12...next - 74
        let message = barBottom + 40 + 100...height - 83 - 100
        let middle = width / 2
        return [
            Drawn(
                name: "Yesterday", color: .text, floor: 4.5, x: middle - 71...middle + 71,
                y: barBottom - 52...barBottom - 28),
            Drawn(
                name: "What's left of it", color: .skySmallText, floor: 4.5, x: middle - 50...middle + 50,
                y: barBottom - 30...barBottom - 12),
            Drawn(name: "Which is next", color: .text, floor: 4.5, x: 32...width - 140, y: next - 58...next - 20),
            Drawn(name: "Its sign", color: .skySmallText, floor: 3, x: 32...49, y: next - 58...next - 20),
            Drawn(
                name: "What's due then", color: .skySmallText, floor: 4.5, x: 32...width - 140, y: next - 38...next,
                isClear: true),
            Drawn(name: "Undo Last Finish", color: .accent, floor: 4.5, x: middle - 60...middle + 60, y: undo),
            Drawn(name: "A message", color: .text, floor: 4.5, x: 40...width - 40, y: message),
            Drawn(name: "The sentence under it", color: .skySmallText, floor: 4.5, x: 40...width - 40, y: message),
        ]
    }

    @Test(arguments: SkyHour.allCases, [ColorScheme.light, .dark])
    func whatsOnTheSkyMeetsItsFloor(hour: SkyHour, scheme: ColorScheme) throws {
        try check(hour: hour, scheme: scheme, isOpen: false)
    }

    /// With no card the land is in mist under the tree line, and a message is below it.
    @Test(arguments: SkyHour.allCases, [ColorScheme.light, .dark])
    func whatsOnTheSkyMeetsItsFloorWithNoCard(hour: SkyHour, scheme: ColorScheme) throws {
        try check(hour: hour, scheme: scheme, isOpen: true)
    }

    private func check(hour: SkyHour, scheme: ColorScheme, isOpen: Bool) throws {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        for (width, height) in [(375, 812), (402, 874), (440, 956), (466, 678), (669, 951)] {
            let sky = try SkyContrastTests.luminances(
                of: hour, on: .currentFocus, isOpen: isOpen, in: scheme, width: width, height: height)
            for drawn in Self.stops(width: CGFloat(width)) + Self.others(width: CGFloat(width), height: CGFloat(height))
            {
                let color = ThemeContrastTests.luminance(drawn.color.resolve(in: environment))
                let ratios = (Int(drawn.y.lowerBound)..<Int(drawn.y.upperBound.rounded(.up))).flatMap { y in
                    (Int(drawn.x.lowerBound)..<Int(drawn.x.upperBound.rounded(.up))).map { x in
                        let behind = sky[y * width + x]
                        return (max(color, behind) + 0.05) / (min(color, behind) + 0.05)
                    }
                }.sorted()
                // The tip of a fir or a tree's edge may be behind a letter: a speck of what they cover.
                let ratio = drawn.isClear ? ratios[0] : ratios[ratios.count / 100]
                #expect(
                    ratio >= drawn.floor,
                    "\(drawn.name), \(hour), \(scheme), \(width) wide: \(ratio.formatted(.number.precision(.fractionLength(2)))) to 1"
                )
            }
        }
    }
}
