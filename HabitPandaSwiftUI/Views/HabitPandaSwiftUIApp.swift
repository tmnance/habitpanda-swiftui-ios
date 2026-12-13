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

    init() {
        // `make bench` launches the simulator's app with -benchmarkSeedYears to replace its data (BenchmarkData).
        #if DEBUG && targetEnvironment(simulator)
            BenchmarkData.seedIfRequested()
        #endif
    }

    var body: some Scene {
        @Bindable var router = Router.shared
        WindowGroup {
            TabView(selection: $router.tab) {
                Tab("All Habits", systemImage: "list.bullet.rectangle", value: AppTab.allHabits) {
                    HabitListView()
                }
                Tab("Current Focus", systemImage: "clock", value: AppTab.currentFocus) {
                    CurrentFocusView()
                }
            }
            .modelContainer(.app)
            .environment(router)
            // A two-finger hold on any screen captures it with a comment (SupportFiles/Feedback).
            .onAppear { FeedbackCapture.attach(container: .app) }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: ReminderNotificationService.refreshNotificationsForAllReminders()
            case .background: Task { await ReminderNotificationService.requestBackgroundRefresh() }
            default: break
            }
        }
        .backgroundTask(.appRefresh(ReminderNotificationService.backgroundRefreshID)) {
            await ReminderNotificationService.refreshInBackground()
        }
    }
}
