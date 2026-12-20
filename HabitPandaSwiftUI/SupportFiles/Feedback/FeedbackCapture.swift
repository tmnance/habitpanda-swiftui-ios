import SwiftData
import SwiftUI
import UIKit

/// Press and hold with two fingers, on any screen, until the phone ticks; lift, and the app takes a picture of
/// itself and opens a sheet for a comment. The capture is kept on the phone (`FeedbackNote`) until `make feedback`
/// copies it to the Mac. Taken from WorkoutPanda's feedback capture, 2026-12-10.
///
/// UIKit, for two reasons. The gesture and the sheet must work above every sheet and cover, so the gesture is
/// on the window and the sheet is presented from whatever is on top. And the view stack is read from the
/// controllers, so no screen has to name itself.
final class FeedbackCapture: NSObject, UIGestureRecognizerDelegate {
    private static var attached: FeedbackCapture?

    private let container: ModelContainer
    private weak var window: UIWindow?
    /// The open comment sheet. Weak, so it is nil again once the sheet has gone, however it was closed.
    private weak var sheet: UIViewController?
    /// The fingers of the hold. Every gesture they reach is canceled when it takes: a button's press, a list's
    /// scroll.
    private let fingers = NSHashTable<UITouch>.weakObjects()
    /// Fires when a file arrives in or leaves the captures' folder: the Mac's receipt, mostly.
    private var folderWatch: DispatchSourceFileSystemObject?

    private init(container: ModelContainer, window: UIWindow) {
        self.container = container
        self.window = window
    }

    /// Called once the root view is on screen. A second call does nothing.
    static func attach(container: ModelContainer) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard attached == nil, let window = scenes.compactMap({ $0.keyWindow ?? $0.windows.first }).first else {
            return
        }
        let capture = FeedbackCapture(container: container, window: window)
        let hold = UILongPressGestureRecognizer(target: capture, action: #selector(held))
        hold.numberOfTouchesRequired = 2
        hold.delegate = capture
        window.addGestureRecognizer(hold)
        capture.clearPulledCaptures()
        attached = capture
    }

