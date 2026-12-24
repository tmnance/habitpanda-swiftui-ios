import SwiftUI
import UIKit

/// The iPhone's emoji keyboard, for a button that takes any emoji: a field with nothing to see, which has the keyboard
/// while it's focused, passes on what's typed, and stays empty.
///
/// No keyboard type is for emoji. A view can say which of the keyboards that are on it starts with, so this one says the
/// emoji keyboard. The person can still change to another there, so what's typed may be anything. It's a field and not a
/// plain view because only a field's emoji keyboard has its search.
///
/// There's nothing to see, so nothing but its button may reach it: it takes the keyboard only once its gate is open. A
/// hardware keyboard's Tab would otherwise stop at it, on the way to the fields that show. Hide it from VoiceOver while
/// it isn't focused.
struct EmojiKeyboard: UIViewRepresentable {
    /// Its button opens it, right before it moves the focus here, and it closes as the keyboard leaves. A class, so it's
    /// open by the time SwiftUI asks the field whether it takes the keyboard, which is before it updates the field.
    final class Gate {
        var isOpen = false
    }

    let gate: Gate
    let typed: (String) -> Void

    /// Whether the emoji keyboard is on. It is until it's removed in the iPhone's Settings.
    static var isOn: Bool { mode != nil }

    fileprivate static var mode: UITextInputMode? {
        UITextInputMode.activeInputModes.first { $0.primaryLanguage == "emoji" }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(typed: typed)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = EmojiTextField()
        field.gate = gate
        field.delegate = context.coordinator
        field.tintColor = .clear
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.typed = typed
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        CGSize(width: 1, height: 1)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var typed: (String) -> Void

        init(typed: @escaping (String) -> Void) {
            self.typed = typed
        }

        func textField(
            _ textField: UITextField, shouldChangeCharactersInRanges ranges: [NSValue], replacementString string: String
        ) -> Bool {
            typed(string)
            return false
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool { false }
    }
}

private final class EmojiTextField: UITextField {
    var gate: EmojiKeyboard.Gate?

    override var canBecomeFirstResponder: Bool { gate?.isOpen == true && super.canBecomeFirstResponder }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { gate?.isOpen = false }
        return resigned
    }

    /// Never a stop for Full Keyboard Access, which would draw its outline around nothing.
    override var canBecomeFocused: Bool { false }

    override var textInputMode: UITextInputMode? { EmojiKeyboard.mode ?? super.textInputMode }
    /// Without one, the iPhone keeps the keyboard it had and never asks for the mode.
    override var textInputContextIdentifier: String? { "" }
}
