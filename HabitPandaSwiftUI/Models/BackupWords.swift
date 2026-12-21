import Foundation

/// What Settings and Backup say about the copies.
enum BackupWords {
    /// When the last copy was made, at the end of Settings' Backup row: "Dec 12", with the year when it isn't this
    /// year's, or "None yet".
    static func lastCopy(_ date: Date?, now: Date, calendar: Calendar, locale: Locale) -> String {
        guard let date else { return "None yet" }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day()
        return date.formatted(calendar.isDate(date, equalTo: now, toGranularity: .year) ? style : style.year())
    }

    /// Under that row.
    static func lastCopyNote(_ date: Date?) -> String {
        date == nil
            ? "Nothing is backed up yet. A copy is made only when you ask." : "The date of your last copy."
    }

    /// What a backup holds: "10 habits and 2,357 check-ins".
    static func holdings(_ backup: Backup, locale: Locale) -> String {
        "\(count(backup.habits.count, "habit", locale)) and \(count(backup.checkInCount, "check-in", locale))"
    }

    /// What a restore asks: what the copy holds, what's lost, and what's kept.
    static func restoreQuestion(_ backup: Backup, calendar: Calendar, locale: Locale) -> String {
        var holds = "It holds \(holdings(backup, locale: locale))"
        if let last = backup.habits.flatMap(\.checkIns).compactMap(\.day).max() {
            let style = Date.FormatStyle(
                date: .abbreviated, time: .omitted, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            holds += ", the last on \(last.start(in: calendar).formatted(style))"
        }
        return "\(holds). Everything in the app now is replaced. What's here now is kept first, as "
            + "\(Backup.beforeRestore)."
    }

    private static func count(_ number: Int, _ noun: String, _ locale: Locale) -> String {
        "\(number.formatted(.number.locale(locale))) \(noun)\(number == 1 ? "" : "s")"
    }
}
