import Foundation
import Testing
import UserNotifications

@testable import HabitPandaSwiftUI

/// The delegate called as the system calls it, through Objective-C with a completion handler. UIKit stops the app
/// when a tapped notification's handler runs off the main thread.
@Suite struct NotificationDelegateTests {
    let center = UNUserNotificationCenter.current()
    let delegate: any UNUserNotificationCenterDelegate = AppDelegate()

    /// The system's own factories, since a notification and a response have no public initializer. There is no
    /// reminder in it, so nothing navigates.
    func makeResponse() throws -> UNNotificationResponse {
        let request = UNNotificationRequest(identifier: "test", content: UNNotificationContent(), trigger: nil)
        let notification = try #require(
            make(UNNotification.self, "notificationWithRequest:date:", request, Date(timeIntervalSinceReferenceDate: 0))
        )
        return try #require(
            make(
                UNNotificationResponse.self, "responseWithNotification:actionIdentifier:", notification,
                UNNotificationDefaultActionIdentifier))
    }

    func make<T: NSObject>(_ type: T.Type, _ factory: String, _ first: Any, _ second: Any) -> T? {
        let selector = NSSelectorFromString(factory)
        guard type.responds(to: selector) else { return nil }
        return type.perform(selector, with: first, with: second)?.takeUnretainedValue() as? T
    }

    @Test func aTappedNotificationFinishesOnTheMainThread() async throws {
        let response = try makeResponse()
        let isOnMain = await withCheckedContinuation { done in
            delegate.userNotificationCenter?(center, didReceive: response) {
                done.resume(returning: Thread.isMainThread)
            }
        }
        #expect(isOnMain)
    }

    @Test func aNotificationShownInTheAppFinishesOnTheMainThread() async throws {
        let notification = try makeResponse().notification
        let (isOnMain, options) = await withCheckedContinuation { done in
            delegate.userNotificationCenter?(center, willPresent: notification) { options in
                done.resume(returning: (Thread.isMainThread, options))
            }
        }
        #expect(isOnMain)
        #expect(options == [.banner, .sound])
    }
}
