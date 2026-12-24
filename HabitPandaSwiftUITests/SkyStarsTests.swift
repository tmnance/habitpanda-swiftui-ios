import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// Where the evening's stars are, on the sizes of iPhone `SkyContrastTests` uses and one more: never behind a word, the
/// status bar's clock and signs, or the moon. A star spoils a letter whatever its contrast, so none is let by as a speck.
/// The words are the ones the contrast tests hold, whose colors and floors have nothing to do with this.
@Suite struct SkyStarsTests {
    @Test(arguments: SkyScreen.allCases, [(375, 812), (390, 844), (402, 874), (440, 956), (466, 678), (669, 951)])
    func noStarIsBehindWords(screen: SkyScreen, phone: (width: Int, height: Int)) {
        for star in SkyStar.onScreen(screen) {
            let middle = CGPoint(x: star.x * CGFloat(phone.width) / SkyShapes.width, y: star.y)
            let reach = star.reach + 1
            let box = CGRect(x: middle.x - reach, y: middle.y - reach, width: 2 * reach, height: 2 * reach)
            for (name, place) in Self.words(on: screen, width: phone.width, height: phone.height) {
                #expect(!place.intersects(box), "\(star.x), \(star.y) is behind \(name)")
            }
            if screen.showsSun {
                // At every height the moon can have: it goes down with the horizon, and the stars stay.
                let moon = screen.sun(at: .evening)
                let across = moon.x * CGFloat(phone.width) / SkyShapes.width - middle.x
                for horizon in Self.horizons(of: screen) {
                    let down = SkyScreen.drawnBarBottom + horizon - moon.y - middle.y
                    #expect(
                        hypot(across, down) > SkyShapes.moonHalo + star.reach, "\(star.x), \(star.y) is on the moon")
                }
            }
        }
    }

    @Test(arguments: SkyScreen.allCases)
    func everySkyHasStars(screen: SkyScreen) {
        #expect(SkyStar.onScreen(screen).count >= 14)
    }

    private static func words(on screen: SkyScreen, width: Int, height: Int) -> [(String, CGRect)] {
        func rect(_ x: Range<Int>, _ y: Range<Int>) -> CGRect {
            CGRect(x: x.lowerBound, y: y.lowerBound, width: x.count, height: y.count)
        }
        // As the iPhone lays out the status bar, with a wider time than 9:41 and every sign it can have.
        var places = [
            ("the clock", rect(40..<108, 22..<46)), ("the status bar's signs", rect(width - 112..<width - 18, 22..<48)),
        ]
        switch screen {
        case .allHabits, .habit:
            for words in SkyContrastTests.words where words.screen == screen && words.phones.contains(width) {
                let place = words.place(width: width, height: height)
                places.append((words.name, rect(place.x, place.y)))
            }
        case .checkIns:
            for words in SkyContrastTests.onAllCheckIns(width: width, height: height) {
                places.append((words.name, rect(words.x, words.y)))
            }
        case .currentFocus:
            let size = CGSize(width: width, height: height)
            for drawn in FocusContrastTests.stops(width: size.width)
                + FocusContrastTests.others(width: size.width, height: size.height)
            {
                places.append(
                    (
                        drawn.name,
                        CGRect(
                            x: drawn.x.lowerBound, y: drawn.y.lowerBound,
                            width: drawn.x.upperBound - drawn.x.lowerBound,
                            height: drawn.y.upperBound - drawn.y.lowerBound)
                    ))
            }
        }
        return places
    }

    private static func horizons(of screen: SkyScreen) -> [CGFloat] {
        [screen.horizon] + SkyContrastTests.words.filter { $0.screen == screen }.compactMap(\.horizon)
    }
}

/// The birds of a habit's page fly in its top bar at the text sizes that leave them room.
@Suite struct SkyBirdsTests {
    @Test func birdsLeaveTheSkyToTheWordsAtTheAccessibilitySizes() {
        for size in DynamicTypeSize.allCases {
            #expect(SkyScreen.habit.showsBirds(at: size) != size.isAccessibilitySize)
            #expect(![SkyScreen.allHabits, .currentFocus, .checkIns].contains { $0.showsBirds(at: size) })
        }
    }
}
