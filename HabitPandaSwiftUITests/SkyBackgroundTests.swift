import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// A screen left open with the sky behind it, in a window of its own, with a clock the test moves. The sky is read
/// from its top left corner, where there is only the top of the sky.
@Suite struct SkyBackgroundTests {
    final class Clock {
        /// What the clock reads, and when it was set. It runs on from there.
        private var set: (moment: Date, at: ContinuousClock.Instant)

        init(_ moment: Date) {
            set = (moment, ContinuousClock.now)
        }

        var now: Date {
            get { set.moment.addingTimeInterval((ContinuousClock.now - set.at) / .seconds(1)) }
            set { set = (newValue, ContinuousClock.now) }
        }
    }

    /// What the app and its tab bar do around a screen.
    @Observable final class Stage {
        var scenePhase = ScenePhase.active
        /// Whether the tab with the sky is the one shown.
        var showsTheSky = true
    }

    /// Two tabs, the first with the sky behind it, and the other black.
    private struct Tabs: View {
        @Bindable var stage: Stage
        let clock: Clock

        var body: some View {
            TabView(selection: $stage.showsTheSky) {
                Tab("Sky", systemImage: "sun.max", value: true) {
                    Color.clear.skyBackground(.allHabits, calendar: .newYork) { clock.now }
                        // A top bar, low enough that the corner is above where the sky starts to change color.
                        .safeAreaInset(edge: .top, spacing: 0) {
                            Color.clear.frame(height: SkyScreen.drawnBarBottom)
                        }
                }
                Tab("Other", systemImage: "square", value: false) {
                    Color.black.ignoresSafeArea()
                }
            }
            .environment(\.scenePhase, stage.scenePhase)
        }
    }

