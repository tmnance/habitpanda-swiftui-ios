import SwiftData
import SwiftUI

/// Sets, changes, or removes when a habit checks itself in from Apple Health, in a sheet only as tall as what it holds: a
/// workout or steps, then which and how much. `HealthRuleForm` holds what's chosen, and starts with a choice that can be
/// saved.
struct HealthRuleView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var form: HealthRuleForm
    @State private var toast: FancyToast?

    let onSave: () -> Void
    /// Removes the rule, as the sheet closes, so its toast shows on the screen behind.
    let onRemove: () -> Void

    init(habit: Habit, onSave: @escaping () -> Void, onRemove: @escaping () -> Void) {
        _form = State(initialValue: HealthRuleForm(habit: habit))
        self.onSave = onSave
        self.onRemove = onRemove
    }

    var body: some View {
        FormSheet(
            title: "Apple Health", missing: nil, isChanged: form.isChanged, isShort: true, toast: $toast, save: save
        ) {
            FormCard {
                ChipFlow {
                    Toggle("A Workout", isOn: chip(isSteps: false))
                        .toggleStyle(.chip)
                    Toggle("Steps", isOn: chip(isSteps: true))
                        .toggleStyle(.chip)
                }
                .padding(.horizontal, FormRowMetrics.inset)
                .padding(.vertical, 12)
                RowDivider()
                if form.values.isSteps {
                    FormMenuRow(
                        title: "At Least", choices: HealthRuleForm.steps, selection: $form.values.steps,
                        name: HealthRuleForm.name(ofSteps:))
                } else {
                    FormMenuRow(
                        title: "Kind", choices: HealthRuleForm.workouts, selection: $form.values.workout,
                        name: HealthRuleForm.name(of:))
                    RowDivider()
                    FormMenuRow(
                        title: "At Least", choices: HealthRuleForm.minutes, selection: $form.values.minutes,
                        name: HealthRuleForm.name(ofMinutes:))
                }
            }
            FormNote(form.note)
            if !form.isNew {
                FormCard {
                    Button(role: .destructive) {
                        dismiss()
                        onRemove()
                    } label: {
                        HStack(spacing: 8) {
                            Text("Stop Checking In by Itself")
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
    }

    /// One of the two chips: tapping the chosen one keeps it.
    private func chip(isSteps: Bool) -> Binding<Bool> {
        Binding {
            form.values.isSteps == isSteps
        } set: { isOn in
            if isOn { form.values.isSteps = isSteps }
        }
    }

    private func save() throws {
        try form.save(today: Day(.now, calendar: .current), context: modelContext)
        onSave()
    }
}

#Preview("Add") {
    Color.page
        .sheet(isPresented: .constant(true)) { HealthRuleView(habit: PreviewData.habit, onSave: {}, onRemove: {}) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}

#Preview("Largest text") {
    Color.page
        .sheet(isPresented: .constant(true)) { HealthRuleView(habit: PreviewData.habit, onSave: {}, onRemove: {}) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility5)
}