    /// Removes what `make feedback` has copied to the Mac: once now, for a receipt that came while the app
    /// was closed, and again whenever the folder changes while it runs.
    private func clearPulledCaptures() {
        try? FileManager.default.createDirectory(at: FeedbackNote.folder, withIntermediateDirectories: true)
        FeedbackNote.removePulled()
        let descriptor = Darwin.open(FeedbackNote.folder.path(percentEncoded: false), O_EVTONLY)
        guard descriptor >= 0 else { return }
        let watch = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: .write, queue: .main)
        watch.setEventHandler {
            Task {
                // The folder changes when the receipt is created, a moment before its last line is written.
                try? await Task.sleep(for: .milliseconds(500))
                FeedbackNote.removePulled()
            }
        }
        watch.resume()
        folderWatch = watch
    }

    @objc private func held(_ hold: UILongPressGestureRecognizer) {
        guard sheet == nil else { return }
        switch hold.state {
        case .began:
            // A capture must never press what the fingers rested on, a check-in least of all: switching a
            // gesture off and on cancels it. The touches name every gesture that has them; asking whether to run
            // together does not, since UIKit stops asking once either side has said yes (found in WorkoutPanda,
            // 2026-12-10).
            let others = fingers.allObjects.flatMap { $0.gestureRecognizers ?? [] }
            for other in others where other !== hold && other.isEnabled {
                other.isEnabled = false
                other.isEnabled = true
            }
            // The one sign that the hold took: lift now.
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .ended:
            Task {
                // A control under the fingers loses its pressed look first, so the picture shows the screen
                // as it was.
                try? await Task.sleep(for: .milliseconds(250))
                open()
            }
        default: break
        }
    }

    /// A button begins its press the moment a finger lands, which would end this hold before it started.
    /// Both run, and `held` cancels the other when the hold is recognized.
    func gestureRecognizer(_ hold: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer)
        -> Bool
    {
        true
    }

    func gestureRecognizer(_ hold: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // A finger that has lifted belonged to an earlier hold. The hold's own count of touches cannot tell: it
        // reads none until both are down, so clearing on it kept one finger of the two (found in WorkoutPanda,
        // 2026-12-10).
        for finger in fingers.allObjects where finger.phase == .ended || finger.phase == .cancelled {
            fingers.remove(finger)
        }
        fingers.add(touch)
        return true
    }

    private func open() {
        guard let window, sheet == nil else { return }
        let picture = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        let context = [
            "## Screen\n\(Self.viewStack(of: window))",
            FeedbackAppState.text(
                context: container.mainContext,
                mostRecent: MostRecentTimeWindowStore.shared.getMostRecent(calendar: .current),
                now: .now, calendar: .current),
            "## Device\n\(Self.device(window))",
        ].joined(separator: "\n\n")
        var top = window.rootViewController
        while let above = top?.presentedViewController { top = above }
        let sheet = UIHostingController(rootView: FeedbackSheet(picture: picture, context: context))
        top?.present(sheet, animated: true)
        self.sheet = sheet
    }

    // MARK: - Where the owner is

    /// One line a layer, the bottom one first: "All Habits tab › Habit details", then "sheet: Edit habit".
    private static func viewStack(of window: UIWindow) -> String {
        var lines: [String] = []
        var controller = window.rootViewController
        var layer = ""
        while let current = controller {
            let names = path(current).joined(separator: " › ")
            lines.append(layer + (names.isEmpty ? "(no title)" : names))
            controller = current.presentedViewController
            if let next = controller { layer = kind(next) + ": " }
        }
        return lines.joined(separator: "\n")
    }

    /// The selected tab and the titles of the screens pushed on it. A screen with no title in the bar is
    /// left out; the picture shows it.
    private static func path(_ controller: UIViewController) -> [String] {
        if let alert = controller as? UIAlertController { return [alert.title ?? ""].filter { !$0.isEmpty } }
        if let tabs = controller as? UITabBarController, let selected = tabs.selectedViewController {
            // A tab's first screen often carries the tab's own name: once is enough.
            let name = selected.tabBarItem.title ?? "?"
            return ["\(name) tab"] + path(selected).drop { $0 == name }
        }
        if let stack = controller as? UINavigationController {
            return stack.viewControllers.compactMap { $0.navigationItem.title ?? $0.title }.filter { !$0.isEmpty }
        }
        if let title = controller.navigationItem.title ?? controller.title, !title.isEmpty { return [title] }
        return controller.children.lazy.map(path).first { !$0.isEmpty } ?? []
    }

    private static func kind(_ presented: UIViewController) -> String {
        if presented is UIAlertController { return "alert" }
        switch presented.modalPresentationStyle {
        case .fullScreen, .overFullScreen: return "cover"
        default: return "sheet"
        }
    }

    // MARK: - What it is running on

    private static func device(_ window: UIWindow) -> String {
        let info = Bundle.main.infoDictionary ?? [:]
        let built = (try? Bundle.main.executableURL?.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate
        var system = utsname()
        uname(&system)
        let model = withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let traits = window.traitCollection
        let switches = [
            ("bold text", UIAccessibility.isBoldTextEnabled), ("reduce motion", UIAccessibility.isReduceMotionEnabled),
            ("increase contrast", UIAccessibility.isDarkerSystemColorsEnabled),
            ("reduce transparency", UIAccessibility.isReduceTransparencyEnabled),
            ("VoiceOver", UIAccessibility.isVoiceOverRunning),
        ].filter(\.1).map(\.0)
        return [
            "HabitPanda \(info["CFBundleShortVersionString"] ?? "?") (\(info["CFBundleVersion"] ?? "?"))"
                + (built.map { ", built \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "")
                + (ProcessInfo.processInfo.arguments.contains("-benchmarkSeedYears") ? ", synthetic data" : ""),
            "\(model) · iOS \(UIDevice.current.systemVersion) · \(Int(window.bounds.width)) × \(Int(window.bounds.height)) pt",
            "Text size \(traits.preferredContentSizeCategory.rawValue.replacing("UICTContentSizeCategory", with: ""))"
                + (switches.isEmpty ? "" : " · " + switches.joined(separator: ", ")),
        ].joined(separator: "\n")
    }
}
