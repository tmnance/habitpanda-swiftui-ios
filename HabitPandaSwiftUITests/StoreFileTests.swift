import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A store file as the app makes one, written by the test into a folder of its own: the indexes it gets and a write
/// that lasts across a reopen. `StoreMigrationTests` writes one at the version before the same way, so no store file is
/// kept in the repo.
@Suite struct StoreFileTests {
    let url = FileManager.default.temporaryDirectory.appending(
        path: "StoreFiles/\(UUID().uuidString)/HabitPandaSwiftUI.sqlite")

    /// Both indexes the grid's and All Check-Ins' fetches use, as their columns in the file.
    @Test func checkInsHaveBothIndexes() throws {
        do {
            let container = try ModelContainer.habitPanda(url: url)
            let context = container.mainContext
            let habit = Habit(name: "Read", createdAt: Date(timeIntervalSinceReferenceDate: 0))
            context.insert(habit)
            try habit.addCheckIn(on: Day(2026, 3, 10), context: context)
        }

        let indexes = try StoreFile(url: url).checkInIndexColumns()

        #expect(indexes.contains(["ZHABIT", "ZDAYRAW"]))
        #expect(indexes.contains(["ZDAYRAW"]))
    }

    /// The migration's test compares these, so none of a value may be left out.
    @Test func aFilesValuesAreReadWhole() throws {
        do { _ = try ModelContainer.habitPanda(url: url) }
        let rows = try StoreFile(url: url).rows(
            "SELECT x'41004200' AS blob, x'' AS empty, 0.1 + 0.2 AS number, 7 AS whole, 'a' AS text, NULL AS gone")
        #expect(
            rows == [["blob": "41004200", "empty": "", "number": "0.30000000000000004", "whole": "7", "text": "a"]])
    }

    /// What's saved is there when the store opens again, with its day.
    @Test func writesLastAcrossAReopen() throws {
        do {
            let container = try ModelContainer.habitPanda(url: url)
            let context = container.mainContext
            let habit = Habit(name: "Read", createdAt: Date(timeIntervalSinceReferenceDate: 0))
            context.insert(habit)
            try habit.addCheckIn(on: Day(2026, 3, 10), context: context)
            try habit.setPriority(true, on: Day(2026, 3, 10), context: context)
            habit.picture = "📖"
            try context.saveAction()
        }

        let container = try ModelContainer.habitPanda(url: url)
        let habit = try #require(try Habit.getAll(context: container.mainContext).first)
        let checkIns = try container.mainContext.fetch(FetchDescriptor<CheckIn>())
        #expect(checkIns.map(\.day) == [Day(2026, 3, 10)])
        #expect(habit.firstCheckInDay == Day(2026, 3, 10))
        #expect(habit.priorityDays == [Day(2026, 3, 10)])
        #expect(habit.picture == "📖")
    }
}
