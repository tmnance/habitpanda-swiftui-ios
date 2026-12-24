import Foundation

/// What habit details says about today, and the buttons it offers, from the habit's row on its own grid.
struct TodayStatus: Equatable {
    enum Buttons: Equatable {
        /// Check In and Day Options: a plain habit's, until today is done for one that's done or not, and a pass or
        /// fail habit's until today has its answer.
        case checkInAndDayOptions
        /// Remove Check-In, which takes today's check-in back, and Day Options: a done-or-not habit's once today is done.
        case removeAndDayOptions
        /// Change alone, which opens the day's options: a pass or fail habit's once today has its answer.
        case change
        /// A grade or mood habit's five values in a row, today's marked, with Day Options under them.
        case values
        /// A number habit's quick amounts in a row, today's marked, then Other Amount, or Enter Amount without any,
        /// and Day Options.
        case amounts
    }

    /// "Nothing yet today", "Done today", "Done 2 times today", "Missed today", "Graded B today", "Good today", "7.5
    /// hours today", or "Day off today".
    let words: String
    /// Under the words: why today is a day off (taken, not one of the habit's days, or cooling down), or that today's
    /// grade, mood, or amount is saved but doesn't count, and what counts.
    let why: String?
    /// Today's grade or mood, marked among the values, or its amount, as stored, marked among the quick amounts.
    let answer: String?
    let buttons: Buttons
}

extension TodayStatus {
    init(habit: Habit, row: GridReport.Row, today: GridDay, calendar: Calendar) {
        let type = habit.checkInType
        let cell = row.cell(today.offset)
        switch cell {
        case .grade(let value), .mood(let value):
            answer = value.isEmpty ? nil : value
        case .number(let amount, _):
            answer = Amount.stored(amount)
        default:
            answer = nil
        }
        switch cell {
        case .done(let count):
            words = count > 1 ? "Done \(count) times today" : "Done today"
        case .missed:
            words = "Missed today"
        case .grade(let letter):
            words = letter.isEmpty ? "Done today" : "Graded \(letter) today"
        case .mood(let emoji):
            words = "\(CheckInType.moodWords[emoji] ?? "Done") today"
        case .number(let amount, let unit):
            words = "\(Amount.text(amount, unit: unit)) today"
        case .dayOff:
            words = "Day off today"
        case .empty, .beforeStart:
            words = "Nothing yet today"
        }
        if cell == .dayOff {
            why = row.noDayOff(today.offset)?.sentence(
                offset: today.offset, date: today.date, isToday: true, calendar: calendar)
        } else if let answer, !row.whatCounts.counts(type, value: answer) {
            why = row.whatCounts.savedOnly
        } else {
            why = nil
        }
        if type.asksForValue {
            buttons = .values
        } else if type == .number {
            buttons = .amounts
        } else if type == .successOrFailure, row.hasCheckIn(today.offset) {
            buttons = .change
        } else if habit.isDoneOrNot, row.hasCheckIn(today.offset) {
            buttons = .removeAndDayOptions
        } else {
            buttons = .checkInAndDayOptions
        }
    }
}

enum HabitDetailsWords {
    /// What the question before deleting a habit says goes with it: "This also deletes its 284 check-ins and 2
    /// reminders. It can't be undone."
    static func deleteMessage(checkIns: Int, reminders: Int) -> String {
        var parts: [String] = []
        if checkIns > 0 {
            parts.append("\(checkIns) check-in\(checkIns == 1 ? "" : "s")")
        }
        if reminders > 0 {
            parts.append("\(reminders) reminder\(reminders == 1 ? "" : "s")")
        }
        let undone = "It can't be undone."
        return parts.isEmpty ? undone : "This also deletes its \(parts.joined(separator: " and ")). \(undone)"
    }
}
