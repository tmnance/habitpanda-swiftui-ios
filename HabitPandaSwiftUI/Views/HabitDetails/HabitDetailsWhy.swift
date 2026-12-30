import SwiftData
import SwiftUI

/// Why a habit matters, on its details, in a card: the owner's words, which a tap opens to change or remove, or Add a
/// Why. It's written and read here, and nowhere else shows it unless its owner turned on its place in reminders.
struct HabitDetailsWhy: View {
    @Environment(\.modelContext) private var modelContext

    let habit: Habit
    /// Where a removal says what it did, with Undo: the details page's toast.
    let grid: HabitGridModel
    @State private var isFormPresented = false

    var body: some View {
        Button {
            isFormPresented = true
        } label: {
            if let why = habit.why {
                HStack(spacing: 8) {
                    Text(why)
                        .foregroundStyle(.text)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.smallText)
                        .accessibilityHidden(true)
                }
                .formRow()
            } else {
                AddRowLabel(title: "Add a Why")
            }
        }
        .buttonStyle(.row)
        .accessibilityHint(habit.why == nil ? "" : "Opens it to change or remove")
        .accessibilityIdentifier("whyRow")
        .onCard()
        .sheet(isPresented: $isFormPresented) {
            WhyAddEditView(habit: habit, onRemove: remove)
        }
    }

    /// Removes at once, with Undo in the toast.
    private func remove() {
        let removed: Habit.RemovedWhy
        do {
            removed = try habit.removeWhy(context: modelContext)
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        grid.toast = .removed("Why Removed", habit.name) { restore(removed) }
    }

    private func restore(_ removed: Habit.RemovedWhy) {
        do {
            try habit.restoreWhy(removed, context: modelContext)
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }
}

/// What a row on a habit's page that adds something says, as "Add Reminder": a button's words, with a plus.
struct AddRowLabel: View {
    let title: String

    var body: some View {
        HStack {
            Text(title)
                .font(.body.weight(.semibold))
            Spacer(minLength: 8)
            Image(systemName: "plus")
                .font(.body.weight(.semibold))
        }
        .foregroundStyle(.tint)
        .formRow()
    }
}

#Preview {
    HabitDetailsWhy(habit: PreviewData.habit, grid: HabitGridModel(refreshReminders: {}))
        .padding()
        .frame(maxHeight: .infinity)
        .background(.page)
        .modelContainer(.preview)
        .fontDesign(.rounded)
}
