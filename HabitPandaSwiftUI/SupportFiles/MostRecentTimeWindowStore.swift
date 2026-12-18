import Foundation

final class MostRecentTimeWindowStore {
    static let shared = MostRecentTimeWindowStore()
    private let defaults: UserDefaults
    private let dateKey = "mrw_lastDate"
    private let idKey = "mrw_lastTimeWindowID"

    /// The app uses `shared`; a test passes defaults of its own.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    struct Entry: Equatable {
        let date: Date
        let timeWindowID: UUID
    }

    func getMostRecent() -> Entry? {
        guard let idString = defaults.string(forKey: idKey),
            let id = UUID(uuidString: idString)
        else { return nil }
        let timeInterval = defaults.double(forKey: dateKey)
        guard timeInterval != 0 else { return nil }
        let date = Date(timeIntervalSince1970: timeInterval).stripTime()
        return Entry(date: date, timeWindowID: id)
    }

    func markCompleted(timeWindowID: UUID, on date: Date) {
        defaults.set(date.stripTime().timeIntervalSince1970, forKey: dateKey)
        defaults.set(timeWindowID.uuidString, forKey: idKey)
    }

    func reset() {
        defaults.removeObject(forKey: dateKey)
        defaults.removeObject(forKey: idKey)
    }

    /// Puts back what `getMostRecent()` returned before a change, or nothing: Finish Up's Undo.
    func restore(_ entry: Entry?) {
        if let entry {
            markCompleted(timeWindowID: entry.timeWindowID, on: entry.date)
        } else {
            reset()
        }
    }
}
