import Foundation
import SwiftData

/// What the All Habits grid draws: for each habit, each shown day's check-ins by type, where the habit starts, its
/// picture, and what a tap on today does.
/// Built from rows already loaded (the habits, and the check-ins from the first shown day on); it doesn't fetch.
struct GridReport {
    /// One day's check-in values by type. Days off include the habit's inactive weekdays and its cooldown days.
    typealias DayValues = [CheckInType: [String?]]

    /// What one day's cell shows.
    enum Cell: Equatable {
        /// Checked in that many times.
        case done(Int)
        /// Missed that many times, with no pass that day.
        case missed(Int)
        /// A letter grade, drawn as its letter.
        case grade(String)
        /// A mood, by its emoji, drawn as the panda's face.
        case mood(String)
        /// A number habit's amount, drawn as its number, with the habit's unit, which VoiceOver says.
        case number(Double, unit: String?)
        case dayOff
        case empty
        /// A day before the habit's first check-in: stripes on a past day, and a ring today, as on any empty today.
        case beforeStart

        /// How many times it was checked in or missed, when that's more than once, which its mark says beside it.
        var timesShown: Int? {
            switch self {
            case .done(let count), .missed(let count): count > 1 ? count : nil
            case .grade, .mood, .number, .dayOff, .empty, .beforeStart: nil
            }
        }

        /// How VoiceOver says it, after the habit and the day. A past day before the first check-in wasn't started,
        /// but today can still be checked in.
        func spoken(isToday: Bool) -> String {
            switch self {
            case .done(let count): count > 1 ? "checked in \(count) times" : "checked in"
            case .missed(let count): count > 1 ? "missed \(count) times" : "missed"
            case .grade(let value): value.isEmpty ? "checked in" : "rated \(value)"
            // By its word, since its face is a drawing: "rated good".
            case .mood(let value):
                value.isEmpty ? "checked in" : "rated \(CheckInType.moodWords[value]?.lowercased() ?? value)"
            case .number(let amount, let unit): Amount.text(amount, unit: unit)
            case .dayOff: "day off"
            case .empty: "not checked in"
            case .beforeStart: isToday ? "not checked in" : "not started"
            }
        }

        /// The same for today, with how far along its share is while that's still open: "checked in, 1 of 2".
        func spokenToday(_ ring: TodayRing?) -> String {
            let words = spoken(isToday: true)
            guard let ring, ring.isPartDone else { return words }
            return "\(words), \(ring.done) of \(ring.share)"
        }

        /// Whether it's a mood below the lowest the habit counts, whose face is gray. A grade too low to count looks as any
        /// other does.
        func isLowMood(_ whatCounts: WhatCounts) -> Bool {
            guard case .mood(let value) = self else { return false }
            return !whatCounts.counts(.sentimentEmoji, value: value)
        }

        /// One check-in's mark, as All Check-Ins draws it beside the check-in.
        init(_ type: CheckInType, value: String?) {
            switch type {
            case .success: self = .done(1)
            case .successOrFailure: self = value == "❌" ? .missed(1) : .done(1)
            case .letterGrade: self = .grade(value ?? "")
            case .sentimentEmoji: self = .mood(value ?? "")
            case .dayOff: self = .dayOff
            case .number: self = .number(Amount.read(value) ?? 0, unit: nil)
            }
        }
    }

    /// What a day's stars say, on a day the habit is or was one of its priorities.
    enum Priority: Equatable {
        /// Today's, with nothing recorded yet: three hollow stars.
        case toDo
        /// Today's, with its answer, whatever it is: the same three, filled.
        case answered
        /// A past day's, done or not: one gray star.
        case past
    }

    /// Why Day Off can't be tapped on a day, which the day's options say.
    enum NoDayOff: Equatable {
        /// The day has a check-in, which would hide a day off.
        case checkedIn
        /// A day off taken by hand. It's listed with the day's check-ins, so it can be removed.
        case taken
        /// A weekday the habit skips.
        case notOneOfItsDays
        /// Cooling down after a check-in, until the shown day `dueAgain`, which can be after today.
        case coolingDown(dueAgain: Int)

