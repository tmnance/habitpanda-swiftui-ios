import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// What's right on the sky at the top of a habit's page: where its words stop, before the sun or moon and the panda, and
/// where they put the horizon.
@Suite struct HabitDetailsHeaderTests {
    // MARK: - Where the words stop

    @Test func atTheDrawnWidthANameStops80FromTheSideAndItsTimesOfDayBeforeThePanda() {
        let room = HabitHeaderRoom(width: 402, hasTimesOfDay: true, isAccessibilitySize: false)
        #expect(room.besideName == 80)
        #expect(room.besideTimesOfDay == 114)
    }

    @Test func aNameWithNothingUnderItIsBesideThePandaTooSoItStopsBeforeIt() {
        #expect(HabitHeaderRoom(width: 402, hasTimesOfDay: false, isAccessibilitySize: false).besideName == 114)
    }

    /// The sky moves the sun in proportion to the width and keeps its size, so the room goes with it: on the narrowest
    /// iPhone, the one the sky was drawn on, the largest that doesn't fold, and one that folds, open.
    @Test(arguments: [375.0, 402, 440, 669], SkyHour.allCases)
    func theWordsStopBeforeTheSunOnEveryWidth(width: CGFloat, hour: SkyHour) {
        // Half of the moon, which is a little larger than the sun.
        let sunsEdge = SkyScreen.habit.sun(at: hour).x * width / 402 - 16.5
        for hasTimesOfDay in [true, false] {
            let room = HabitHeaderRoom(width: width, hasTimesOfDay: hasTimesOfDay, isAccessibilitySize: false)
            #expect(width - room.besideName <= sunsEdge - 7)
            #expect(width - room.besideTimesOfDay <= sunsEdge - 7)
        }
        let large = HabitHeaderRoom(width: width, hasTimesOfDay: true, isAccessibilitySize: true)
        #expect(width - large.besideTimesOfDay <= sunsEdge - 7)
    }

    /// Long words need the width there, so the name is over the sun and not beside it.
    @Test(arguments: SkyHour.allCases) func atAnAccessibilitySizeANameHasThePagesWidthAndIsOverTheSun(hour: SkyHour) {
        #expect(HabitHeaderRoom(width: 402, hasTimesOfDay: true, isAccessibilitySize: true).besideName == 20)
        let underName = HabitHeaderRoom.underName(isAccessibilitySize: true)
        let nameOverHorizon = HabitHeaderRoom.bottom + underName + HabitHeaderRoom.betweenLines
        #expect(nameOverHorizon > SkyScreen.habit.sun(at: hour).y + 16.5)
        #expect(HabitHeaderRoom.underName(isAccessibilitySize: false) == 0)
    }

    // MARK: - Where the horizon is

    @Test func wordsOnOneLineEachLeaveTheHorizonWhereItWasDrawn() {
        let drawn = HabitHeaderRoom.top + HabitHeaderRoom.leastHeight + HabitHeaderRoom.bottom
        #expect(drawn == SkyScreen.habit.horizon)
        #expect(HabitHeaderRoom.horizon(headerHeight: drawn) == nil)
        // Before the words are measured, and what rounding to the screen's pixels adds.
        #expect(HabitHeaderRoom.horizon(headerHeight: 0) == nil)
        #expect(HabitHeaderRoom.horizon(headerHeight: drawn + 1.0 / 3) == nil)
    }

    @Test func tallerWordsPutTheHorizonOnTheFirstCardsEdge() {
        #expect(HabitHeaderRoom.horizon(headerHeight: 100.5) == 100.5)
        #expect(HabitHeaderRoom.horizon(headerHeight: 312) == 312)
    }

    /// All Check-Ins opens from the page, and its sky is the same but for the birds, which would fly behind its title.
    @Test(arguments: SkyHour.allCases) func allCheckInsHasThePagesSkyWithoutTheBirds(hour: SkyHour) {
        #expect(SkyScreen.checkIns.horizon == SkyScreen.habit.horizon)
        #expect(SkyScreen.checkIns.sun(at: hour) == SkyScreen.habit.sun(at: hour))
        #expect(SkyScreen.checkIns.showsSun)
        #expect(!SkyScreen.checkIns.showsBirds(at: .large))
    }

    // MARK: - As they're drawn

    @Test func aLongNameTakesASecondLineAndEndsBeforeTheSun() throws {
        let short = try header(name: "Deep work block", timesOfDay: "🌤️ Afternoon")
        let long = try header(name: "Call family and catch up with old friends", timesOfDay: "🌤️ Afternoon")
        #expect(short.horizon == nil)
        #expect(try #require(long.horizon) > 90)
        // It goes on well past the middle, so it isn't cut short, and no letter is within 80 of the side.
        #expect(long.lastText > 230)
        #expect(long.lastText <= 322)
    }

    /// A name that would take a third line is set smaller, so it's no higher than one of two lines.
    @Test func aLongerNameIsSetSmallerToKeepToTwoLines() throws {
        let twoLines = try header(name: "Call family and catch up with old friends", timesOfDay: "🌙 Evening")
        let longer = try header(name: "Under 20m of content checking after 9pm", timesOfDay: "🌙 Evening")
        #expect(try #require(longer.horizon) < #require(twoLines.horizon))
        #expect(try #require(longer.horizon) > 80, "it still takes two")
        #expect(longer.lastText <= 322)
    }

    /// One too long for that takes the lines it needs, and isn't cut short.
    @Test func aNameTooLongForTwoLinesTakesMore() throws {
        let long = "Under twenty minutes of scrolling on the phone or the tablet"
        let some = try header(name: long, timesOfDay: "")
        let more = try header(name: "\(long) after eight in the evening on a weeknight", timesOfDay: "")
        #expect(try #require(more.horizon) > #require(some.horizon) + 20)
    }

    /// At the accessibility sizes a name is never smaller than another.
    @Test func atAnAccessibilitySizeALongNameIsAsLargeAsAShortOne() throws {
        let height = { (name: String) in
            try #require(try header(name: name, timesOfDay: "", size: .accessibility1).horizon)
        }
        let line = try height("Read\nRead") - height("Read")
        #expect(line > 30)
        #expect(abs(try height("Read\nRead\nRead\nRead") - height("Read") - 3 * line) <= 2)
    }

    @Test func withNoPictureTheNameStartsAtTheSide() throws {
        #expect(try header(name: "Deep work block", timesOfDay: "", picture: nil).firstText < 24)
        #expect(try header(name: "Deep work block", timesOfDay: "").firstText > 64)
    }

    /// A header on a page 402 wide: how far down it puts the horizon, and where its name's letters start and end.
    private func header(
        name: String, timesOfDay: String, picture: String? = "📞", size: DynamicTypeSize = .large
    ) throws -> (horizon: CGFloat?, firstText: Int, lastText: Int) {
        var height: CGFloat = 0
        let page = ScrollView {
            HabitDetailsHeader(picture: picture, name: name, timesOfDay: timesOfDay)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    height = $0
                }
        }
        .background(.page)
        .dynamicTypeSize(size)
        let drawn = try Picture(of: page, width: 402, height: 120)
        // A letter's strokes are thicker than these steps.
        let columns = stride(from: 0, to: drawn.width, by: 2).filter { x in
            stride(from: 0, to: drawn.height, by: 3).contains { drawn.shows(.text, x: x, y: $0) }
        }
        let first = try #require(columns.first)
        let last = try #require(columns.last)
        return (HabitHeaderRoom.horizon(headerHeight: height), first / drawn.scale, last / drawn.scale)
    }
}
