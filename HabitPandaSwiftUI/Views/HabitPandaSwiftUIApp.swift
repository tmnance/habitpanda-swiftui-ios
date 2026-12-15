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
            if let container {
                tabs
                    .modelContainer(container)
                    // A two-finger hold on any screen captures it with a comment (SupportFiles/Feedback).
                    .onAppear { FeedbackCapture.attach(container: container) }
            } else {
                StoreUnavailableView { container = .app }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                if container == nil { container = .app }
                ReminderNotificationService.refreshNotificationsForAllReminders()
            case .background: Task { await ReminderNotificationService.requestBackgroundRefresh() }
            default: break
            }
        }
        .backgroundTask(.appRefresh(ReminderNotificationService.backgroundRefreshID)) {
            await ReminderNotificationService.refreshInBackground()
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