    /// Shows a screen with the sky behind it, runs `body`, and takes the window down.
    func withSkyShown(
        _ clock: Clock, on stage: Stage = Stage(), _ body: (UIWindow) async throws -> Void
    ) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = UIHostingController(rootView: Tabs(stage: stage, clock: clock))
        window.isHidden = false
        defer { window.isHidden = true }
        try await body(window)
    }

    /// Reads the corner until it's the top of that sky, for as long as a busy Mac may take, and returns every color
    /// it was on the way.
    @discardableResult private func wait(
        for hour: SkyHour, _ scheme: ColorScheme = .light, in window: UIWindow,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async throws -> [[Int]] {
        var colors: [[Int]] = []
        for _ in 0..<400 {
            colors.append(try corner(of: window))
            if isTheTop(colors[colors.count - 1], of: hour, scheme) { return colors }
            try await Task.sleep(for: .milliseconds(25))
        }
        Issue.record("The corner stayed \(colors.last ?? [])", sourceLocation: sourceLocation)
        return colors
    }

    private func corner(of window: UIWindow) throws -> [Int] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1), format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        let bitmap = try #require(
            CGContext(
                data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.draw(try #require(picture.cgImage), in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return pixel.prefix(3).map(Int.init)
    }

    private func top(of hour: SkyHour, in scheme: ColorScheme = .light) -> [Int] {
        let color = SkyColors.colors(of: hour, in: scheme).top.resolve(in: EnvironmentValues())
        return [color.red, color.green, color.blue].map { Int(($0 * 255).rounded()) }
    }

    private func isTheTop(_ color: [Int], of hour: SkyHour, _ scheme: ColorScheme = .light) -> Bool {
        zip(color, top(of: hour, in: scheme)).allSatisfy { abs($0 - $1) <= 1 }
    }

    /// The sky changes by itself when its hour comes: no notification, and nothing else on the screen changes. The new one
    /// fades in over the last, so the corner is always between the two. The page is redder than both, and would show if
    /// the last sky faded out too.
    @Test func anHourThatComesFadesInWithoutThePageShowing() async throws {
        try await withSkyShown(Clock(SkyHourTests.moment(6, 10, 17, 59, 58))) { window in
            try await wait(for: .afternoon, in: window)
            let reds = try await wait(for: .evening, in: window).map { $0[0] }
            // It faded: there were colors on the way.
            #expect(Set(reds).count > 3)
            #expect(reds == reds.sorted(), "\(reds)")
            #expect(reds.allSatisfy { $0 <= top(of: .evening)[0] + 1 }, "\(reds)")
        }
    }

    /// Someone set the clock, or a flight landed: the sky is the new hour's at once, with nothing between the two.
    @Test func aNewClockChangesTheSkyAtOnce() async throws {
        let clock = Clock(SkyHourTests.moment(6, 10, 15))
        try await withSkyShown(clock) { window in
            try await wait(for: .afternoon, in: window)
            clock.now = SkyHourTests.moment(6, 10, 20)
            NotificationCenter.default.post(name: UIApplication.significantTimeChangeNotification, object: nil)
            try await expectNoFade(from: .afternoon, to: .evening, in: window)
        }
    }

    /// The app was away while the hour changed. It comes back to the right sky, which doesn't fade in.
    @Test(arguments: [ScenePhase.inactive, .active])
    func theAppComesBackToTheRightSky(by phase: ScenePhase) async throws {
        let clock = Clock(SkyHourTests.moment(6, 10, 15))
        let stage = Stage()
        try await withSkyShown(clock, on: stage) { window in
            try await wait(for: .afternoon, in: window)
            stage.scenePhase = .background
            try await Task.sleep(for: .milliseconds(100))
            clock.now = SkyHourTests.moment(6, 10, 20)
            stage.scenePhase = phase
            try await expectNoFade(from: .afternoon, to: .evening, in: window)
        }
    }

    /// The hour came with the app in the background, where nothing waits for it. A wait that ended there would have a fade
    /// under way as the app comes back.
    @Test func anHourThatComesInTheBackgroundDoesNotFadeIn() async throws {
        let clock = Clock(SkyHourTests.moment(6, 10, 15))
        let stage = Stage()
        try await withSkyShown(clock, on: stage) { window in
            try await wait(for: .afternoon, in: window)
            clock.now = SkyHourTests.moment(6, 10, 17, 59, 59).addingTimeInterval(0.5)
            stage.scenePhase = .background
            try await Task.sleep(for: .seconds(1))
            stage.scenePhase = .active
            try await expectNoFade(from: .afternoon, to: .evening, in: window)
        }
    }

    /// Another tab was up while the hour changed. The one with the sky never shows the old one.
    @Test func aTabComesBackToTheRightSky() async throws {
        let clock = Clock(SkyHourTests.moment(6, 10, 15))
        let stage = Stage()
        try await withSkyShown(clock, on: stage) { window in
            try await wait(for: .afternoon, in: window)
            stage.showsTheSky = false
            for _ in 0..<400 where try corner(of: window).max() != 0 {
                try await Task.sleep(for: .milliseconds(25))
            }
            #expect(try corner(of: window) == [0, 0, 0])
            clock.now = SkyHourTests.moment(6, 10, 20)
            stage.showsTheSky = true
            // The afternoon's is greener than red, and the evening's isn't, however much of the other tab still shows.
            let colors = try await wait(for: .evening, in: window)
            #expect(colors.allSatisfy { $0[1] <= $0[0] + 2 }, "\(colors)")
        }
    }

    /// Waits for the next sky, and checks that every color on the way was one of the two.
    private func expectNoFade(
        from last: SkyHour, to next: SkyHour, in window: UIWindow, sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        let colors = try await wait(for: next, in: window, sourceLocation: sourceLocation)
        #expect(
            colors.allSatisfy { isTheTop($0, of: last) || isTheTop($0, of: next) }, "\(colors)",
            sourceLocation: sourceLocation)
    }

    /// The system posts the same notification at midnight, when the sky stays the evening's.
    @Test func midnightChangesNothing() async throws {
        let clock = Clock(SkyHourTests.moment(6, 10, 23, 59))
        try await withSkyShown(clock) { window in
            try await wait(for: .evening, in: window)
            clock.now = SkyHourTests.moment(6, 11, 0)
            NotificationCenter.default.post(name: UIApplication.significantTimeChangeNotification, object: nil)
            try await Task.sleep(for: .milliseconds(300))
            #expect(isTheTop(try corner(of: window), of: .evening))
        }
    }

    @Test func theSkyFollowsLightAndDark() async throws {
        try await withSkyShown(Clock(SkyHourTests.moment(6, 10, 15))) { window in
            try await wait(for: .afternoon, in: window)
            window.overrideUserInterfaceStyle = .dark
            try await wait(for: .afternoon, .dark, in: window)
        }
    }
}
