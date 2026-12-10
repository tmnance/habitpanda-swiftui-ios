import Foundation
import SwiftData

/// What the All Habits grid draws: for each habit, each shown day's check-ins by type, and where the habit starts.
/// Built from rows already loaded (the habits, and the check-ins from the first shown day on); it doesn't fetch.
struct GridReport {
    /// One day's check-in values by type. Days off include the habit's inactive weekdays and its cooldown days.
    typealias Day = [CheckInType: [String?]]

    struct Row {
        /// Each shown day, the first shown day first.
        var days: [Day]
        /// The shown day of the habit's first check-in: negative when it falls before the first day shown, nil when
        /// the habit has none.
        var firstCheckInOffset: Int?

        /// Days before the habit's first check-in are drawn striped.
        func isBeforeFirstCheckIn(_ offset: Int) -> Bool {
            guard let firstCheckInOffset else { return true }
            return offset < firstCheckInOffset
        }

        func day(_ offset: Int) -> Day {
            days.indices.contains(offset) ? days[offset] : [:]
        }
    }

    let dayCount: Int
    private let rows: [PersistentIdentifier: Row]

    static let empty = GridReport(dayCount: 0, rows: [:])

    private init(dayCount: Int, rows: [PersistentIdentifier: Row]) {
        self.dayCount = dayCount
        self.rows = rows
    }

    func row(for habit: Habit) -> Row {
        rows[habit.persistentModelID] ?? Row(days: Array(repeating: [:], count: dayCount), firstCheckInOffset: nil)
    }

    /// - Parameters:
    ///   - checkIns: the check-ins from `startDate` on. Each day's values keep the order given; the grid fetches them
    ///     newest first.
    ///   - startDate: the first day shown, at the start of the day.
    init(habits: [Habit], checkIns: [CheckIn], startDate: Date, dayCount: Int, calendar: Calendar) {
        self.dayCount = dayCount
        func offset(of date: Date) -> Int {
            calendar.dateComponents([.day], from: startDate, to: calendar.startOfDay(for: date)).day ?? 0
        }

        var rows: [PersistentIdentifier: Row] = [:]
        var lastCheckInOffsets: [PersistentIdentifier: Int] = [:]
        for habit in habits {
            rows[habit.persistentModelID] = Row(
                days: Array(repeating: [:], count: dayCount),
                firstCheckInOffset: habit.firstCheckInDate.map(offset(of:))
            )
        }

        for checkIn in checkIns {
            let habitID = checkIn.habit.persistentModelID
            guard rows[habitID] != nil else { continue }
            let dayOffset = offset(of: checkIn.checkInDate)
            if checkIn.type != .dayOff {
                lastCheckInOffsets[habitID] = max(lastCheckInOffsets[habitID] ?? dayOffset, dayOffset)
            }
            if (0..<dayCount).contains(dayOffset) {
                rows[habitID]!.days[dayOffset][checkIn.type, default: []].append(checkIn.value)
            }
        }

        let startWeekday = DayOfWeek.convertWeekdayToOffset(calendar.component(.weekday, from: startDate))
        for habit in habits {
            guard var row = rows[habit.persistentModelID], let firstCheckInOffset = row.firstCheckInOffset else {
                continue
            }
            // From the day after the first check-in, the habit's inactive weekdays are days off.
            let afterFirstCheckIn = max(firstCheckInOffset + 1, 0)
            if habit.hasInactiveDaysOfWeek, afterFirstCheckIn < dayCount {
                for dayOffset in afterFirstCheckIn..<dayCount
                where !habit.isActiveOnDay(DayOfWeek.offset(addingDays: dayOffset, to: startWeekday)) {
                    row.days[dayOffset][.dayOff, default: []].append(nil)
                }
            }
            // So are the cooldown days after the latest check-in that isn't a day off.
            let cooldownDays = Int(habit.checkInCooldownDays ?? 0)
            if cooldownDays > 0, let lastCheckInOffset = lastCheckInOffsets[habit.persistentModelID] {
                let cooldown = (lastCheckInOffset + 1)...(lastCheckInOffset + cooldownDays)
                for dayOffset in cooldown where (0..<dayCount).contains(dayOffset) {
                    row.days[dayOffset][.dayOff, default: []].append(nil)
                }
            }
            rows[habit.persistentModelID] = row
        }
        self.rows = rows
    }
}
