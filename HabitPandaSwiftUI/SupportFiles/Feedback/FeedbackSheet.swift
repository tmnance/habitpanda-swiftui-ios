import SwiftUI

/// The comment for a capture, typed over the picture that was just taken, and under it the captures already on
/// the phone, which can be reworded or removed. Saving writes to the phone; nothing is sent from here. The picture
/// can be removed, for a comment that needs no screenshot. Taken from WorkoutPanda's feedback capture, 2026-12-10.
struct FeedbackSheet: View {
    let picture: UIImage
    /// Where the owner was and the app's data as it stood, gathered before this sheet covered it.
    let context: String

    @Environment(\.dismiss) private var dismiss
    @State private var comment = ""
    @State private var failure = ""
    @State private var keepsPicture = true
    @State private var earlier = FeedbackNote.saved()
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What did you notice?", text: $comment, axis: .vertical)
                        .lineLimit(3...10)
                        .focused($isTyping)
                } footer: {
                    Text(
                        !failure.isEmpty
                            ? failure
                            : keepsPicture
                                ? "Kept on this phone with the screenshot and the app's state."
                                : "Kept on this phone with the app's state.")
                }
                Section {
                    if keepsPicture {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .accessibilityLabel("Screenshot")
                            .overlay(alignment: .topTrailing) {
                                Button {
                                    keepsPicture = false
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.subheadline.weight(.bold))
                                        .frame(width: 30, height: 30)
                                        .background(.regularMaterial, in: Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove screenshot")
                            }
                            .frame(maxWidth: .infinity, maxHeight: 320)
                    } else {
                        Button("Add screenshot", systemImage: "photo") { keepsPicture = true }
                    }
                }
                if !earlier.isEmpty {
                    Section("Earlier, still on this phone") {
                        ForEach(earlier) { capture in
                            NavigationLink(value: capture) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(capture.comment.isEmpty ? "No comment" : capture.comment).lineLimit(2)
                                    Text(capture.stamp).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    FeedbackNote.remove(stamp: capture.stamp)
                                    earlier = FeedbackNote.saved()
                                }
                            }
                        }
                    }
                }
            }
            .monospacedDigit()
            .navigationTitle("Feedback")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: FeedbackNote.Saved.self) { capture in
                EarlierCapture(capture: capture) { earlier = FeedbackNote.saved() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try FeedbackNote.save(
                                comment: comment, context: context,
                                picture: keepsPicture ? picture.pngData() ?? Data() : nil, at: .now)
                            dismiss()
                        } catch {
                            failure = "Not saved: \(error.localizedDescription)"
                        }
                    }
                }
            }
        }
        .onAppear { isTyping = true }
    }
}

/// One earlier capture: its comment, to add to or reword, over its picture. The screen and the data it recorded
/// stay as they were captured.
private struct EarlierCapture: View {
    let capture: FeedbackNote.Saved
    let onChange: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var comment = ""
    @State private var failure = ""
    @State private var picture: UIImage?
    @FocusState private var isTyping: Bool

    var body: some View {
        Form {
            Section {
                TextField("What did you notice?", text: $comment, axis: .vertical).lineLimit(3...10)
                    .focused($isTyping)
            } footer: {
                Text(failure)
            }
            if let picture {
                Section {
                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 320)
                        .accessibilityLabel("Screenshot")
                }
            }
        }
        .navigationTitle(capture.stamp)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do {
                        try FeedbackNote.setComment(comment, stamp: capture.stamp)
                        onChange()
                        dismiss()
                    } catch {
                        failure = "Not saved: \(error.localizedDescription)"
                    }
                }
            }
        }
        .onAppear {
            comment = capture.comment
            isTyping = true
            picture = UIImage(
                contentsOfFile: FeedbackNote.folder.appending(path: "\(capture.stamp).png").path(percentEncoded: false))
        }
    }
}
