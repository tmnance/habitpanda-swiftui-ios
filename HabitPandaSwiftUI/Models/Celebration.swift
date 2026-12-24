import Foundation
import SwiftData

/// What a check-in that adds to the habit's last 7 days sets off, once: sparks out of the mark just made, a badge that
/// says what it added to the week, and the panda cheering on the message (`docs/UX.md`, The Celebration). It says which
/// check-ins have one, what the badge says, and which mark the sparks are around; the views only draw it. `FancyToast`
/// carries it, so Undo, and closing the message, take it away too, and `HabitGridModel` gives it to the one habit's row.
nonisolated struct Celebration: Equatable {
    /// Which of a day's marks was tapped. A habit's page can show today three times: in its card, among the recent
    /// days, and in the month.
    enum Place: Equatable {
        /// The grid's cell, Current Focus's ring, or today in its card on a habit's page.
        case main
        case recentDays
        case month
    }

    /// One for each check-in, so the same thing done twice is celebrated twice.
    let id = UUID()
    let habit: PersistentIdentifier
    let day: Day
    let place: Place
    /// What the check-in added to the last 7 days: 1, or for a weekly total, an amount.
    let gain: Double
    /// Whether sparks fly from the mark. Not from today's when the habit is a priority, whose own stars do.
    let hasSparks: Bool
    /// How long it waits to start, in seconds: for the day's options to slide away, when it was set off in them.
    let wait: TimeInterval

    /// How many days the week goes back, today among them.
    static let days = 7

    /// Nil when there's nothing to celebrate: when the check-in added nothing to the week, as a miss, a day off, a grade
    /// too low to count, or the same answer again, or when its day is before the last 7.
    init?(
        gain: Double, habit: PersistentIdentifier, day: Day, today: Day, place: Place = .main,
        hasOwnStars: Bool = false,
        wait: TimeInterval = 0
    ) {
        guard gain > 0, (0..<Self.days).contains(day.days(to: today)) else { return nil }
        self.habit = habit
        self.day = day
        self.place = place
        self.gain = gain
        hasSparks = !hasOwnStars
        self.wait = wait
    }

    /// "+1 this week", or for a weekly total, "+30 this week".
    var badge: String { "+\(Amount.text(gain)) this week" }

    /// The celebration for the day's mark in this place, if it's the one that was made.
    func on(_ day: Day, in place: Place) -> Celebration? {
        self.day == day && self.place == place ? self : nil
    }
}
