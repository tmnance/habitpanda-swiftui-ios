import SwiftUI
import UIKit

extension View {
    /// Stops the scroll view this is in at the edges of its content, on all four sides, where the iPhone's would give and
    /// spring back. It goes on the content, inside the scroll view. SwiftUI's `scrollBounceBehavior(_:axes:)` can do this
    /// only for content that fits, so this turns off `bounces` on the scroll view underneath: UIKit then never moves it
    /// past an edge, and nothing is worked out as it scrolls. If a later iOS keeps that scroll view out of reach, the
    /// grid gives at its edges again and nothing else changes; `HabitGridViewTests` would say so.
    func stopsScrollAtEdges() -> some View {
        background {
            ScrollStop()
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}

private struct ScrollStop: UIViewRepresentable {
    func makeUIView(context: Context) -> Finder {
        let finder = Finder()
        finder.isUserInteractionEnabled = false
        return finder
    }

    func updateUIView(_ finder: Finder, context: Context) {
        finder.stopScroll()
    }

    /// An empty view that finds the scroll view it's in: as it comes on screen, since a tab shown again can have a new
    /// one, and at each update.
    final class Finder: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            stopScroll()
        }

        func stopScroll() {
            var ancestor = superview
            while let view = ancestor {
                if let scroll = view as? UIScrollView {
                    if scroll.bounces { scroll.bounces = false }
                    return
                }
                ancestor = view.superview
            }
        }
    }
}
