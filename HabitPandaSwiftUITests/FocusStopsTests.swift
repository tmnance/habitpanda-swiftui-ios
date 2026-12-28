import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// The stops at the top of Current Focus, what it says is next, and where they're drawn.
@Suite struct FocusStopsTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    /// A Wednesday, so yesterday is a Tuesday.
    let today = Calendar.newYork.day(2026, 3, 11)
    var yesterday: Date { calendar.adding(days: -1, to: today) }

    /// Times of day with these names, in order, each with a habit due in it, but for the ones in `empty`.
    func makeDay(_ names: [String], empty: Set<String> = []) -> [TimeWindow] {
        names.enumerated().map { order, name in
            let window = store.makeTimeWindow(name: name, order: order)
            if !empty.contains(name) {
                habit("\(name)'s habit", in: [window])
            }
            return window
        }
    }

    @discardableResult
    func habit(_ name: String, in windows: [TimeWindow]) -> Habit {
        let habit = store.makeHabit(name: name)
        habit.timeWindows = windows
        habit.order = Int32((try? Habit.getAll(context: store.context).count) ?? 0)
        return habit
    }

    /// The plan with `finished` done today, or with yesterday finished when it's nil.
    func plan(_ windows: [TimeWindow], finished: TimeWindow? = nil, isYesterdayOpen: Bool = false) throws
        -> CurrentFocusPlan
    {
        try store.save()
        let last = windows.last.map { MostRecentTimeWindowStore.Entry(date: yesterday, timeWindowID: $0.uuid!) }
        return CurrentFocusPlan(
            timeWindows: windows, habits: try Habit.getAll(context: store.context),
            checkIns: try CheckIn.forGrid(from: Day(2026, 3, 1), context: store.context),
            mostRecent: finished.map { .init(date: today, timeWindowID: $0.uuid!) } ?? (isYesterdayOpen ? nil : last),
            today: today, calendar: calendar)
    }

    /// The stops in words: "Morning ✓", "[Afternoon]", and "Evening".
    func shown(_ plan: CurrentFocusPlan) -> [String] {
        plan.stops.map { stop in
            switch stop.standing {
            case .finished: "\(stop.name) ✓"
            case .here: "[\(stop.name)]"
            case .ahead: stop.name
            }
        }
    }

    // MARK: - Which stops

    @Test func eachFinishMovesTheWalkAndEveryStopKeepsItsPlace() throws {
        let windows = makeDay(["Morning", "Afternoon", "Evening"])
        #expect(shown(try plan(windows)) == ["[Morning]", "Afternoon", "Evening"])
        #expect(shown(try plan(windows, finished: windows[0])) == ["Morning ✓", "[Afternoon]", "Evening"])
        #expect(shown(try plan(windows, finished: windows[1])) == ["Morning ✓", "Afternoon ✓", "[Evening]"])
        #expect(shown(try plan(windows, finished: windows[2])) == ["Morning ✓", "Afternoon ✓", "Evening ✓"])
    }

    @Test func withMoreThanThreeTheOnesBesideTheWalkShow() throws {
        let windows = makeDay(["Dawn", "Morning", "Noon", "Evening", "Night"])
        #expect(shown(try plan(windows)) == ["[Dawn]", "Morning", "Noon"])
        #expect(shown(try plan(windows, finished: windows[0])) == ["Dawn ✓", "[Morning]", "Noon"])
        #expect(shown(try plan(windows, finished: windows[1])) == ["Morning ✓", "[Noon]", "Evening"])
        #expect(shown(try plan(windows, finished: windows[2])) == ["Noon ✓", "[Evening]", "Night"])
        #expect(shown(try plan(windows, finished: windows[3])) == ["Noon ✓", "Evening ✓", "[Night]"])
        #expect(shown(try plan(windows, finished: windows[4])) == ["Noon ✓", "Evening ✓", "Night ✓"])
    }

    @Test func withFewerThereIsOneForEach() throws {
        let windows = makeDay(["All day", "Night"])
        #expect(shown(try plan(windows)) == ["[All day]", "Night"])
        #expect(shown(try plan(Array(windows.prefix(1)))) == ["[All day]"])
    }

    @Test func aTimeOfDayTodayDoesntHaveIsntAStop() throws {
        let windows = makeDay(["Morning", "Afternoon", "Evening"])
        windows[1].applicableDayIndexes = [0, 6]
        #expect(shown(try plan(windows, finished: windows[0])) == ["Morning ✓", "[Evening]"])
    }

    @Test func thereAreNoneWhileYesterdayIsWrappedUp() throws {
        let plan = try plan(makeDay(["Morning", "Evening"]), isYesterdayOpen: true)
        #expect(plan.isForYesterday)
        #expect(plan.stops.isEmpty)
        #expect(plan.title == "Yesterday")
    }

    @Test func thereAreNoneWithNoHabitsAndNoneWithNoTimesOfDay() throws {
        let windows = makeDay(["Morning"], empty: ["Morning"])
        #expect(try plan(windows).stops.isEmpty)

        habit("Read", in: windows)
        windows[0].applicableDayIndexes = [0]
        #expect(try plan(windows).stops.isEmpty)
    }

    // MARK: - What it says

    @Test func theTitleIsTheTimeOfDayAndTheDayOnceEveryOneIsFinished() throws {
        let windows = makeDay(["Morning", "Evening"])
        #expect(try plan(windows).title == "Morning")
        #expect(try plan(windows, finished: windows[1]).title == "Today")
    }

    @Test func theCountSaysNoneInWords() {
        #expect([0, 1, 5].map(CurrentFocusPlan.count) == ["None left", "1 left", "5 left"])
        #expect([0, 1, 5].map(CurrentFocusPlan.countNow) == ["Now, none left", "Now, 1 left", "Now, 5 left"])
    }

    @Test func voiceOverReadsTheStopsAsOneHeading() throws {
        let windows = makeDay(["Morning", "Afternoon", "Evening"])
        #expect(
            try plan(windows).spokenStops(left: 5)
                == "Morning, now, 5 left. Afternoon is next. Evening comes after.")
        #expect(
            try plan(windows, finished: windows[0]).spokenStops(left: 0)
                == "Afternoon, now, none left. Morning is finished. Evening is next.")
        #expect(
            try plan(windows, finished: windows[2]).spokenStops(left: 0)
                == "Morning, Afternoon, and Evening are finished.")
    }

    @Test(arguments: [
        (["Read"], "Read"), (["Read", "Journal"], "Read and Journal"),
        (["Read", "Journal", "Floss"], "Read, Journal, and 1 more"),
        (["Read", "Journal", "Floss", "Stretch"], "Read, Journal, and 2 more"),
    ])
    func twoAreNamedAndTheRestAreANumber(names: [String], words: String) {
        #expect(CurrentFocusPlan.namingTwo(names) == words)
    }

    @Test func whatsNextNamesTheHabitsDueThenThatArentListedAlready() throws {
        let windows = makeDay(["Morning", "Evening"])
        habit("Drink water", in: windows)

        #expect(
            try plan(windows).whatsNext
                == .init(emoji: "🕐", title: "Evening is next:", habits: "Evening's habit"))
    }

    @Test func aHabitDoneTodayIsntDueNext() throws {
        let windows = makeDay(["Morning", "Evening"])
        store.makeCheckIn(for: habit("Read", in: [windows[1]]), on: today, type: .success, value: nil)

        #expect(try plan(windows).whatsNext?.habits == "Evening's habit")
    }

    @Test func whatsNextSaysSoWithNoHabitsAndNothingAtTheDaysEnd() throws {
        let windows = makeDay(["Morning", "Afternoon", "Evening"], empty: ["Afternoon"])
        #expect(try plan(windows).whatsNext == .init(emoji: "🕐", title: "Afternoon is next."))
        #expect(try plan(windows, finished: windows[1]).whatsNext == nil)
        #expect(try plan(windows, finished: windows[2]).whatsNext == nil)
    }

    /// Finish Up names the time of day it finishes. On the day's last it says that it ends the day, at every text size.
    @Test func theButtonSaysWhatItDoes() throws {
        let windows = makeDay(["Morning", "Evening"])
        let morning = try plan(windows)
        #expect(morning.finishWords() == "Finish Up Morning")
        #expect(morning.finishWords(isShort: true) == "Finish Up")
        let evening = try plan(windows, finished: windows[0])
        #expect(evening.finishWords() == "End the Day")
        #expect(evening.finishWords(isShort: true) == "End the Day")
        #expect(try plan(windows, finished: windows[1]).finishWords() == nil)
    }

    /// Yesterday's never ends the day, even on one with no time of day after it.
    @Test func yesterdaysButtonSaysSo() throws {
        let windows = makeDay(["Morning"])
        windows[0].applicableDayIndexes = [2]
        let plan = try plan(windows, isYesterdayOpen: true)
        #expect(plan.isForYesterday && plan.next == nil)
        #expect(plan.finishWords() == "Finish Up Yesterday")
        #expect(plan.finishWords(isShort: true) == "Finish Up")
    }

    @Test func afterYesterdayComesTodaysFirst() throws {
        let windows = makeDay(["Morning", "Evening"])
        // Due today and not yesterday, a Tuesday.
        habit("Run", in: [windows[0]]).applicableDayIndexes = [3]

        #expect(
            try plan(windows, isYesterdayOpen: true).whatsNext
                == .init(emoji: "🕐", title: "Morning is next:", habits: "Run"))
    }

    // MARK: - Where they are

    /// The places on the phone the look was drawn on, with one stop behind and one ahead.
    @Test func threeStopsAreWhereTheyWereDrawn() {
        let layout = StopsLayout(standings: [.finished, .here, .ahead], scale: 1, isNamed: true)
        let places = layout.places(width: 402)
        #expect(places.middles == [62, 201, 340])
        #expect(places.lines == [83...173, 229...319])
        #expect(layout.line == 20)
        #expect((0..<3).map(layout.nameTop) == [44, 46, 44])
    }

    /// Where the stops scroll with the page, the bar's title shows once it has scrolled past the name, so that has to be
    /// under the bar at the start, or the title is drawn over the stops. Once every one is finished there's no count for
    /// the height to have in it.
    @Test(arguments: DynamicTypeSize.allCases.filter { !FocusTop.stays(at: $0) })
    func theBarsTitleWaitsForTheStopsToScrollAway(size: DynamicTypeSize) {
        let scale = FocusMetrics(size).stopScale
        let isNamed = !size.isAccessibilitySize
        let finished = StopsLayout(standings: [.finished, .finished, .finished], scale: scale, isNamed: isNamed)
        // The stops' names are as high as a count.
        let height = isNamed ? finished.nameTop(0) + 16 * scale : 2 * finished.line
        #expect(FocusTop.nameBottom(height: height, hasCount: false, countScale: scale) > 0)

        let here = StopsLayout(standings: [.finished, .here, .ahead], scale: scale, isNamed: isNamed)
        let named = (isNamed ? here.nameTop(1) : 2 * here.line + 6) + (22 + 16) * scale
        #expect(FocusTop.nameBottom(height: named, hasCount: true, countScale: scale) > 0)
    }

    @Test func theOuterStopsKeepTheirPlaceWithFewer() {
        func middles(_ count: Int) -> [CGFloat] {
            StopPlaces(width: 420, radii: Array(repeating: 17, count: count), now: nil).middles
        }
        #expect(middles(0) == [])
        #expect(middles(1) == [210])
        #expect(middles(2) == [62, 358])
        #expect(middles(3) == [62, 210, 358])
    }

    @Test(arguments: [0, 1, 2, nil]) func noNameLeavesTheScreenOrMeetsAnother(now: Int?) {
        let places = StopPlaces(width: 375, radii: [17, 17, 17], now: now)
        #expect(places.rooms.first?.lowerBound == 8)
        #expect(places.rooms.last?.upperBound == 367)
        for (room, next) in zip(places.rooms, places.rooms.dropFirst()) {
            #expect(room.upperBound + 8 == next.lowerBound)
        }
        for index in places.middles.indices {
            #expect(places.rooms[index].contains(places.middles[index]))
            // Centered with room to spare, and against the side of its room without.
            #expect(places.start(ofName: index, width: 40) == places.middles[index] - 20)
            let whole = places.rooms[index].upperBound - places.rooms[index].lowerBound
            #expect(places.start(ofName: index, width: whole) == places.rooms[index].lowerBound)
        }
    }

    /// A finished stop's button has its disc, its name's room, and what a finger needs, apart from the next one's.
    @Test(
        arguments: [DynamicTypeSize.xSmall, .large, .xxxLarge, .accessibility1, .accessibility5],
        [[CurrentFocusPlan.Stop.Standing.finished, .here, .ahead], [.finished, .finished, .finished], [.finished]])
    func aFinishedStopIsLargeEnoughToTap(size: DynamicTypeSize, standings: [CurrentFocusPlan.Stop.Standing]) {
        let layout = StopsLayout(
            standings: standings, scale: FocusMetrics(size).stopScale, isNamed: !size.isAccessibilitySize)
        for width: CGFloat in [375, 402, 440] {
            // As low as the row can be: its discs alone.
            let row = CGSize(width: width, height: 2 * layout.line)
            let buttons = standings.indices.map { layout.button($0, in: row) }
            for (index, button) in buttons.enumerated() {
                #expect(button.width >= 44 && button.height >= 44)
                #expect(button.minX >= 0 && button.maxX <= width)
                #expect(button.contains(layout.disc(index, in: row)))
            }
            for (button, next) in zip(buttons, buttons.dropFirst()) {
                #expect(button.maxX < next.minX)
            }
        }
    }

    // MARK: - The signs

    @Test func aSignIsDrawnForTheEmojiTheAppsTimesOfDayCameWith() {
        #expect(TimeOfDaySign.Drawing(emoji: "🌅") == .sunrise)
        #expect(TimeOfDaySign.Drawing(emoji: "\u{1F324}\u{FE0F}") == .sun)
        #expect(TimeOfDaySign.Drawing(emoji: "\u{1F324}") == .sun)
        #expect(TimeOfDaySign.Drawing(emoji: "🌙") == .moon)
        for other in ["☕️", "☀️", "🌅🌙", "🕐", ""] {
            #expect(TimeOfDaySign.Drawing(emoji: other) == nil, "\(other)")
        }
    }

    @Test func everyDrawnSignFillsItsBox() {
        let box = CGRect(x: 0, y: 0, width: 36, height: 36)
        for sign in TimeOfDaySign.Drawing.allCases {
            let drawn = sign.shape.path(in: box).boundingRect
            #expect(box.contains(drawn), "\(sign)")
            #expect(drawn.width > 24 && drawn.height > 20, "\(sign)")
        }
    }

    // MARK: - Sizes

    /// As drawn at the default size, and as the guidelines list the largest standard and the largest accessibility size.
    @Test(arguments: [(DynamicTypeSize.large, 38, 64), (.xxxLarge, 49, 78), (.accessibility5, 86, 102)])
    func theRingAndTheRowGrowWithTheText(size: DynamicTypeSize, ring: CGFloat, row: CGFloat) {
        #expect(GridMetrics(size).onCurrentFocus.disc == ring)
        #expect(FocusMetrics(size).row == row)
    }

    /// At the accessibility sizes a row's first line has the picture and the ring, and the name is under it.
    @Test(arguments: DynamicTypeSize.allCases.filter(\.isAccessibilitySize))
    func theRingHasALineToItselfAtTheLargerText(size: DynamicTypeSize) {
        let line = FocusMetrics(size).row
        #expect(line >= 44, "what a finger needs")
        #expect(line >= GridMetrics(size).onCurrentFocus.disc + 16)
        #expect(line >= GridMetrics.bodySize(size) * HabitPictureMark.widthShare)
    }

    @Test func threeSignsStayInOneRowAtTheLargestText() {
        let scale = FocusMetrics(.accessibility5).stopScale
        #expect(FocusMetrics(.large).stopScale == 1)
        let places = StopsLayout(standings: [.finished, .here, .ahead], scale: scale, isNamed: false).places(width: 375)
        for line in places.lines {
            #expect(line.upperBound - line.lowerBound > 24)
        }
    }
}
