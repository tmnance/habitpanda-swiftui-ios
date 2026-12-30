import Foundation
import SwiftData

/// A habit's whole history for All Check-Ins, from `CheckIn.history(of:context:)`: newest first, in months.
///
/// A list tells its rows apart by ID before drawing any, and reading a check-in's ID from a batched fetch loads its
/// batch, so asking each check-in would load the whole history. `ids` comes from a query of its own, in the list's
/// order, so a row reads its check-in only when drawn, and `months` from the store's counts, which build none.
/// Nonisolated because `CheckIn`'s extension, which is nonisolated, builds it.
nonisolated struct CheckInHistory {
    /// One card: a month's check-ins, newest first.
    struct Month: Equatable, Identifiable {
        /// The month's first day.
        let first: Day
        /// Its check-ins' places in the history.
        let range: Range<Int>

        var id: Day { first }
        var count: Int { range.count }
    }

    /// A check-in's place in the history and its ID, by which the list knows its row.
    struct Row: Identifiable {
        let index: Int
        let id: PersistentIdentifier
    }

    let ids: [PersistentIdentifier]
    /// The check-ins themselves, read 50 at a time, as rows are drawn.
    let checkIns: FetchResultsCollection<CheckIn>
    let months: [Month]

    var isEmpty: Bool { ids.isEmpty }

    func rows(in month: Month) -> [Row] {
        month.range.map { Row(index: $0, id: ids[$0]) }
    }
}

/// What All Check-Ins and Delete Check-Ins say.
nonisolated enum HistoryWords {
    /// A month's heading: "December 2026".
    static func month(_ first: Day, calendar: Calendar, locale: Locale) -> String {
        first.start(in: calendar).formatted(style(calendar, locale).month(.wide).year())
    }

    /// A check-in's day: "Today", "Yesterday", or "Sat, Dec 12". Its month's heading has the year.
    static func day(_ day: Day, today: Date, calendar: Calendar, locale: Locale) -> String {
        let thisDay = Day(today, calendar: calendar)
        if day == thisDay {
            return "Today"
        }
        if day == thisDay.adding(days: -1) {
            return "Yesterday"
        }
        return day.start(in: calendar).formatted(
            style(calendar, locale).weekday(.abbreviated).month(.abbreviated).day())
    }

    /// What was recorded and when it was added: "Done, 7:05 AM", or "Done, added 2 days later at 9:12 PM". One that Apple
    /// Health made says that instead, since when it arrived says little.
    static func detail(
        name: String, day: Day, addedAt: Date, isFromHealth: Bool = false, calendar: Calendar, locale: Locale
    ) -> String {
        if isFromHealth { return "\(name), from Apple Health" }
        let time = addedAt.formatted(style(calendar, locale).hour().minute())
        let daysLater = day.days(to: Day(addedAt, calendar: calendar))
        guard daysLater > 0 else {
            return "\(name), \(time)"
        }
        return "\(name), added \(daysLater) day\(daysLater == 1 ? "" : "s") later at \(time)"
    }

    /// The chosen day, as Delete Check-Ins repeats it under the calendar: "November 14", with its year when it isn't
    /// this year's.
    static func date(_ date: Date, today: Date, calendar: Calendar, locale: Locale) -> String {
        let isThisYear = calendar.component(.year, from: date) == calendar.component(.year, from: today)
        let format = style(calendar, locale).month(.wide).day()
        return date.formatted(isThisYear ? format : format.year())
    }

    /// What Delete Check-Ins will delete, and how many stay.
    static func deleteNote(_ deletion: CheckInDeletion, today: Date, calendar: Calendar, locale: Locale) -> String {
        guard let lastDay = deletion.lastDay else {
            return "Every check-in, \(deletion.deleting) in all. None stay."
        }
        let through =
            "Everything through \(date(lastDay.start(in: calendar), today: today, calendar: calendar, locale: locale))"
        switch deletion.staying {
        case 0: return "\(through), that day included, which is all of them."
        case 1: return "\(through), that day included. The 1 after it stays."
        default: return "\(through), that day included. The \(deletion.staying) after it stay."
        }
    }

    /// Delete Check-Ins' button: "Delete 263 Check-Ins", or "Nothing to Delete" through a day before the first.
    static func deleteButton(_ deletion: CheckInDeletion) -> String {
        deletion.deleting == 0 ? "Nothing to Delete" : "Delete \(checkIns(deletion.deleting))"
    }

    /// The question Delete Check-Ins asks last, with the number in it.
    static func deleteQuestion(_ deletion: CheckInDeletion) -> String {
        deletion.staying == 0 && deletion.deleting > 1
            ? "Delete All \(checkIns(deletion.deleting))?" : "Delete \(checkIns(deletion.deleting))?"
    }

    /// What the question says stays: "The 21 after November 14 stay. It can't be undone."
    static func deleteQuestionMessage(_ deletion: CheckInDeletion, today: Date, calendar: Calendar, locale: Locale)
        -> String
    {
        let undone = "It can't be undone."
        guard let lastDay = deletion.lastDay, deletion.staying > 0 else {
            return "None stay. \(undone)"
        }
        let after = date(lastDay.start(in: calendar), today: today, calendar: calendar, locale: locale)
        return deletion.staying == 1
            ? "The 1 after \(after) stays. \(undone)" : "The \(deletion.staying) after \(after) stay. \(undone)"
    }

    /// "263 Check-Ins", or "1 Check-In".
    private static func checkIns(_ count: Int) -> String {
        "\(count) Check-In\(count == 1 ? "" : "s")"
    }

    private static func style(_ calendar: Calendar, _ locale: Locale) -> Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }
}

/// What Delete Check-Ins would delete: every check-in, or those through a day, that day included, counted by
/// calendar day from the history's days (`CheckIn.days(of:context:)`), as `Habit.removeCheckIns` deletes.
nonisolated struct CheckInDeletion: Equatable {
    /// The last day deleted, or nil for every check-in.
    let lastDay: Day?
    let deleting: Int
    let staying: Int

    /// `lastDay` is the day the calendar chose, at its start.
    init(days: [Day], through lastDay: Date?, calendar: Calendar) {
        self.lastDay = lastDay.map { Day($0, calendar: calendar) }
        deleting = self.lastDay.map { days.count(through: $0) } ?? days.count
        staying = days.count - deleting
    }

    /// The days the calendar offers, from `days`, which run newest first: from the first check-in's day through
    /// today, or through the newest check-in's day when that's later. The sheet starts on the first, which deletes
    /// the least.
    static func choosableDays(_ days: [Day], today: Date, calendar: Calendar) -> ClosedRange<Date> {
        let thisDay = Day(today, calendar: calendar)
        let first = days.last ?? thisDay
        let newest = max(days.first ?? thisDay, thisDay)
        return min(first, newest).start(in: calendar)...newest.start(in: calendar)
    }
}