        /// What the day's options say under Day Off, for the shown day `offset`, which is `date`.
        func sentence(offset: Int, date: Date, isToday: Bool, calendar: Calendar) -> String {
            let weekday = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).weekday(.wide)
            switch self {
            case .checkedIn:
                return "A day with a check-in can't be a day off."
            case .taken:
                return isToday ? "You took today off." : "This is already a day off. You took it."
            case .notOneOfItsDays:
                return "\(date.formatted(weekday)) isn't one of its days, so it's a day off."
            case .coolingDown(let dueAgain):
                let days = dueAgain - offset
                if isToday, days == 1 {
                    return "Cooling down until tomorrow."
                }
                let due = calendar.date(byAdding: .day, value: days, to: date) ?? date
                return "Cooling down until \(due.formatted(weekday))."
            }
        }
    }

    struct Row: Equatable {
        /// Each shown day, the first shown day first.
        var days: [DayValues]
        /// The shown day of the habit's first check-in: negative when it falls before the first day shown, nil when
        /// the habit has none.
        var firstCheckInOffset: Int?
        /// The shown days with a day off taken by hand.
        var taken: Set<Int> = []
        /// The shown days the habit skips, from the day after its first check-in, and today whether or not it has one.
        var skipped: Set<Int> = []
        /// The days of the cooldown after the latest check-in, as shown days: it can run past today.
        var cooldown: ClosedRange<Int>?
        /// Which check-ins count toward the habit's target.
        var whatCounts = WhatCounts(type: .defaultValue)
        /// The shown days the habit was one of that day's priorities.
        var priorities: Set<Int> = []
        /// The emoji beside the habit's name, or nil for none.
        var picture: String?
        /// Never checked in, not even with a day off, so its name has the "New" tag.
        var isNew = false
        /// What a tap on today does.
        var tap = TapOnToday.doneOrNot

        /// The check-ins that count toward the target in the last 7 days shown, today's included: every one but a day
        /// off, a miss, a grade or mood too low to count, and an amount short of the habit's, as the details chart counts
        /// them. For a weekly total, the amounts added up.
        var progress: Double {
            counted(days.suffix(7))
        }

        /// The same for the 7 days before those, which habit details holds the last 7 days against.
        var weekBefore: Double {
            counted(days.dropLast(7).suffix(7))
        }

        /// The same for a span of the days shown, as a week of a month on habit details.
        func progress(in offsets: ClosedRange<Int>) -> Double {
            counted(days[offsets.clamped(to: 0...max(days.count - 1, 0))])
        }

        private func counted(_ days: ArraySlice<DayValues>) -> Double {
            days.reduce(0) { total, day in
                total
                    + day.reduce(0) { sum, entry in
                        sum + entry.value.reduce(0) { $0 + whatCounts.contribution(entry.key, value: $1) }
                    }
            }
        }

        /// A day before the habit's first check-in shows no mark.
        func isBeforeFirstCheckIn(_ offset: Int) -> Bool {
            guard let firstCheckInOffset else { return true }
            return offset < firstCheckInOffset
        }

        /// Whether the day has the stripes that say the habit hadn't started: a past day before its first check-in,
        /// the days it skips included, with no star to show. Today keeps its ring, or its Z's, and a day the habit was
        /// a priority keeps its star, which the stripes would fade. The last day shown is today.
        func isNotStarted(_ offset: Int) -> Bool {
            offset != days.count - 1 && cell(offset) == .beforeStart && priority(offset) == nil
        }

        func day(_ offset: Int) -> DayValues {
            days.indices.contains(offset) ? days[offset] : [:]
        }

        /// Whether a day off can be added: not next to a check-in, which would hide it, nor on a day that is one
        /// already, whether taken or the habit's inactive weekday or cooldown.
        func canTakeDayOff(_ offset: Int) -> Bool {
            day(offset).isEmpty
        }

        /// Why a day off can't be added, or nil when it can. One taken by hand comes first, since it can be removed.
        func noDayOff(_ offset: Int) -> NoDayOff? {
            if canTakeDayOff(offset) {
                return nil
            }
            if hasCheckIn(offset) {
                return .checkedIn
            }
            if skipped.contains(offset), !taken.contains(offset) {
                return .notOneOfItsDays
            }
            if let cooldown, cooldown.contains(offset), !taken.contains(offset) {
                return .coolingDown(dueAgain: cooldown.upperBound + 1)
            }
            return .taken
        }

        /// Whether the day has a check-in other than a day off.
        func hasCheckIn(_ offset: Int) -> Bool {
            day(offset).contains { type, values in type != .dayOff && !values.isEmpty }
        }

        /// What the day's stars say, or nil on a day the habit wasn't a priority. The last day shown is today. A weekday
        /// the habit skips, or a cooldown day, isn't an answer: made a priority on one, the habit is still to do.
        func priority(_ offset: Int) -> Priority? {
            guard priorities.contains(offset) else { return nil }
            guard offset == days.count - 1 else { return .past }
            return hasCheckIn(offset) || taken.contains(offset) ? .answered : .toDo
        }

        /// Whether the day's mood is too low to count, whose face is gray.
        func isLowMood(_ offset: Int) -> Bool {
            cell(offset).isLowMood(whatCounts)
        }

        /// Today's ring, or nil once today has its answer. For the day drawn as today is, which on Current Focus can be
        /// yesterday.
        func ring(_ offset: Int) -> TodayRing? {
            TodayRing(tap, cell: cell(offset))
        }

        /// What VoiceOver says a tap on that day does.
        func tapHint(_ offset: Int) -> String {
            tap.hint(isAnswered: hasCheckIn(offset))
        }

        /// A habit whose type changed can have several types on one day; the first of these wins.
        func cell(_ offset: Int) -> Cell {
            let day = day(offset)
            if let done = day[.success], !done.isEmpty {
                return .done(done.count)
            }
            if let values = day[.successOrFailure], !values.isEmpty {
                let passes = values.count { $0 == "✅" }
                return passes > 0 ? .done(passes) : .missed(values.count { $0 == "❌" })
            }
            if let value = day[.sentimentEmoji]?.last {
                return .mood(value ?? "")
            }
            if let value = day[.letterGrade]?.last {
                return .grade(value ?? "")
            }
            if let value = day[.number]?.last {
                return .number(Amount.read(value) ?? 0, unit: whatCounts.number?.unit)
            }
            if day[.dayOff] != nil {
                return .dayOff
            }
            return isBeforeFirstCheckIn(offset) ? .beforeStart : .empty
        }
    }

    let dayCount: Int
    /// How many habits are left on the last day shown, which is today, as Current Focus counts them: active that
    /// weekday, with nothing recorded, not even a day off, and out of their cooldown.
    let leftToday: Int
    private let rows: [PersistentIdentifier: Row]

    static let empty = GridReport(dayCount: 0, leftToday: 0, rows: [:])

    private init(dayCount: Int, leftToday: Int, rows: [PersistentIdentifier: Row]) {
        self.dayCount = dayCount
        self.leftToday = leftToday
        self.rows = rows
    }

    func row(for habit: Habit) -> Row {
        rows[habit.persistentModelID]
            ?? Row(
                days: Array(repeating: [:], count: dayCount), firstCheckInOffset: nil, picture: habit.picture,
                isNew: habit.firstCheckInDay == nil, tap: TapOnToday(habit))
    }

    /// - Parameters:
    ///   - checkIns: the check-ins from `startDate` on. Each day's values keep the order given; the grid fetches them
    ///     newest first.
    ///   - firstDay: the first day shown.
    init(habits: [Habit], checkIns: [CheckIn], firstDay: Day, dayCount: Int) {
        self.dayCount = dayCount
        func offset(of day: Day) -> Int {
            firstDay.days(to: day)
        }

        var rows: [PersistentIdentifier: Row] = [:]
        var lastCheckInOffsets: [PersistentIdentifier: Int] = [:]
        for habit in habits {
            rows[habit.persistentModelID] = Row(
                days: Array(repeating: [:], count: dayCount),
                firstCheckInOffset: habit.firstCheckInDay.map(offset(of:)),
                whatCounts: habit.whatCounts,
                priorities: Set(habit.priorityDays.map(offset(of:)).filter((0..<dayCount).contains)),
                picture: habit.picture,
                isNew: habit.firstCheckInDay == nil,
                tap: TapOnToday(habit)
            )
        }

        for checkIn in checkIns {
            let habitID = checkIn.habit.persistentModelID
            guard rows[habitID] != nil else { continue }
            let dayOffset = offset(of: checkIn.day)
            if checkIn.type != .dayOff {
                lastCheckInOffsets[habitID] = max(lastCheckInOffsets[habitID] ?? dayOffset, dayOffset)
            }
            if (0..<dayCount).contains(dayOffset) {
                rows[habitID]!.days[dayOffset][checkIn.type, default: []].append(checkIn.value)
                if checkIn.type == .dayOff {
                    rows[habitID]!.taken.insert(dayOffset)
                }
            }
        }

        let startWeekday = DayOfWeek.convertWeekdayToOffset(firstDay.weekday)
        let today = dayCount - 1
        for habit in habits {
            guard var row = rows[habit.persistentModelID] else { continue }
            // From the day after the first check-in, the habit's inactive weekdays are days off. So is today before
            // any check-in, or it would show the ring of a habit that's due, which "left today" doesn't count.
            let firstSkippable = max(min(row.firstCheckInOffset.map { $0 + 1 } ?? today, today), 0)
            if habit.hasInactiveDaysOfWeek {
                for dayOffset in firstSkippable..<dayCount
                where !habit.isActiveOnDay(DayOfWeek.offset(addingDays: dayOffset, to: startWeekday)) {
                    row.days[dayOffset][.dayOff, default: []].append(nil)
                    row.skipped.insert(dayOffset)
                }
            }
            // So are the cooldown days after the latest check-in that isn't a day off.
            let cooldownDays = Int(habit.checkInCooldownDays ?? 0)
            if cooldownDays > 0, let lastCheckInOffset = lastCheckInOffsets[habit.persistentModelID] {
                let cooldown = (lastCheckInOffset + 1)...(lastCheckInOffset + cooldownDays)
                for dayOffset in cooldown where (0..<dayCount).contains(dayOffset) {
                    row.days[dayOffset][.dayOff, default: []].append(nil)
                }
                row.cooldown = cooldown
            }
            rows[habit.persistentModelID] = row
        }
        self.rows = rows

        // A cooldown day and a weekday the habit skips are days off in its row already.
        let todayWeekday = DayOfWeek.offset(addingDays: today, to: startWeekday)
        leftToday = habits.count { habit in
            habit.isActiveOnDay(todayWeekday) && rows[habit.persistentModelID]?.day(today).isEmpty != false
        }
    }
}
