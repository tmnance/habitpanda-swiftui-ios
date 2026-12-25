import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// Current Focus as it scrolls.
@Suite struct CurrentFocusViewTests {
    let store = TestStore()

    /// The stops keep their room over the list, which scrolls under it, but at the accessibility sizes, where they'd leave
    /// the list too little of the screen.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility3])
    func theStopsStayWhileTheListScrolls(size: DynamicTypeSize) async throws {
        let shown = try await show(habitCount: 15, at: size)
        defer { shown.window.isHidden = true }
        let room = shown.scroll.adjustedContentInset.top - shown.barBottom
        #expect(shown.travel > 100, "a list that goes on under Finish Up")
        if FocusTop.stays(at: size) {
            #expect(room >= SkyScreen.currentFocus.horizon - 1)
        } else {
            #expect(abs(room) < 1)
        }
    }

    /// With a short list, or nothing left, everything fits, so there's nothing to scroll and a drag moves nothing.
    @Test(arguments: [0, 2]) func aPageThatFitsDoesntMove(habitCount: Int) async throws {
        let shown = try await show(habitCount: habitCount, at: .large)
        defer { shown.window.isHidden = true }
        #expect(shown.travel <= 0.5)
        #expect(!shown.scroll.alwaysBounceVertical)
    }

    private struct Shown {
        let window: UIWindow
        let scroll: UIScrollView
        /// Where the top bar ends, down from the scroll view's own top.
        let barBottom: CGFloat

        /// How far the page scrolls.
        var travel: CGFloat {
            let insets = scroll.adjustedContentInset
            return scroll.contentSize.height + insets.top + insets.bottom - scroll.bounds.height
        }
    }

    /// The screen in a window of its own, with this many habits due in every time of day, so whichever it's on, and one
    /// that isn't due.
    private func show(habitCount: Int, at size: DynamicTypeSize) async throws -> Shown {
        let windows = ["Morning", "Evening"].enumerated().map { store.makeTimeWindow(name: $1, order: $0) }
        for index in 0..<habitCount {
            store.makeHabit(name: "Habit \(index)").timeWindows = windows
        }
        store.makeHabit(name: "Another", activeDays: [])
        try store.save()
        let host = UIHostingController(
            rootView: CurrentFocusView(count: FocusCount())
                .modelContext(store.context)
                .environment(Router())
                .dynamicTypeSize(size))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let shown = UIWindow(windowScene: scene)
        shown.rootViewController = host
        shown.isHidden = false
        try await Task.sleep(for: .milliseconds(500))
        let scroll = try #require(Self.first(UIScrollView.self, in: shown))
        let bar = try #require(Self.first(UINavigationBar.self, in: shown))
        return Shown(window: shown, scroll: scroll, barBottom: bar.convert(bar.bounds, to: scroll.superview).maxY)
    }

    private static func first<Kind: UIView>(_ kind: Kind.Type, in view: UIView) -> Kind? {
        view as? Kind ?? view.subviews.lazy.compactMap { first(kind, in: $0) }.first
    }
}
