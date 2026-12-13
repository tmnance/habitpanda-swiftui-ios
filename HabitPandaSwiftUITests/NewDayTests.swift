import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// `onNewDay` with the app left open, on a view in a window of its own, with a clock the test moves.
@Suite struct NewDayTests {
    final class Clock {
        var today = Calendar.newYork.day(2026, 3, 9)
        var newDays = 0
    }

    let clock = Clock()

    /// Shows a view with `onNewDay`, runs `body`, and takes the window down.
    func withViewShown(_ body: () async throws -> Void) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let clock = clock
        var isShown = false
        window.rootViewController = UIHostingController(
            rootView: Text("Day").onNewDay(today: { clock.today }) { clock.newDays += 1 }.onAppear { isShown = true })
        window.isHidden = false
        defer { window.isHidden = true }
        for _ in 0..<100 where !isShown {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(isShown)
        try await body()
    }

    func postTimeChange() async throws {
        NotificationCenter.default.post(name: UIApplication.significantTimeChangeNotification, object: nil)
        try await Task.sleep(for: .milliseconds(100))
    }

    @Test func midnightWithTheAppOpenIsANewDay() async throws {
        try await withViewShown {
            clock.today = Calendar.newYork.day(2026, 3, 10)
            try await postTimeChange()
            #expect(clock.newDays == 1)

            clock.today = Calendar.newYork.day(2026, 3, 11)
            try await postTimeChange()
            #expect(clock.newDays == 2)
        }
    }

    /// The system posts the same notification for daylight saving and carrier clock changes.
    @Test func aTimeChangeWithinTheDayIsNot() async throws {
        try await withViewShown {
            try await postTimeChange()
            #expect(clock.newDays == 0)
        }
    }
}
