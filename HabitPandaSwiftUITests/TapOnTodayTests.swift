import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What today's ring says a tap will do, in a mark and in VoiceOver's words, for each way a habit is tracked.
@Suite struct TapOnTodayTests {
    let store = TestStore()
    let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 3, 4), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork)

    var today: GridDay { days[6] }

    func makeHabit(_ type: CheckInType, timesAWeek: Int = 5, unit: String? = nil) throws -> Habit {
        let habit = store.makeHabit()
        habit.checkInTypeRaw = type.rawValue
        habit.frequencyPerWeek = Int32(timesAWeek)
        habit.unit = unit
        try store.save()
        load()
        return habit
    }

    func load() {
        grid.load(habits: (try? Habit.getAll(context: store.context)) ?? [], days: days, context: store.context)
    }

    func row(_ habit: Habit) -> GridReport.Row { grid.report.row(for: habit) }

    func says(_ type: CheckInType, timesAWeek: Int = 5, unit: String? = nil) throws -> TodayRing.Says? {
        row(try makeHabit(type, timesAWeek: timesAWeek, unit: unit)).ring(today.offset)?.says
    }

    @Test func theRingSaysWhatATapDoes() throws {
        #expect(try says(.success, timesAWeek: 7) == .check)
        #expect(try says(.success, timesAWeek: 8) == .letters("+1"))
        #expect(try says(.successOrFailure) == .check)
        #expect(try says(.letterGrade) == .letters("A–F"))
        #expect(try says(.sentimentEmoji) == .face)
        #expect(try says(.number, unit: "minutes") == .letters("min"))
    }

    /// Minutes and hours are short, however they were typed. Another unit fits when it's three characters or fewer, and
    /// "#" is for a longer one, or none.
    @Test(
        arguments: [
            ("minutes", "min"), ("Min", "min"), ("hours", "hr"), ("hr", "hr"), ("km", "km"), ("oz ", "oz"),
            ("lbs", "lbs"),
            ("pages", "#"), ("", "#"), (nil, "#"),
        ] as [(String?, String)])
    func aNumbersRingHasItsUnitWhenItsShort(unit: String?, ring: String) throws {
        #expect(try says(.number, unit: unit) == .letters(ring))
    }

    /// 14 a week is 2 a day: the first leaves the ring part filled, still saying "+1", and VoiceOver says how far along
    /// it is. The second is the day's answer.
    @Test func someOfTheDaysShareFillsPartOfTheRing() throws {
        let habit = try makeHabit(.success, timesAWeek: 14)
        let open = try #require(row(habit).ring(today.offset))
        #expect(!open.isPartDone)
        #expect(row(habit).cell(today.offset).spokenToday(open) == "not checked in")

        grid.tap(habit, on: today, context: store.context)
        let part = try #require(row(habit).ring(today.offset))
        #expect(part.isPartDone)
        #expect(part.says == .letters("+1"))
        #expect(row(habit).cell(today.offset).spokenToday(part) == "checked in, 1 of 2")

        grid.tap(habit, on: today, context: store.context)
        #expect(row(habit).ring(today.offset) == nil)
        #expect(row(habit).cell(today.offset).spokenToday(nil) == "checked in 2 times")
    }

    /// Once the day has its answer there's no ring, whatever the answer is. A day off is one.
    @Test func anAnsweredDayHasNoRing() {
        let answers: [(TapOnToday, GridReport.Cell)] = [
            (.doneOrNot, .done(1)), (.passOrFail, .done(1)), (.passOrFail, .missed(1)), (.grade, .grade("F")),
            (.mood, .mood("😢")), (.number(unit: nil), .number(0, unit: nil)), (.addsUp(share: 2), .done(3)),
            (.addsUp(share: 2), .dayOff), (.doneOrNot, .dayOff),
        ]
        for (tap, cell) in answers {
            #expect(TodayRing(tap, cell: cell) == nil, "\(tap), \(cell)")
        }
        #expect(TodayRing(.doneOrNot, cell: .beforeStart) != nil)
        #expect(TodayRing(.doneOrNot, cell: .empty) != nil)
    }

    /// The hint is what the grid's tap does, before the day has an answer and after: it checks in, takes the check-in
    /// back, or opens the day's options.
    @Test(
        arguments: [
            (.success, 5, nil, "Checks in", "Takes the check-in back"),
            (.success, 14, nil, "Checks in", "Checks in again"),
            (.successOrFailure, 5, "❌", "Checks in", "Opens the day's options"),
            (.letterGrade, 5, "B", "Opens the grades", "Opens the grades"),
            (.sentimentEmoji, 5, "🙂", "Opens the moods", "Opens the moods"),
            (.number, 5, "7.5", "Opens the amounts", "Opens the amounts"),
        ] as [(CheckInType, Int, String?, String, String)])
    func theHintIsWhatTheTapDoes(
        type: CheckInType, timesAWeek: Int, answer: String?, open: String, answered: String
    ) throws {
        let habit = try makeHabit(type, timesAWeek: timesAWeek)
        #expect(row(habit).tapHint(today.offset) == open)
        #expect(try whatATapDoes(to: habit, on: today) == Self.kind(of: open))

        try store.save()
        try habit.removeCheckIns(context: store.context)
        try habit.addCheckIn(on: today.day, value: answer, context: store.context)
        load()
        #expect(row(habit).tapHint(today.offset) == answered)
        #expect(try whatATapDoes(to: habit, on: today) == Self.kind(of: answered))
    }

    enum Kind { case adds, takesBack, opens }

    static func kind(of hint: String) -> Kind {
        hint.hasPrefix("Opens") ? .opens : hint.hasPrefix("Takes") ? .takesBack : .adds
    }

    func whatATapDoes(to habit: Habit, on day: GridDay) throws -> Kind {
        let before = try store.checkIns(of: habit).count
        grid.openDay = nil
        grid.tap(habit, on: day, context: store.context)
        if grid.openDay != nil { return .opens }
        return try store.checkIns(of: habit).count > before ? .adds : .takesBack
    }
}
