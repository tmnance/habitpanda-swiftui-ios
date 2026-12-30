import Foundation
import OSLog
import Observation
import SwiftData
import SwiftUI

/// Checks habits in from Apple Health, by each one's rule (`HealthRule`): as the app comes forward, and in the
/// reminders' background refresh, about once a day. It never asks Apple Health to wake the app, which steps would do every
/// hour, so a reminder can come for a day that's done until the app is opened. What it did while nobody was looking is said
/// the next time the app is on screen, in a message with Undo.
@Observable
final class HealthCheckIns {
    static let shared = HealthCheckIns()

    /// What to say on the next screen that can (`showsHealthNews(on:toast:)`).
    private(set) var news: FancyToast?

    @ObservationIgnored private let defaults = UserDefaults.standard
    /// When what it did was last said.
    private static let saidKey = "health_lastSaid"

    /// Asks to read what the habits' rules need, if the iPhone was never asked, then checks in what's already there: after
    /// a rule is saved, and after a restore that brought some.
    func start() async {
        guard let context = ModelContainer.app?.mainContext, let kinds = try? Self.kinds(context: context) else {
            return
        }
        do {
            try await Health.askToRead(kinds)
        } catch {
            Logger.health.failure("Couldn't ask to read Apple Health", error)
        }
        await run()
    }

    /// Reads the last few days and checks in the habits whose rules they met.
    func run(now: Date = .now, calendar: Calendar = .current) async {
        guard let context = ModelContainer.app?.mainContext, !Restorer.shared.isRestoring else { return }
        do {
            let kinds = try Self.kinds(context: context)
            guard !kinds.isEmpty else { return }
            if defaults.object(forKey: Self.saidKey) == nil { defaults.set(now, forKey: Self.saidKey) }
            let today = Day(now, calendar: calendar)
            let first = today.adding(days: 1 - HealthRule.daysRead).start(in: calendar)
            let found = try await Health.days(of: kinds, from: first, through: now, calendar: calendar)
            // A restore may have started while Apple Health was read.
            guard !Restorer.shared.isRestoring else { return }
            if try Habit.checkInFromHealth(found, today: today, context: context) > 0 {
                await ReminderNotificationService.checkedInElsewhere()
            }
            if UIApplication.shared.applicationState == .active {
                try say(today: today, calendar: calendar, context: context)
            }
        } catch {
            // Nobody asked for this now, so nothing is said. It's tried again the next time.
            Logger.health.failure("Couldn't check in from Apple Health", error)
        }
    }

    private static func kinds(context: ModelContext) throws -> Set<HealthRule.Kind> {
        Set(try Habit.onGrid(context: context).compactMap { $0.healthRule?.kind })
    }

    private func say(today: Day, calendar: Calendar, context: ModelContext) throws {
        let last = defaults.object(forKey: Self.saidKey) as? Date ?? .now
        let checkIns = try CheckIn.fromHealth(after: last, today: today, context: context)
        guard !checkIns.isEmpty else { return }
        defaults.set(Date.now, forKey: Self.saidKey)
        news = .fromHealth(checkIns, today: today.start(in: calendar), calendar: calendar) { [weak self] in
            self?.takeBack(checkIns, context: context)
        }
    }

    private func takeBack(_ checkIns: [CheckIn], context: ModelContext) {
        do {
            try Habit.takeBackFromHealth(checkIns, context: context)
        } catch {
            news = .couldNotSave(error)
            return
        }
        NotificationCenter.default.post(name: .checkedInElsewhere, object: nil)
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }

    /// Before a restore, which deletes the check-ins the message is about.
    func forgetNews() {
        news = nil
    }

    fileprivate func takeNews() -> FancyToast? {
        defer { news = nil }
        return news
    }
}

extension View {
    /// Says what Apple Health checked in, in the screen's own toast, once the tab is in front with nothing open on it and
    /// no other message is up.
    func showsHealthNews(on tab: AppTab, toast: Binding<FancyToast?>) -> some View {
        modifier(HealthNews(tab: tab, toast: toast))
    }
}

/// Apart from the screen, so opening a habit doesn't draw the screen again.
private struct HealthNews: ViewModifier {
    @Environment(Router.self) private var router
    let tab: AppTab
    @Binding var toast: FancyToast?

    func body(content: Content) -> some View {
        let isInFront = router.tab == tab && (tab == .allHabits ? router.path : router.focusPath).isEmpty
        content.onChange(of: isInFront && toast == nil && HealthCheckIns.shared.news != nil, initial: true) {
            _, isReady in
            if isReady { toast = HealthCheckIns.shared.takeNews() }
        }
    }
}
