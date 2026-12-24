import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// The field with nothing to see, which has the iPhone's emoji keyboard for the button beside a habit's pictures.
@Suite struct EmojiKeyboardTests {
    /// A hardware keyboard's Tab goes to each field that can take the keyboard, so this one can't until its button asks,
    /// and can't again once the keyboard has left it.
    @Test func onlyItsButtonGivesItTheKeyboard() throws {
        let gate = EmojiKeyboard.Gate()
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: EmojiKeyboard(gate: gate) { _ in })
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        let field = try #require(field(in: window))

        #expect(!field.canBecomeFirstResponder)
        #expect(!field.canBecomeFocused)
        gate.isOpen = true
        #expect(field.becomeFirstResponder())
        #expect(field.resignFirstResponder())
        #expect(!field.canBecomeFirstResponder)
    }

    private func field(in view: UIView) -> UITextField? {
        view as? UITextField ?? view.subviews.lazy.compactMap { field(in: $0) }.first
    }
}
