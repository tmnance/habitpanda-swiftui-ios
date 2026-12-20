import SwiftUI
import UIKit

extension View {
    /// Runs `action` when a swipe down tries to close this sheet while `interactiveDismissDisabled(_:)` holds it open,
    /// to ask before something is lost. SwiftUI's own `dismissalConfirmationDialog` is for this, but on iOS 27.3 a
    /// swipe closes the sheet without showing it.
    func onRefusedSwipe(perform action: @escaping () -> Void) -> some View {
        background(RefusedSwipeReader(action: action))
    }
}

/// Finds the sheet it's in, and hears from UIKit when a swipe is refused.
private struct RefusedSwipeReader: UIViewControllerRepresentable {
    let action: () -> Void

    func makeUIViewController(context: Context) -> Reader {
        Reader()
    }

    func updateUIViewController(_ reader: Reader, context: Context) {
        reader.listener.action = action
    }

    final class Reader: UIViewController {
        let listener = Listener()

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            var sheet: UIViewController = self
            while let parent = sheet.parent { sheet = parent }
            guard let presentation = sheet.presentationController, presentation.delegate !== listener else { return }
            listener.swiftUI = presentation.delegate
            presentation.delegate = listener
        }
    }

    /// Stands in for the sheet's delegate, which is SwiftUI's, and passes everything on to it.
    final class Listener: NSObject, UISheetPresentationControllerDelegate {
        var action: () -> Void = {}
        // Unsafe only to the compiler: UIKit calls a delegate on the main thread, but the two NSObject methods that
        // pass a call on aren't declared to be there.
        nonisolated(unsafe) weak var swiftUI: (any UIAdaptivePresentationControllerDelegate)?

        func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
            action()
            swiftUI?.presentationControllerDidAttemptToDismiss?(presentationController)
        }

        nonisolated override func responds(to selector: Selector!) -> Bool {
            super.responds(to: selector) || (swiftUI?.responds(to: selector) ?? false)
        }

        nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
            swiftUI
        }
    }
}
