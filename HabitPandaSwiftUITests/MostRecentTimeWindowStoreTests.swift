import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// Finish Up's Undo puts back what was finished before. Wrapping up yesterday finishes its last window at once, so
/// going back one window from there, as Undo Last Finish does, would skip past it. The store reads and writes
/// defaults of its own here, never the app's.
struct MostRecentTimeWindowStoreTests {
    let suite = "MostRecentTimeWindowStoreTests.\(UUID())"
    let day = Calendar.newYork.day(2026, 3, 10)

    func withStore(_ body: (MostRecentTimeWindowStore) -> Void) throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        body(MostRecentTimeWindowStore(defaults: defaults))
    }

    @Test func undoPutsBackWhatWasFinishedBefore() throws {
        let morning = UUID()
        let evening = UUID()
        try withStore { store in
            store.markCompleted(timeWindowID: morning, on: day)
            let before = store.getMostRecent()
            // Yesterday's wrap-up finishes its last window.
            store.markCompleted(timeWindowID: evening, on: day)

            store.restore(before)

            #expect(store.getMostRecent() == before)
            #expect(store.getMostRecent()?.timeWindowID == morning)
        }
    }

    @Test func undoWhenNothingWasFinishedFinishesNothing() throws {
        try withStore { store in
            let before = store.getMostRecent()
            store.markCompleted(timeWindowID: UUID(), on: day)

            store.restore(before)

            #expect(before == nil)
            #expect(store.getMostRecent() == nil)
        }
    }
}
