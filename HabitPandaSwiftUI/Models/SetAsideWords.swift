import Foundation

/// What the screens say about a habit that's set aside.
enum SetAsideWords {
    /// "Since December 29", with the year when it isn't this one.
    static func since(_ day: Day, today: Day, calendar: Calendar, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide).day()
        return "Since \(day.start(in: calendar).formatted(day.year == today.year ? style : style.year()))"
    }

    /// The line after the last habit: "2 Set Aside".
    static func count(_ count: Int) -> String { "\(count) Set Aside" }
}
