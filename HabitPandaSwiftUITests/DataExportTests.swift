import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// Admin's export, the owner's way to copy their data out. It reads check-ins with one fetch, not through each
/// habit's relationship, which the SwiftData schema doesn't have.
@Suite struct DataExportTests {
    let store = TestStore()
    let calendar = Calendar.newYork
    let day = Calendar.newYork.day(2026, 3, 10)

    @Test func eachHabitCarriesItsOwnCheckInsOldestFirst() throws {
        let second = store.makeHabit(name: "Second")
        second.order = 1
        let first = store.makeHabit(name: "First")
        first.order = 0
        let empty = store.makeHabit(name: "Empty")
        empty.order = 2
        let late = store.makeCheckIn(for: first, on: calendar.adding(days: 1, to: day), type: .success, value: nil)
        let early = store.makeCheckIn(for: first, on: day, type: .success, value: nil)
        let other = store.makeCheckIn(for: second, on: day, type: .dayOff, value: nil)
        try store.save()

        let export = try DataExport.habits(context: store.context)

        #expect(export.map(\.name) == ["First", "Second", "Empty"])
        #expect(export[0].checkIns.map(\.uuid) == [early, late].map { $0.uuid!.uuidString })
        #expect(export[1].checkIns.map(\.uuid) == [other.uuid!.uuidString])
        #expect(export[2].checkIns.isEmpty)
    }
}
