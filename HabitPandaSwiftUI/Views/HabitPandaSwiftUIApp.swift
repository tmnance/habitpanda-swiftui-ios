//
//  HabitPandaSwiftUIApp.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

@main
struct HabitPandaSwiftUIApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    /// Nil when the store didn't open: the app then says so, and tries again when asked and each time it's opened.
    @State private var container = ModelContainer.app

    init() {
        // `make bench` launches the simulator's app with -benchmarkSeedYears to replace its data (BenchmarkData).
        #if DEBUG && targetEnvironment(simulator)
            BenchmarkData.seedIfRequested()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let container {
                    root
                        .modelContainer(container)
                        // A two-finger hold on any screen captures it with a comment (SupportFiles/Feedback).
                        .onAppear { FeedbackCapture.attach(container: container) }
                } else {
                    StoreUnavailableView { container = .app }
                }
            }
            // The theme's face, once for everything the app draws itself. What the iPhone draws (alerts, menus, the
            // time wheel, the keyboard) keeps SF Pro.
            .fontDesign(.rounded)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                if container == nil { container = .app }
                ReminderNotificationService.refreshNotificationsForAllReminders()
            case .background: Task { await ReminderNotificationService.requestBackgroundRefresh() }
            default: break
            }
            Task {
                // The iPhone's settings may have changed since, and whether a reminder may say a why goes by them.
                if phase == .active, await ReminderNotificationService.readPreviewSetting() {
                    ReminderNotificationService.refreshNotificationsForAllReminders()
                }
                if phase == .active { await HealthCheckIns.shared.run() }
                // Pulling down Notification Center leaves the app too, so what was just done is gone from it.
                await ReminderNotificationService.removeOutdatedDeliveredNotifications()
            }
        }
        .backgroundTask(.appRefresh(ReminderNotificationService.backgroundRefreshID)) {
            await ReminderNotificationService.refreshInBackground()
        }
    }

    /// No screen is up while a restore replaces the rows they read (`Restorer`); they come back built from scratch.
    private var root: some View {
        @Bindable var restorer = Restorer.shared
        return Group {
            if restorer.isRestoring {
                ProgressView("Restoring…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.page)
            } else {
                AppTabs()
            }
        }
        .alert("Nothing Was Changed", item: $restorer.failure) { _ in
            Button("OK") {}
        } message: { failure in
            Text(failure)
        }
    }
}

/// The app's two tabs, in the system's tab bar, with a count on Current Focus's of what's left there.
private struct AppTabs: View {
    @State private var focusCount = FocusCount()

    init() {
        _ = Self.badgesAreColored
    }

    var body: some View {
        let router = Router.shared
        // The system sets the selection at a tap on the tab that's showing too.
        TabView(selection: Binding(get: { router.tab }, set: router.tabTapped)) {
            Tab("All Habits", systemImage: "list.bullet.rectangle", value: AppTab.allHabits) {
                HabitListView()
            }
            Tab("Current Focus", systemImage: "clock", value: AppTab.currentFocus) {
                CurrentFocusView(count: focusCount)
            }
            .badge(focusCount.left)
        }
        .keepsFocusCount(focusCount, router: router)
        .environment(router)
    }

    /// Puts the system's badge in the main button's color, with the text on it, once, before the tab bar is made. SwiftUI
    /// has no way to: a tab's badge ignores its text's style.
    private static let badgesAreColored: Bool = {
        let appearance = UITabBarAppearance()
        for item in [
            appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
            appearance.compactInlineLayoutAppearance,
        ] {
            for state in [item.normal, item.selected] {
                state.badgeBackgroundColor = UIColor(resource: .mainButton)
                // Caption 2's size at the default, since the bar's words don't grow either.
                state.badgeTextAttributes = [
                    .foregroundColor: UIColor(resource: .onMainButton),
                    .font: UIFont.systemFont(ofSize: 11, weight: .bold),
                ]
            }
        }
        UITabBar.appearance().standardAppearance = appearance
        return true
    }()
}
