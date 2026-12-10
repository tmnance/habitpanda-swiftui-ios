//
//  HabitPandaSwiftUIApp.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import CoreData
import SwiftUI

@main
struct HabitPandaSwiftUIApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        // `make bench` launches the simulator's app with -benchmarkSeedYears to replace its data (BenchmarkData).
        #if DEBUG && targetEnvironment(simulator)
            BenchmarkData.seedIfRequested()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("All Habits", systemImage: "list.bullet.rectangle") {
                    HabitListView()
                }
                Tab("Current Focus", systemImage: "clock") {
                    CurrentFocusView()
                }
            }
            .environment(\.managedObjectContext, PersistenceController.shared.container.viewContext)
            .environment(Router.shared)
        }
    }
}
