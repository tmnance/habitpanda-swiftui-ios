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
            // Pulling down Notification Center leaves the app too, so what was just done is gone from it.
            Task { await ReminderNotificationService.removeOutdatedDeliveredNotifications() }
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
                tabs
            }
        }
        .alert("Nothing Was Changed", item: $restorer.failure) { _ in
            Button("OK") {}
        } message: { failure in
            Text(failure)
        }
    }

    private var tabs: some View {
        @Bindable var router = Router.shared
        return TabView(selection: $router.tab) {
            Tab("All Habits", systemImage: "list.bullet.rectangle", value: AppTab.allHabits) {
                HabitListView()
            }
            Tab("Current Focus", systemImage: "clock", value: AppTab.currentFocus) {
                CurrentFocusView()
            }
        }
        .environment(router)
    }
}
