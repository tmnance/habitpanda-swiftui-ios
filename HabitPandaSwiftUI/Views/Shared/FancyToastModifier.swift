//
//  FancyToastModifier.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/10/22.
//  (Modified from https://betterprogramming.pub/swiftui-create-a-fancy-toast-component-in-10-minutes-e6bae6021984)
//

import SwiftUI

struct FancyToast: Equatable {
    let id = UUID()
    var type: FancyToastStyle
    var title: String?
    var message: String
    var duration: Double = 3
    var tapToDismiss: Bool = false
    /// Shows an Undo button that runs this and closes the toast.
    var undo: (() -> Void)?
    static func == (lhs: FancyToast, rhs: FancyToast) -> Bool {
        lhs.id == rhs.id
    }
    /// What an action just did, with Undo. It stays long enough to reach Undo, and a tap closes it.
    static func undoable(_ title: String, message: String, undo: @escaping () -> Void) -> FancyToast {
        FancyToast(type: .success, title: title, message: message, duration: 4.5, tapToDismiss: true, undo: undo)
    }
    static func errorMessage(_ message: String) -> FancyToast {
        return FancyToast(
            type: .error,
            message: message,
            duration: 0
        )
    }
}

extension View {
    /// `trailingClearance` keeps the toast off what's tapped along the trailing edge.
    func toastView(toast: Binding<FancyToast?>, trailingClearance: CGFloat = 0) -> some View {
        self.modifier(FancyToastModifier(toast: toast, trailingClearance: trailingClearance))
    }
}

struct FancyToastModifier: ViewModifier {
    @Binding var toast: FancyToast?
    let trailingClearance: CGFloat
    @State private var dismissTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                ZStack {
                    mainToastView()
                        .offset(y: -30)
                        .padding(.trailing, trailingClearance)
                }
                .animation(.spring(), value: toast)
            }
            .onChange(of: toast) {
                showToast()
            }
    }

    @ViewBuilder func mainToastView() -> some View {
        if let toast {
            VStack {
                Spacer()
                FancyToastView(
                    type: toast.type,
                    title: toast.title,
                    message: toast.message,
                    onCancelTapped: (toast.duration == 0 ? { dismissToast() } : nil),
                    onUndoTapped: toast.undo.map { undo in
                        {
                            dismissToast()
                            undo()
                        }
                    }
                )
                .onTapGesture {
                    if toast.tapToDismiss {
                        dismissToast()
                    }
                }
            }
            .transition(.move(edge: .bottom))
            .id(toast.id.uuidString)  // ensure a clean redraw for each new toast
        }
    }

    private func showToast() {
        guard let toast else { return }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        AccessibilityNotification.Announcement("\(toast.title ?? toast.type.defaultTitle). \(toast.message)").post()

        // An earlier toast's timer would close this one early, and an error stays until it's closed.
        dismissTask?.cancel()
        if toast.duration > 0 {
            dismissTask = Task {
                try? await Task.sleep(for: .seconds(toast.duration))
                guard !Task.isCancelled else { return }
                dismissToast()
            }
        }
    }

    private func dismissToast() {
        withAnimation {
            toast = nil
        }

        dismissTask?.cancel()
        dismissTask = nil
    }
}
