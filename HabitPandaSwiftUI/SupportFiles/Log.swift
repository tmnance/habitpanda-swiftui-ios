import OSLog

/// The app's loggers, one per area. The system keeps their messages on the phone for a while, so a problem can be
/// read afterwards (`CLAUDE.md` says how). Nonisolated, since the models and system callbacks log too.
nonisolated extension Logger {
    static let persistence = Logger(subsystem: "nyc.tmn.HabitPandaSwiftUI", category: "persistence")
    static let reminders = Logger(subsystem: "nyc.tmn.HabitPandaSwiftUI", category: "reminders")
    static let health = Logger(subsystem: "nyc.tmn.HabitPandaSwiftUI", category: "health")
    static let pictures = Logger(subsystem: "nyc.tmn.HabitPandaSwiftUI", category: "pictures")

    /// Logs a failed action. The error's kind and its message are readable in the log. Its full description is
    /// private, since a store error can describe the row it failed on, habit name included.
    func failure(_ action: String, _ error: any Error) {
        let summary = error as NSError
        self.error(
            """
            \(action, privacy: .public): \(summary.domain, privacy: .public) \(summary.code, privacy: .public), \
            \(summary.localizedDescription, privacy: .public) \(String(describing: error), privacy: .private)
            """)
    }
}
