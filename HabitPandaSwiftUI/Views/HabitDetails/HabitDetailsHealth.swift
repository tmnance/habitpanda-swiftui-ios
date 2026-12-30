import SwiftData
import SwiftUI

/// When a habit checks itself in from Apple Health, on its details, in a card: the rule, which a tap opens to change or
/// remove, or Check In by Itself. Only a habit that's done or not has it (`Habit.canCheckItselfIn`).
struct HabitDetailsHealth: View {
    @Environment(\.modelContext) private var modelContext

    let habit: Habit
    /// Where a removal says what it did, with Undo: the details page's toast.
    let grid: HabitGridModel
    @State private var isFormPresented = false
    /// A rule was saved in the form that's closing.
    @State private var hasSaved = false

    var body: some View {
        Button {
            isFormPresented = true
        } label: {
            if let rule = habit.healthRule {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rule.words)
                            .foregroundStyle(.text)
                        Text("Checks in by itself")
                            .font(.subheadline)
                            .foregroundStyle(.smallText)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.smallText)
                        .accessibilityHidden(true)
                }
                .formRow()
            } else {
                AddRowLabel(title: "Check In by Itself")
            }
        }
        .buttonStyle(.row)
        .accessibilityHint(habit.healthRule == nil ? "" : "Opens it to change or remove")
        .accessibilityIdentifier("healthRow")
        .onCard()
        .sheet(isPresented: $isFormPresented, onDismiss: start) {
            HealthRuleView(habit: habit, onSave: { hasSaved = true }, onRemove: remove)
        }
    }

    /// The iPhone asks to read Apple Health after a rule is saved, with the rule on the screen behind the question.
    private func start() {
        guard hasSaved else { return }
        hasSaved = false
        Task { await HealthCheckIns.shared.start() }
    }

    /// Removes at once, with Undo in the toast.
    private func remove() {
        let removed: Habit.RemovedHealthRule
        do {
            removed = try habit.removeHealthRule(context: modelContext)
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
        grid.toast = .removed("No Longer Checks Itself In", habit.name) { restore(removed) }
    }

    private func restore(_ removed: Habit.RemovedHealthRule) {
        do {
            try habit.restoreHealthRule(removed, context: modelContext)
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
    }
}

#Preview {
    HabitDetailsHealth(habit: PreviewData.habit, grid: HabitGridModel(refreshReminders: {}))
        .padding()
        .frame(maxHeight: .infinity)
        .background(.page)
        .modelContainer(.preview)
        .fontDesign(.rounded)
}
