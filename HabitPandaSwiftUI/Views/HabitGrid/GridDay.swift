import SwiftUI

/// One of the grid's columns. Its texts and color are worked out once for all the rows.
struct GridDay: Equatable, Identifiable {
    /// Its place from the first day shown, which is how `GridReport` finds it.
    let offset: Int
    let date: Date
    let isToday: Bool
    /// Above the day's number over its column: the weekday, "Today", or the month where one starts.
    let heading: String
    /// The day of the month, over its column.
    let number: String
    /// Whether the heading is the month. The 1st has it, and the first day shown, so there's always one to scroll to.
    let namesMonth: Bool
    /// How VoiceOver says the day.
    let spoken: String
    /// The day at the top of its options: "Today, Tuesday, March 10", "Yesterday, Monday, March 9", or "Wednesday,
    /// March 4".
    let title: String
    /// The same, shortened for the accessibility text sizes: "Today, Tue, Mar 10".
    let shortTitle: String
    let background: Color

    var id: Int { offset }

    /// The days from `start` through `today`, each at the start of the day. `firstOfStrip` is the first one a strip of
    /// days shows, when the strip starts after `start`.
    static func days(from start: Date, through today: Date, calendar: Calendar, firstOfStrip: Date? = nil) -> [GridDay]
    {
        let last = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        guard last >= 0 else { return [] }
        let style = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
        return (0...last).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let isToday = offset == last
            let relative = isToday ? "Today, " : offset == last - 1 ? "Yesterday, " : ""
            let dayOfMonth = calendar.component(.day, from: date)
            let namesMonth = !isToday && (dayOfMonth == 1 || date == firstOfStrip ?? start)
            return GridDay(
                offset: offset,
                date: date,
                isToday: isToday,
                heading: isToday
                    ? "Today" : date.formatted(namesMonth ? style.month(.abbreviated) : style.weekday(.abbreviated)),
                number: dayOfMonth.formatted(),
                namesMonth: namesMonth,
                spoken: isToday ? "today" : date.formatted(.dateTime.weekday(.wide).month(.wide).day()),
                title: relative + date.formatted(style.weekday(.wide).month(.wide).day()),
                shortTitle: relative + date.formatted(style.weekday(.abbreviated).month(.abbreviated).day()),
                background: background(isToday: isToday, weekday: calendar.component(.weekday, from: date)))
        }
    }

    /// Today's column and a weekend's each have a fill of their own, from top to bottom, today's over a weekend's.
    /// Another day's shows what's behind it: the grid, or the card of a habit's recent days. `weekday` is the
    /// calendar's, with Sunday as 1.
    private static func background(isToday: Bool, weekday: Int) -> Color {
        isToday ? .todayColumn : weekday % 7 <= 1 ? .weekend : .clear
    }
}
