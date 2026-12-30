import SwiftData
import SwiftUI
import UserNotifications

/// Adds, edits, or removes why a habit matters, in a sheet only as tall as what it holds: the words, then whether the
/// habit's reminders say them, with who can see them under it, then Remove Why. `WhyForm` holds what's typed.
struct WhyAddEditView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var form: WhyForm
    @State private var toast: FancyToast?
    /// What the iPhone shows of a notification, which the note under the switch goes by.
    @State private var previews = UNShowPreviewsSetting.whenAuthenticated
    @FocusState private var isTyping: Bool

    /// Removes the why, as the sheet closes, so its toast shows on the screen behind.
    let onRemove: () -> Void

    init(habit: Habit, onRemove: @escaping () -> Void) {
        _form = State(initialValue: WhyForm(habit: habit))
        self.onRemove = onRemove
    }

    var body: some View {
        FormSheet(
            title: form.title, missing: form.missing, isChanged: form.isChanged, isShort: true, toast: $toast,
            save: save
        ) {
            FormCard {
                TextField(
                    "Why", text: $form.values.text, prompt: Text("What's it for?").foregroundStyle(.smallText),
                    axis: .vertical
                )
                .lineLimit(3...)
                .foregroundStyle(.text)
                .focused($isTyping)
                .accessibilityLabel("Why")
                .formRow(alignment: .topLeading)
                .onTapGesture { isTyping = true }
            }
            FormCard {
                Toggle("Show in Reminders", isOn: $form.values.showsInReminders)
                    .foregroundStyle(.text)
                    .tint(.mainButton)
                    .formRow()
            }
            .padding(.top, 23)
            FormNote(form.note(previews: previews))
            if form.values.showsInReminders, !WhyForm.isHiddenWhileLocked(previews) {
                Button("Change in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
                .buttonStyle(.text)
                .padding(.horizontal, FormRowMetrics.inset)
            }
            if !form.isNew {
                FormCard {
                    Button(role: .destructive) {
                        dismiss()
                        onRemove()
                    } label: {
                        HStack(spacing: 8) {
                            Text("Remove Why")
                                .fontWeight(.semibold)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "trash")
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(.delete)
                        .formRow()
                    }
                    .buttonStyle(.row)
                }
                .padding(.top, 23)
            }
        }
        .task {
            // Adding starts with the words; the field may not take the keyboard on the first try.
            guard form.isNew else { return }
            while !isTyping {
                isTyping = true
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
        }
        .task(id: scenePhase) {
            // Read again on coming back, as from Settings.
            guard scenePhase == .active else { return }
            previews = await UNUserNotificationCenter.current().notificationSettings().showPreviewsSetting
        }
    }

    private func save() throws {
        try form.save(context: modelContext)
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }
}

#Preview("Add") {
    Color.page
        .sheet(isPresented: .constant(true)) { WhyAddEditView(habit: PreviewData.habit) {} }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}

#Preview("Largest text") {
    Color.page
        .sheet(isPresented: .constant(true)) { WhyAddEditView(habit: PreviewData.habit) {} }
        .modelContainer(.preview)
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility5)
}
