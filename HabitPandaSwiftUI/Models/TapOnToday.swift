import Foundation

/// What a tap on today does for a habit, by how it's tracked. Today's ring says it in a mark or a few letters, and
/// VoiceOver in words. `HabitGridModel.tap` is what does it.
enum TapOnToday: Hashable {
    /// A plain habit aiming at 7 a week or fewer: a tap checks in, and the next one takes it back.
    case doneOrNot
    /// A plain habit aiming above 7: each tap adds a check-in. `share` is how many a day its target asks for.
    case addsUp(share: Int)
    /// A tap records a pass, and once the day has its answer, opens the day's options.
    case passOrFail
    /// A tap opens the day's options, on the grades, the moods, or the amounts.
    case grade
    case mood
    case number(unit: String?)

    init(_ habit: Habit) {
        self =
            switch habit.checkInType {
            case .successOrFailure: .passOrFail
            case .letterGrade: .grade
            case .sentimentEmoji: .mood
            case .number: .number(unit: habit.unit)
            case .success, .dayOff:
                habit.isDoneOrNot ? .doneOrNot : .addsUp(share: ReminderSchedule.dailyShare(of: habit))
            }
    }

    /// What VoiceOver says a tap does, as the hint on today. `isAnswered` is whether today has a check-in.
    func hint(isAnswered: Bool) -> String {
        switch self {
        case .doneOrNot: isAnswered ? "Takes the check-in back" : "Checks in"
        case .addsUp: isAnswered ? "Checks in again" : "Checks in"
        case .passOrFail: isAnswered ? "Opens the day's options" : "Checks in"
        case .grade: "Opens the grades"
        case .mood: "Opens the moods"
        case .number: "Opens the amounts"
        }
    }

    /// What's inside the ring.
    fileprivate var says: TodayRing.Says {
        switch self {
        case .doneOrNot, .passOrFail: .check
        case .addsUp: .letters("+1")
        case .grade: .letters("A–F")
        case .mood: .face
        case .number(let unit): .letters(Self.short(unit))
        }
    }

    /// A unit that fits in the ring: minutes and hours by their short names, any other of three characters or fewer as
    /// it is, and "#" for a longer one, or none.
    private static func short(_ unit: String?) -> String {
        let unit = (unit ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        switch unit.lowercased() {
        case "min", "mins", "minute", "minutes": return "min"
        case "hr", "hrs", "hour", "hours": return "hr"
        default: return (1...3).contains(unit.count) ? unit : "#"
        }
    }
}

/// Today's ring, on a day that's still open: what it says inside, and how much of the day's share is done.
struct TodayRing: Hashable {
    enum Says: Hashable {
        /// A faint check, the mark a tap leaves.
        case check
        /// "+1", "A–F", or a number's unit.
        case letters(String)
        /// A small face, for the moods.
        case face
    }

    let says: Says
    /// The check-ins the day has and how many it asks for, for a habit done several times a day.
    let done: Int
    let share: Int

    /// Some of the day's share is done, so the ring is part filled.
    var isPartDone: Bool { done > 0 }

    /// The ring for a day as the grid draws it, or nil once the day has its answer, a day off among them. A habit done
    /// several times a day keeps its ring until the day's share is done.
    init?(_ tap: TapOnToday, cell: GridReport.Cell) {
        switch cell {
        case .empty, .beforeStart:
            done = 0
        case .done(let count):
            guard case .addsUp(let share) = tap, count < share else { return nil }
            done = count
        case .missed, .grade, .mood, .number, .dayOff:
            return nil
        }
        says = tap.says
        if case .addsUp(let share) = tap {
            self.share = share
        } else {
            share = 1
        }
    }
}
