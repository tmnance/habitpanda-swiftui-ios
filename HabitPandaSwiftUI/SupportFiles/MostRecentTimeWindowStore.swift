import Foundation

/// The last time of day finished in Current Focus, and the day it was finished on. The day is kept as a calendar day,
/// "2026-12-09", never as an instant: the start of a day in New York is the evening before in Los Angeles, so an
/// instant read after a flight west would be the day before.
final class MostRecentTimeWindowStore {
    static let shared = MostRecentTimeWindowStore()
    private let defaults: UserDefaults
    private let dayKey = "mrw_lastDay"
    private let idKey = "mrw_lastTimeWindowID"
    /// What builds before the day was kept as a day wrote: the instant the day started, where the phone was then.
    private let instantKey = "mrw_lastDate"

    /// The app uses `shared`; a test passes defaults of its own.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    struct Entry: Equatable {
        /// The start of the day, in the calendar it was read with.
        let date: Date
        let timeWindowID: UUID
    }

    func getMostRecent(calendar: Calendar) -> Entry? {
        guard let idString = defaults.string(forKey: idKey),
            let id = UUID(uuidString: idString)
        else { return nil }
        if let day = defaults.string(forKey: dayKey) {
            return NotificationDay.date(Substring(day), calendar: calendar).map { Entry(date: $0, timeWindowID: id) }
        }
        // An older build's instant is read where the phone is now, the best guess there is, and kept as that day.
        let instant = defaults.double(forKey: instantKey)
        guard instant != 0 else { return nil }
        let date = calendar.startOfDay(for: Date(timeIntervalSince1970: instant))
        markCompleted(timeWindowID: id, on: date, calendar: calendar)
        return Entry(date: date, timeWindowID: id)
    }

    func markCompleted(timeWindowID: UUID, on date: Date, calendar: Calendar) {
        defaults.set(NotificationDay.text(date, calendar: calendar), forKey: dayKey)
        defaults.set(timeWindowID.uuidString, forKey: idKey)
        defaults.removeObject(forKey: instantKey)
    }

    func reset() {
        defaults.removeObject(forKey: dayKey)
        defaults.removeObject(forKey: idKey)
        defaults.removeObject(forKey: instantKey)
    }

    /// Puts back what `getMostRecent(calendar:)` returned before a change, or nothing: Finish Up's Undo.
    func restore(_ entry: Entry?, calendar: Calendar) {
        if let entry {
            markCompleted(timeWindowID: entry.timeWindowID, on: entry.date, calendar: calendar)
        } else {
            reset()
        }
    }
}
