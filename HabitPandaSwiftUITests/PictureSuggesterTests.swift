import Testing

@testable import HabitPandaSwiftUI

/// How the phone's model is asked, with a stand-in for it: one name at a time, the newest wins, and anything but one
/// emoji is no answer.
@Suite struct PictureSuggesterTests {
    let session = FakePictureSession()
    let suggester: PictureSuggester

    init() {
        suggester = PictureSuggester(session: session)
    }

    @Test func itAnswersWithTheEmoji() async {
        session.replies = ["Zorp": " 🪀\n"]
        suggester.warm()
        #expect(session.warmCount == 1)
        #expect(await suggester.emoji(for: "Zorp") == "🪀")
        // A symbol without what makes it an emoji gets it.
        session.replies = ["Zorp": "☀"]
        #expect(await suggester.emoji(for: "Zorp") == "☀️")
    }

    @Test(arguments: ["", "hydration, routine", "🪀🎈", "It's 🪀", "5", "香"])
    func anythingElseIsNoAnswer(_ reply: String) async {
        session.replies = ["Zorp": reply]
        #expect(await suggester.emoji(for: "Zorp") == nil)
    }

    /// Off, refused, or failed: nothing is said, and the next name is asked as usual.
    @Test func aFailureIsNoAnswer() async {
        session.replies = ["Blim": "🎈"]
        #expect(await suggester.emoji(for: "Zorp") == nil)
        #expect(await suggester.emoji(for: "Blim") == "🎈")
    }

    @Test func aNewerNameEndsTheOneBeforeAndWaitsForItToStop() async {
        session.replies = ["Blim": "🎈"]
        session.slow = ["Zorp"]
        let first = Task { await suggester.emoji(for: "Zorp") }
        await session.untilAsked("Zorp")

        #expect(await suggester.emoji(for: "Blim") == "🎈")

        // The late answer is dropped.
        #expect(await first.value == nil)
        #expect(session.asked == ["Zorp", "Blim"])
        #expect(session.mostAtOnce == 1)
    }

    /// One that was still waiting its turn is never asked.
    @Test func onlyTheNewestOfThoseWaitingIsAsked() async {
        session.replies = ["Blim": "🎈", "Quux": "🧦"]
        session.slow = ["Zorp"]
        let first = Task { await suggester.emoji(for: "Zorp") }
        await session.untilAsked("Zorp")
        // Each starts before the next, and stops at the session's first answer.
        let second = Task { await suggester.emoji(for: "Blim") }
        let third = Task { await suggester.emoji(for: "Quux") }

        #expect(await third.value == "🧦")
        #expect(await second.value == nil)
        #expect(await first.value == nil)
        #expect(session.asked == ["Zorp", "Quux"])
        #expect(session.mostAtOnce == 1)
    }

    /// The form cancels the task that asked, when the name moves on or it closes.
    @Test func cancelingTheTaskThatAskedStopsTheSession() async {
        session.slow = ["Zorp"]
        let task = Task { await suggester.emoji(for: "Zorp") }
        await session.untilAsked("Zorp")
        task.cancel()
        #expect(await task.value == nil)
        #expect(session.stopped == ["Zorp"])
    }

    /// The simulator never asks a model, so nothing there waits for one.
    @Test func theSimulatorsNeverAnswers() async {
        let suggester = PictureSuggester.forForm()
        suggester.warm()
        #expect(await suggester.emoji(for: "Read") == nil)
    }
}

/// Answers from a list, and fails for a name that isn't in it. A slow one answers only once it's canceled, a moment
/// late, as the phone's model stops.
final class FakePictureSession: PictureSession {
    struct Failure: Error {}

    var replies: [String: String] = [:]
    var slow: Set<String> = []
    private(set) var warmCount = 0
    private(set) var asked: [String] = []
    private(set) var stopped: [String] = []
    private(set) var mostAtOnce = 0
    private var atOnce = 0

    func warm() {
        warmCount += 1
    }

    func reply(to name: String) async throws -> String {
        asked.append(name)
        atOnce += 1
        mostAtOnce = max(mostAtOnce, atOnce)
        defer { atOnce -= 1 }
        if slow.contains(name) {
            while !Task.isCancelled { await Task.yield() }
            for _ in 0..<20 { await Task.yield() }
            stopped.append(name)
            return "🐢"
        }
        guard let reply = replies[name] else { throw Failure() }
        return reply
    }

    func untilAsked(_ name: String) async {
        while !asked.contains(name) { await Task.yield() }
    }
}
