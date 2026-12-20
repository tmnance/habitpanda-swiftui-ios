import Foundation

/// The calendar month that By Month shows on habit details, as whole weeks: the first and the last often hold a few
/// days of the months beside it, so each week's count is a whole week's. Weeks start on the calendar's first weekday,
/// the iPhone's own setting.
struct HabitMonth: Equatable {
    struct Day: Equatable, Identifiable {
        let date: Date
        /// The day of the month.
        let number: String
        let isInMonth: Bool
        /// Its place among the days the habit's row holds, or nil after today.
        let offset: Int?

        var id: Date { date }
    }

    struct Week: Equatable, Identifiable {
        let days: [Day]
        /// How many check-ins count toward the target, or for a weekly total the week's amounts added up, or nil for a
        /// week with none of the habit's days: one after today, or before its first check-in.
        let count: Double?

        var id: Date { days[0].date }
        var start: Date { days[0].date }
        var end: Date { days[days.count - 1].date }
    }

    /// The start of its first day.
    let start: Date

    init(containing day: Date, calendar: Calendar) {
        start = calendar.dateInterval(of: .month, for: day)?.start ?? calendar.startOfDay(for: day)
    }

    // MARK: - Going through the months

    func earlier(calendar: Calendar) -> HabitMonth { moved(by: -1, calendar: calendar) }
    func later(calendar: Calendar) -> HabitMonth { moved(by: 1, calendar: calendar) }

    private func moved(by months: Int, calendar: Calendar) -> HabitMonth {
        HabitMonth(
            containing: calendar.date(byAdding: .month, value: months, to: start) ?? start, calendar: calendar)
    }

    /// Back as far as the month of the first check-in.
    func canGoEarlier(firstCheckIn: Date?) -> Bool {
        firstCheckIn.map { $0 < start } ?? false
    }

    /// Forward as far as the month of today.
    func canGoLater(today: Date, calendar: Calendar) -> Bool {
        later(calendar: calendar).start <= today
    }

    // MARK: - What it shows

    /// The first day of its first week, which is where the habit's check-ins are read from.
    func firstDay(calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfMonth, for: start)?.start ?? start
    }

    /// Its weeks, the earliest first: every week with a day of the month in it, after today too.
    /// - Parameters:
    ///   - row: the habit's row, whose days start at `rowStart` and end today.
    ///   - rowStart: on or before `firstDay(calendar:)`.
    func weeks(row: GridReport.Row, rowStart: Date, calendar: Calendar) -> [Week] {
        let end = later(calendar: calendar).start
        let firstDay = firstDay(calendar: calendar)
        let firstOffset = calendar.dateComponents([.day], from: rowStart, to: firstDay).day ?? 0
        return (0..<6).compactMap { week in
            let days = (week * 7..<week * 7 + 7).compactMap { index -> Day? in
                guard let date = calendar.date(byAdding: .day, value: index, to: firstDay) else { return nil }
                let offset = firstOffset + index
                return Day(
                    date: date, number: calendar.component(.day, from: date).formatted(),
                    isInMonth: date >= start && date < end, offset: row.days.indices.contains(offset) ? offset : nil)
            }
            guard days.count == 7, days[0].date < end else { return nil }
            let offsets = days.compactMap(\.offset)
            guard let first = offsets.first, let last = offsets.last, !row.isBeforeFirstCheckIn(last) else {
                return Week(days: days, count: nil)
            }
            return Week(days: days, count: row.progress(in: first...last))
        }
    }

    // MARK: - Words

    /// "December 2026".
    func title(calendar: Calendar, locale: Locale) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        return start.formatted(style.month(.wide).year())
    }

    /// Over the columns, from the calendar's first weekday: "S", "M", "T".
    static func weekdayLetters(calendar: Calendar) -> [String] {
        let letters = calendar.veryShortStandaloneWeekdaySymbols
        return letters.indices.map { letters[($0 + calendar.firstWeekday - 1) % letters.count] }
    }

    /// "This week", or "Dec 6 to 12".
    static func name(of week: Week, today: Date, calendar: Calendar, locale: Locale) -> String {
        if week.start <= today, today <= week.end {
            return "This week"
        }
        return ChartWords.range(
            ChartRange(start: week.start, end: week.end), today: today, calendar: calendar, locale: locale)
    }

    /// Under the weeks: "The target is 5 a week, B or better.", or "The target is 100 pages a week."
    static func footer(target: HabitTarget) -> String {
        "The target is \(target.perWeekWithWhatCounts)."
    }
}
