import SwiftUI

/// A form's sheet: what it holds scrolls, in cards, under the top bar of `FormFrame`.
struct FormSheet<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: String
    /// What keeps the form from being saved ("Needs a name"), or nil.
    let missing: String?
    let isChanged: Bool
    /// Only as tall as what it holds, with the screen it came from behind it, except at the accessibility text sizes.
    var isShort = false
    /// The ID of the row being typed in. The system brings a field into view as the keyboard opens, but not when the
    /// typing moves on to another with the keyboard up, so the form does.
    var typingIn: AnyHashable?
    /// The ID of a row that stays in view whole while it's typed in, with the note under it. For any other, the system
    /// keeps only the line being typed above the keyboard.
    var shownWhole: AnyHashable?
    @Binding var toast: FancyToast?
    /// Saves, and closes the sheet unless it throws.
    let save: () throws -> Void
    @ViewBuilder let content: Content

    @State private var height: CGFloat = 0

    var body: some View {
        let isShort = isShort && !dynamicTypeSize.isAccessibilitySize
        FormFrame(title: title, missing: missing, isChanged: isChanged, toast: $toast, save: save) {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) { content }
                        // A short sheet has a margin of its own around it.
                        .padding(.horizontal, isShort ? 12 : 16)
                        .padding(.top, 8)
                        .padding(.bottom, 20)
                }
                .scrollBounceBehavior(isShort ? .basedOnSize : .automatic)
                .scrollDismissesKeyboard(.interactively)
                .onScrollGeometryChange(for: CGFloat.self) {
                    // With the top bar, which the content starts under.
                    $0.contentSize.height + $0.contentInsets.top
                } action: { _, needed in
                    height = needed
                }
                .onChange(of: typingIn) { before, row in
                    guard before != nil, let row else { return }
                    // Centered above the keyboard: without an anchor, a row behind the keyboard passes for one in view.
                    withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(row, anchor: .center) }
                }
                // As the keyboard opens, and as the row grows.
                .onScrollGeometryChange(for: [CGFloat].self) {
                    [$0.contentInsets.bottom, $0.contentSize.height]
                } action: { _, _ in
                    // At the accessibility sizes the row can be taller than what's left, so the line is what matters.
                    guard let shownWhole, typingIn == shownWhole, !dynamicTypeSize.isAccessibilitySize else { return }
                    withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(shownWhole, anchor: .bottom) }
                }
            }
        }
        .presentationDetents(isShort ? [.height(height)] : [.large])
    }
}

/// What every form's sheet has around what it holds: its title with what's missing under it, Cancel, and Save in the
/// top bar, where they stay in view at any scroll. Closing it with something changed, by a swipe or Cancel, asks
/// first. A save that fails says so and leaves the form as it was.
struct FormFrame<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    var missing: String?
    let isChanged: Bool
    @Binding var toast: FancyToast?
    let save: () throws -> Void
    @ViewBuilder let content: Content

    @State private var isSaved = false
    @State private var isAsking = false

    private var canSave: Bool { missing == nil && !isSaved }

    /// Save's check. The system draws one white whatever style it's given, and in dark the button's light green is too
    /// light for that, so the picture carries its own color.
    private var check: Image {
        let traits = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
        guard canSave,
            let image = UIImage(systemName: "checkmark")?
                .withTintColor(UIColor.onMainButton.resolvedColor(with: traits), renderingMode: .alwaysOriginal)
        else { return Image(systemName: "checkmark") }
        return Image(uiImage: image)
    }

    var body: some View {
        NavigationStack {
            content
                .background(.page)
                .toastView(toast: $toast, place: .inSheet)
                // The navigation title names the sheet for VoiceOver; the title item draws it, in the app's title type.
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .title) {
                        Text(title)
                            .titleStyle(.bar)
                            .foregroundStyle(.text)
                    }
                    if let missing {
                        ToolbarItem(placement: .subtitle) {
                            Text(missing)
                                .font(.caption)
                                .foregroundStyle(.smallText)
                        }
                    }
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", systemImage: "xmark", role: .cancel) {
                            if isChanged { isAsking = true } else { dismiss() }
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm) {
                            do {
                                try save()
                                isSaved = true
                                dismiss()
                            } catch {
                                toast = .couldNotSave(error)
                            }
                        } label: {
                            Label {
                                Text("Save")
                            } icon: {
                                check
                            }
                        }
                        .tint(.mainButton)
                        .disabled(!canSave)
                    }
                }
        }
        .interactiveDismissDisabled(isChanged)
        .onRefusedSwipe { isAsking = !isSaved }
        .alert("Discard Changes?", isPresented: $isAsking) {
            Button("Keep Editing", role: .cancel) {}
            Button("Discard Changes", role: .destructive) { dismiss() }
        } message: {
            Text("What you changed won't be saved.")
        }
        .presentationBackground(.page)
    }
}
