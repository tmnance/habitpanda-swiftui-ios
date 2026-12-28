import Foundation
import SwiftData

/// A time of day whose last open habit just got its answer on Current Focus: what the message says of it.
struct ClearedStop: Equatable {
    /// How one of its habits stands on the day, drawn as its row draws it.
    struct Mark: Equatable, Identifiable {
        let id: PersistentIdentifier
        let cell: GridReport.Cell
        /// The ring a habit done several times a day keeps until the day's share is done.
        let ring: TodayRing?
        let isLowMood: Bool
    }

    let name: String
    /// One for each of its habits, in their order.
    let marks: [Mark]
    /// How many of them are at their target for the last 7 days, as each one's row counts it.
    let met: Int

    /// `offset` is the day's column in the report, whose last 7 days are the ones the targets are held against.
    init(name: String, habits: [Habit], report: GridReport, offset: Int) {
        self.name = name
        marks = habits.map { habit in
            let row = report.row(for: habit)
            return Mark(
                id: habit.persistentModelID, cell: row.cell(offset), ring: row.ring(offset),
                isLowMood: row.isLowMood(offset))
        }
        met = habits.count { $0.target.isMet(by: report.row(for: $0).progress) }
    }

    /// "Afternoon Cleared"
    var title: String { "\(name) Cleared" }

    /// "2 of 3 targets met"
    var targets: String {
        "\(met) of \(marks.count) target\(marks.count == 1 ? "" : "s") met"
    }
}
