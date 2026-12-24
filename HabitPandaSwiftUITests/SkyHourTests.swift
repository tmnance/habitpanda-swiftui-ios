import Foundation
import Testing

@testable import HabitPandaSwiftUI

@Suite struct SkyHourTests {
    static func moment(
        _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0, in calendar: Calendar = .newYork
    ) -> Date {
        calendar.date(
            from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    /// The last second of each sky and the first of the next, and midnight, which changes nothing.
    @Test(arguments: [
        (0, 0, 0, SkyHour.evening), (4, 59, 59, .evening), (5, 0, 0, .morning), (11, 59, 59, .morning),
        (12, 0, 0, .afternoon), (17, 59, 59, .afternoon), (18, 0, 0, .evening), (23, 59, 59, .evening),
    ])
    func eachSkyStartsOnItsHour(hour: Int, minute: Int, second: Int, sky: SkyHour) {
        #expect(SkyHour(at: Self.moment(6, 10, hour, minute, second), calendar: .newYork) == sky)
    }

    @Test func theNextChangeIsTheNextStart() {
        let next = { SkyHour.nextChange(after: Self.moment(6, 10, $0, $1), calendar: .newYork) }
        #expect(next(4, 59) == Self.moment(6, 10, 5))
        #expect(next(9, 30) == Self.moment(6, 10, 12))
        #expect(next(12, 1) == Self.moment(6, 10, 18))
        // Tonight's sky lasts past midnight.
        #expect(next(22, 0) == Self.moment(6, 11, 5))
        #expect(next(0, 30) == Self.moment(6, 10, 5))
    }

    /// At the change itself, the next one is the one after, so a wait for it is never for nothing.
    @Test func atAChangeTheNextIsTheOneAfter() {
        #expect(SkyHour.nextChange(after: Self.moment(6, 10, 12), calendar: .newYork) == Self.moment(6, 10, 18))
    }

    /// The same moment is another sky in another time zone, and the next change comes at another moment.
    @Test func aFlightChangesTheSky() {
        var losAngeles = Calendar.newYork
        losAngeles.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let landing = Self.moment(6, 10, 19)
        #expect(SkyHour(at: landing, calendar: .newYork) == .evening)
        #expect(SkyHour(at: landing, calendar: losAngeles) == .afternoon)
        #expect(SkyHour.nextChange(after: landing, calendar: .newYork) == Self.moment(6, 11, 5))
        #expect(SkyHour.nextChange(after: landing, calendar: losAngeles) == Self.moment(6, 10, 18, in: losAngeles))
    }

    /// The night the clocks go forward is an hour short, and the night they go back an hour long. The morning still
    /// starts at 5 on the clock.
    @Test func daylightSavingMovesTheMorning() {
        let spring = Self.moment(3, 7, 18)
        #expect(SkyHour.nextChange(after: spring, calendar: .newYork).timeIntervalSince(spring) == 10 * 3600)
        #expect(SkyHour.nextChange(after: spring, calendar: .newYork) == Self.moment(3, 8, 5))
        let fall = Self.moment(10, 31, 18)
        #expect(SkyHour.nextChange(after: fall, calendar: .newYork).timeIntervalSince(fall) == 12 * 3600)
        #expect(SkyHour.nextChange(after: fall, calendar: .newYork) == Self.moment(11, 1, 5))
    }
}

@Suite struct ShownSkyTests {
    /// Only an hour that comes while the screen is up fades in, over the last one, until the fade ends.
    @Test func aSkyThatComesWhenDueFadesIn() {
        var sky = ShownSky(.afternoon).at(.evening, .whenDue)
        #expect(sky.hour == .evening)
        #expect(sky.lastHour == .afternoon)
        #expect(sky.fadesIn)
        sky.endFade()
        #expect(sky == ShownSky(.evening))
    }

    @Test func aScreenThatComesUpHasTheRightSkyFromTheStart() {
        let sky = ShownSky(.afternoon).at(.evening, .afresh)
        #expect(sky == ShownSky(.evening))
        #expect(!sky.fadesIn)
    }

    /// Reading the clock again within the hour leaves a fade to finish, and a clock set in the middle of one ends it.
    @Test func aFadeEndsOnlyForAnotherHour() {
        let fading = ShownSky(.afternoon).at(.evening, .whenDue)
        #expect(fading.at(.evening, .afresh) == fading)
        #expect(fading.at(.morning, .afresh) == ShownSky(.morning))
        #expect(ShownSky(.evening).at(.evening, .whenDue) == ShownSky(.evening))
    }
}
