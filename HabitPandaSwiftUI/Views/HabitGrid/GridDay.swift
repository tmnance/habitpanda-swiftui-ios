import SwiftUI

/// One of the grid's columns. Its texts and color are worked out once for all the rows.
struct GridDay: Equatable, Identifiable {
    /// Its place from the first day shown, which is how `GridReport` finds it.
    let offset: Int
    let date: Date
    let isToday: Bool
    let header: String
    /// How VoiceOver says the day.
    let spoken: String
    let background: Color

    var id: Int { offset }

    private static let headerFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = .current
        df.dateFormat = "EEE'\n'M'/'d"
        return df
    }()

    /// The days from `start` through `today`, each at the start of the day.
    static func days(from start: Date, through today: Date, calendar: Calendar) -> [GridDay] {
        let last = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        guard last >= 0 else { return [] }
        return (0...last).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let isToday = offset == last
            return GridDay(
                offset: offset,
                date: date,
                isToday: isToday,
                header: headerFormatter.string(from: date),
                spoken: isToday ? "today" : date.formatted(.dateTime.weekday(.wide).month(.wide).day()),
                background: background(weekday: calendar.component(.weekday, from: date)))
        }
    }

    /// Weekends share a color, and weekdays alternate two. `weekday` is the calendar's, with Sunday as 1.
    private static func background(weekday: Int) -> Color {
        let afterSaturday = weekday % 7
        if afterSaturday <= 1 {
            return Constants.Colors.listWeekendBg
        }
        return afterSaturday % 2 == 1 ? Constants.Colors.listWeekdayBg1 : Constants.Colors.listWeekdayBg2
    }
}
