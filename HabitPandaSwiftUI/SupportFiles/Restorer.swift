import OSLog
import Observation
import SwiftData

/// A restore as the owner asks for it. Every screen is taken down first (`HabitPandaSwiftUIApp`), since one left up
/// would read a row that's gone, and they're built again from the restored store.
@Observable
final class Restorer {
    static let shared = Restorer()

    private(set) var isRestoring = false
    /// Why the last restore changed nothing.
    var failure: String?

    func replaceEverything(with backup: Backup, context: ModelContext) async {
        guard !isRestoring else { return }
        isRestoring = true
        defer { isRestoring = false }
        // What's open on All Habits holds rows the restore deletes, and so does what Apple Health's message would undo.
        Router.shared.reset()
        HealthCheckIns.shared.forgetNews()
        do {
            // Long enough for the screens to go.
            try await Task.sleep(for: .milliseconds(600))
            try await Backup.replaceEverything(with: backup, context: context)
        } catch {
            Logger.persistence.failure("A restore changed nothing", error)
            failure = error.localizedDescription
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        // A new iPhone was never asked to send the reminders it just got, or to read Apple Health for its habits. Once the
        // screens are back.
        Task {
            if backup.hasReminders { await NotificationHelper.askForPermissionIfNeverAsked() }
            await HealthCheckIns.shared.start()
        }
    }
}
