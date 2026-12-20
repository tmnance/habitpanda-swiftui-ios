import Foundation
import SwiftData
import Testing

@testable import HabitPandaSwiftUI

/// A capture is read days later, away from the phone, so the comment and the app's state must be in it. The note's
/// tests are WorkoutPanda's, where the capture comes from.
@Suite struct FeedbackTests {
    /// 2026-12-26 17:46:40 GMT, plus the given seconds.
    func at(_ seconds: Double) -> Date { Date(timeIntervalSinceReferenceDate: 820_000_000 + seconds) }

    @Test func aCaptureIsAPictureAndANoteUnderOneStamp() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "hp-feedback-\(UUID().uuidString)")
        #expect(FeedbackNote.count(in: folder) == 0)

        let stamp = try FeedbackNote.save(
            comment: "  The grid hides today's check-in\n", context: "## Screen\nAll Habits tab",
            picture: Data([1, 2, 3]),
            at: at(0), timeZone: .gmt, in: folder)

        #expect(stamp == "2026-12-26T174640")
        #expect(try Data(contentsOf: folder.appending(path: "\(stamp).png")) == Data([1, 2, 3]))
        #expect(
            try String(contentsOf: folder.appending(path: "\(stamp).md"), encoding: .utf8)
                == "# 2026-12-26T174640\n\nThe grid hides today's check-in\n\n## Screen\nAll Habits tab\n")
        #expect(FeedbackNote.count(in: folder) == 1)

        // A picture alone still says something: an empty comment is kept, and says that it is empty.
        let second = try FeedbackNote.save(
            comment: " ", context: "", picture: Data(), at: at(61), timeZone: .gmt, in: folder)
        let note = try String(contentsOf: folder.appending(path: "\(second).md"), encoding: .utf8)
        #expect(note.contains("(no comment)"))
        #expect(FeedbackNote.count(in: folder) == 2)
    }

    @Test func aCaptureCanLeaveItsPictureOut() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "hp-feedback-\(UUID().uuidString)")

        let stamp = try FeedbackNote.save(
            comment: "Undo should come back", context: "## Screen\nCurrent Focus tab", picture: nil, at: at(0),
            timeZone: .gmt, in: folder)

        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "\(stamp).png").path()))
        #expect(FeedbackNote.count(in: folder) == 1)
        #expect(FeedbackNote.saved(in: folder).map(\.comment) == ["Undo should come back"])
        FeedbackNote.remove(stamp: stamp, in: folder)
        #expect(FeedbackNote.count(in: folder) == 0)
    }

    @Test func anEarlierCaptureCanBeRewordedOrRemovedAndKeepsWhatItRecorded() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "hp-feedback-\(UUID().uuidString)")
        #expect(FeedbackNote.saved(in: folder).isEmpty)
        let context = "## Screen\nAll Habits tab\n\n## Data\n4 habits"
        let first = try FeedbackNote.save(
            comment: "Stripes run too long\n\nThey pass the first check-in", context: context, picture: Data([1]),
            at: at(0), timeZone: .gmt, in: folder)
        let second = try FeedbackNote.save(
            comment: "", context: context, picture: Data([2]), at: at(61), timeZone: .gmt, in: folder)

        // Newest first. A comment keeps its own blank lines, and an empty one reads as empty.
        #expect(
            FeedbackNote.saved(in: folder) == [
                .init(stamp: second, comment: ""),
                .init(stamp: first, comment: "Stripes run too long\n\nThey pass the first check-in"),
            ])

        try FeedbackNote.setComment(" Stripes stop at the first check-in after all ", stamp: first, in: folder)
        #expect(
            try String(contentsOf: folder.appending(path: "\(first).md"), encoding: .utf8)
                == "# \(first)\n\nStripes stop at the first check-in after all\n\n\(context)\n")
        #expect(try Data(contentsOf: folder.appending(path: "\(first).png")) == Data([1]))
        try FeedbackNote.setComment("Now it has one", stamp: second, in: folder)
        #expect(FeedbackNote.saved(in: folder).first == .init(stamp: second, comment: "Now it has one"))

        FeedbackNote.remove(stamp: first, in: folder)
        #expect(FeedbackNote.saved(in: folder).map(\.stamp) == [second])
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "\(first).png").path()))
        #expect(throws: (any Error).self) { try FeedbackNote.setComment("gone", stamp: first, in: folder) }
    }

    /// Apart from the owner's own swipe, the Mac's receipt is the only thing that deletes a capture, so it is
    /// held to the letter.
    @Test func onlyWhatTheReceiptNamesAtItsSizeIsRemoved() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "hp-feedback-\(UUID().uuidString)")
        let pulled = try FeedbackNote.save(
            comment: "Pulled", context: "", picture: Data([1, 2, 3]), at: at(0), timeZone: .gmt, in: folder)
        let changed = try FeedbackNote.save(
            comment: "Changed since", context: "", picture: Data([1, 2, 3, 4]), at: at(60), timeZone: .gmt, in: folder)
        let new = try FeedbackNote.save(
            comment: "Made during the copy", context: "", picture: Data([9]), at: at(120), timeZone: .gmt, in: folder)
        let outside = folder.deletingLastPathComponent().appending(path: "hp-outside-\(UUID().uuidString).md")
        try Data([7]).write(to: outside)
        func size(_ name: String) throws -> Int {
            try #require(try folder.appending(path: name).resourceValues(forKeys: [.fileSizeKey]).fileSize)
        }
        let lines = [
            "\(pulled).png\t3", "\(pulled).md\t\(try size("\(pulled).md"))",
            "\(changed).png\t3",  // four bytes on the phone now: not the file the Mac has
            "../\(outside.lastPathComponent)\t1", "pulled.txt\t0", "not a line",
        ]
        let receipt = folder.appending(path: FeedbackNote.receipt)

        // Half written, with no last line "end": nothing is touched, and the receipt waits.
        try Data(lines.joined(separator: "\n").utf8).write(to: receipt)
        #expect(FeedbackNote.removePulled(in: folder) == 0)
        #expect(FeedbackNote.count(in: folder) == 3)

        try Data((lines + ["end"]).joined(separator: "\n").utf8).write(to: receipt)
        #expect(FeedbackNote.removePulled(in: folder) == 2)
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path()).sorted()
        #expect(left == ["\(changed).md", "\(changed).png", "\(new).md", "\(new).png"])
        #expect(FileManager.default.fileExists(atPath: outside.path()))

        // No receipt: nothing to do.
        #expect(FeedbackNote.removePulled(in: folder) == 0)
    }

    /// What the grid and Current Focus drew from: the counts, the last finished window, each habit with today's
    /// check-ins, and the time windows.
    @Test func theNoteCarriesTheDataAsItStands() throws {
        let store = TestStore()
        let calendar = Calendar.newYork
        let today = calendar.day(2026, 12, 10)  // a Thursday
        let yesterday = calendar.adding(days: -1, to: today)
        let morning = store.makeTimeWindow(name: "Morning", order: 0)
        let afternoon = store.makeTimeWindow(name: "Afternoon", order: 1, activeDays: Array(1...5))
        let run = store.makeHabit(name: "Run", activeDays: [1, 3, 5])
        run.order = 0
        run.createdAt = calendar.day(2026, 3, 1)
        run.checkInTypeRaw = CheckInType.successOrFailure.rawValue
        run.frequencyPerWeek = 3
        run.checkInCooldownDays = 1
        run.timeWindows = [afternoon, morning]
        store.makeCheckIn(for: run, on: yesterday, type: .successOrFailure, value: "❌")
        store.makeCheckIn(for: run, on: today, type: .successOrFailure, value: "✅")
        let read = store.makeHabit(name: "Read")
        read.order = 1
        read.createdAt = calendar.day(2026, 12, 9)
        read.checkInTypeRaw = CheckInType.letterGrade.rawValue
        read.lowestCounting = "B"
        store.context.insert(Reminder(habit: run))
        let off = Reminder(habit: read)
        off.isEnabled = false
        store.context.insert(off)
        try store.save()

        let text = FeedbackAppState.text(
            context: store.context,
            mostRecent: MostRecentTimeWindowStore.Entry(date: yesterday, timeWindowID: try #require(morning.uuid)),
            now: calendar.date(byAdding: .hour, value: 9, to: today)!, calendar: calendar)

        #expect(
            text == """
                ## Data
                2 habits · 2 check-ins · 2 reminders (1 on) · 2 time windows
                Current Focus: Morning finished, on Wed 2026-12-09

                ## Habits, today Thu 2026-12-10
                1. Run: successOrFailure, 3 a week, Mon Wed Fri, windows Morning, Afternoon, cooldown 1 day, \
                added Sun 2026-03-01, first check-in Wed 2026-12-09. Today: successOrFailure ✅
                2. Read: letterGrade, 1 a week (B or better), every day, no window, cooldown 0 days, added Wed 2026-12-09, \
                first check-in none. Today: none

                ## Time windows
                1. Morning: every day
                2. Afternoon: Mon Tue Wed Thu Fri
                """)

        // Before any window is finished, and after the one finished is removed.
        let none = FeedbackAppState.text(context: store.context, mostRecent: nil, now: today, calendar: calendar)
        #expect(none.contains("Current Focus: no window finished yet"))
        let removed = FeedbackAppState.text(
            context: store.context, mostRecent: .init(date: yesterday, timeWindowID: UUID()), now: today,
            calendar: calendar)
        #expect(removed.contains("Current Focus: a window since removed finished, on Wed 2026-12-09"))
    }
}
