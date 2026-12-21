import Foundation

/// A calendar day, the same day in every time zone: what the store keeps for a check-in's day, a habit's first
/// check-in, and its priority days, as "2026-12-21". Which day is today still comes from where the phone is, through
/// the calendar a screen reads it with. Always Gregorian, whatever calendar the phone shows, so the year 2026 is
/// stored as 2026. Pure values, so nonisolated: the SwiftData models, which are nonisolated, use it.
nonisolated struct Day: Hashable, Comparable, Sendable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day `date` falls on in the calendar's time zone.
    init(_ date: Date, calendar: Calendar) {
        let parts = Self.gregorian(in: calendar).dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// A day as the store keeps it, "2026-12-21", or nil when the text isn't one.
    init?(stored text: some StringProtocol) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
            (1...12).contains(month), (1...31).contains(day)
        else { return nil }
        self.init(year: year, month: month, day: day)
    }

    /// The day an instant stood for, in a store or a backup from before days were kept as text, where each was the
    /// start of the day where the phone was when it was recorded. That start is always on a quarter hour, so one is
    /// the nearest start of a day in the calendar's time zone: the day recorded, for anything recorded within 12 hours
    /// of here. Any other instant is a time of day an older build saved, and its day is the one it falls on here.
    init(recorded instant: Date, calendar: Calendar) {
        let fallsOn = Day(instant, calendar: calendar)
        guard instant.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 15 * 60) == 0 else {
            self = fallsOn
            return
        }
        let next = fallsOn.adding(days: 1)
        let sinceStart = instant.timeIntervalSince(fallsOn.start(in: calendar))
        let untilNext = next.start(in: calendar).timeIntervalSince(instant)
        self = sinceStart <= untilNext ? fallsOn : next
    }

    /// "2026-12-21": the form the store keeps, a notification's identifier holds, and that sorts by date as text.
    var stored: String {
        let year = String(year)
        return String(repeating: "0", count: max(0, 4 - year.count)) + year + "-" + (month < 10 ? "0" : "")
            + String(month) + "-" + (day < 10 ? "0" : "") + String(day)
    }

    var description: String { stored }

    /// The day's start in the calendar's time zone, for a screen that shows it or counts from it.
    func start(in calendar: Calendar) -> Date {
        let gregorian = Self.gregorian(in: calendar)
        // From noon: a day whose midnight a clock change skips still has one.
        guard let noon = gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else {
            return .distantPast
        }
        return gregorian.startOfDay(for: noon)
    }

    /// The day of the week, as a calendar numbers it: 1 is Sunday, 7 Saturday.
    var weekday: Int {
        // 1970-01-01 was a Thursday, the 5th.
        ((number + 4) % 7 + 7) % 7 + 1
    }

    /// The first day of the day's month.
    var firstOfMonth: Day { Day(year: year, month: month, day: 1) }

    /// Text that sorts before and after every stored day, for a query open at one end.
    static let beforeAll = ""
    static let afterAll = "~"

    /// The day so many days later, or earlier with a negative number.
    func adding(days: Int) -> Day {
        Day(number: number + days)
    }

    /// How many days `other` is after this one: negative when it's before.
    func days(to other: Day) -> Int {
        other.number - number
    }

    static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    // MARK: - Counting days without a calendar

    /// Days since 1970-01-01, by Howard Hinnant's `days_from_civil`, so moving and counting days needs no calendar.
    private var number: Int {
        let year = month <= 2 ? self.year - 1 : self.year
        let era = (year >= 0 ? year : year - 399) / 400
        let yearOfEra = year - era * 400
        let dayOfYear = (153 * ((month + 9) % 12) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    /// The day `number` days after 1970-01-01, by `civil_from_days`.
    private init(number: Int) {
        let shifted = number + 719_468
        let era = (shifted >= 0 ? shifted : shifted - 146_096) / 146_097
        let dayOfEra = shifted - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let shiftedMonth = (5 * dayOfYear + 2) / 153
        let month = shiftedMonth < 10 ? shiftedMonth + 3 : shiftedMonth - 9
        self.init(
            year: yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month: month,
            day: dayOfYear - (153 * shiftedMonth + 2) / 5 + 1)
    }

    private static func gregorian(in calendar: Calendar) -> Calendar {
        guard calendar.identifier != .gregorian else { return calendar }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }
}
