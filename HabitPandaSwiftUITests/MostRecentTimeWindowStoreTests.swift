import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// Finish Up's Undo puts back what was finished before. Wrapping up yesterday finishes its last window at once, so
/// going back one window from there, as Undo Last Finish does, would skip past it. The day a window was finished on
/// is the same day wherever the phone is read. The store reads and writes defaults of its own here, never the app's.
struct MostRecentTimeWindowStoreTests {
    let suite = "MostRecentTimeWindowStoreTests.\(UUID())"
    let calendar = Calendar.newYork
    let day = Calendar.newYork.day(2026, 3, 10)
    /// Three hours behind New York, so the start of a day there is 9 PM the day before here.
    let losAngeles: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }()

    func withStore(_ body: (MostRecentTimeWindowStore, UserDefaults) throws -> Void) throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(MostRecentTimeWindowStore(defaults: defaults), defaults)
    }

    @Test func undoPutsBackWhatWasFinishedBefore() throws {
        let morning = UUID()
        let evening = UUID()
        try withStore { store, _ in
            store.markCompleted(timeWindowID: morning, on: day, calendar: calendar)
            let before = store.getMostRecent(calendar: calendar)
            // Yesterday's wrap-up finishes its last window.
            store.markCompleted(timeWindowID: evening, on: day, calendar: calendar)

            store.restore(before, calendar: calendar)

            #expect(store.getMostRecent(calendar: calendar) == before)
            #expect(store.getMostRecent(calendar: calendar)?.timeWindowID == morning)
        }
    }

    @Test func undoWhenNothingWasFinishedFinishesNothing() throws {
        try withStore { store, _ in
            let before = store.getMostRecent(calendar: calendar)
            store.markCompleted(timeWindowID: UUID(), on: day, calendar: calendar)

            store.restore(before, calendar: calendar)

            #expect(before == nil)
            #expect(store.getMostRecent(calendar: calendar) == nil)
        }
    }

    /// Morning finished in New York is still finished that day after a flight to Los Angeles, and after one to Tokyo.
    @Test func aFinishedDayIsTheSameDayInAnotherTimeZone() throws {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let morning = UUID()
        try withStore { store, _ in
            store.markCompleted(timeWindowID: morning, on: day, calendar: calendar)

            #expect(store.getMostRecent(calendar: losAngeles)?.date == losAngeles.day(2026, 3, 10))
            #expect(store.getMostRecent(calendar: tokyo)?.date == tokyo.day(2026, 3, 10))
            #expect(store.getMostRecent(calendar: losAngeles)?.timeWindowID == morning)
        }
    }

    /// A build from before the day was kept as a day wrote the instant it started. It's read as the day it is where
    /// the phone is now, once, and kept as that day from then on.
    @Test func anOlderBuildsInstantIsReadOnceAndKeptAsItsDay() throws {
        let morning = UUID()
        try withStore { store, defaults in
            defaults.set(day.timeIntervalSince1970, forKey: "mrw_lastDate")
            defaults.set(morning.uuidString, forKey: "mrw_lastTimeWindowID")

            #expect(
                store.getMostRecent(calendar: calendar)
                    == MostRecentTimeWindowStore.Entry(date: day, timeWindowID: morning))

            #expect(defaults.string(forKey: "mrw_lastDay") == "2026-03-10")
            #expect(defaults.object(forKey: "mrw_lastDate") == nil)
            #expect(store.getMostRecent(calendar: losAngeles)?.date == losAngeles.day(2026, 3, 10))
        }
    }
}
