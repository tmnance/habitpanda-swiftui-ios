import SwiftUI

/// One of the grid's columns. Its texts and fill are worked out once for all the rows.
struct GridDay: Equatable, Identifiable {
    /// Its place from the first day shown, which is how `GridReport` finds it.
    let offset: Int
    /// The day, which is what its check-ins are on, and its start, in the calendar its days were made with.
    let day: Day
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
    let fill: Fill

    /// What fills a column from top to bottom, under its marks and through its date. Today's is today's whatever the
    /// weekday. A weekend's is the weekend's, and Tuesday's and Thursday's are shaded, so a row's cells line up with
    /// their dates without lines between them. The other days show what's behind them: the grid, or the card of a
    /// habit's recent days.
    enum Fill: Equatable {
        case today, weekend, shaded, plain

        /// `weekday` is the calendar's, with Sunday as 1.
        init(isToday: Bool, weekday: Int) {
            self =
                switch (isToday, weekday) {
                case (true, _): .today
                case (false, 1), (false, 7): .weekend
                case (false, 3), (false, 5): .shaded
                default: .plain
                }
        }

        var color: Color {
            switch self {
            case .today: .todayColumn
            case .weekend: .weekend
            case .shaded: .shadedDay
            case .plain: .clear
            }
        }
    }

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
                day: Day(date, calendar: calendar),
                date: date,
                isToday: isToday,
                heading: isToday
                    ? "Today" : date.formatted(namesMonth ? style.month(.abbreviated) : style.weekday(.abbreviated)),
                number: dayOfMonth.formatted(),
                namesMonth: namesMonth,
                spoken: isToday ? "today" : date.formatted(.dateTime.weekday(.wide).month(.wide).day()),
                title: relative + date.formatted(style.weekday(.wide).month(.wide).day()),
                shortTitle: relative + date.formatted(style.weekday(.abbreviated).month(.abbreviated).day()),
                fill: Fill(isToday: isToday, weekday: calendar.component(.weekday, from: date)))
        }
    }
}

/// The columns' fills, drawn once behind a strip of days: behind every row on the grid, so they run through each
/// habit's line, and behind a habit's recent days on details.
struct GridColumnFills: View {
    let days: [GridDay]
    let metrics: GridMetrics

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                // A rectangle by name: a plain color takes the rounded shape of the card it's on.
                Rectangle()
                    .fill(day.fill.color)
                    .frame(width: metrics.cellWidth)
            }
        }
        .accessibilityHidden(true)
    }
}
