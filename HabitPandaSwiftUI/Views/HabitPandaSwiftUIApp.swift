//
//  HabitPandaSwiftUIApp.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftUI

@main
struct HabitPandaSwiftUIApp: App {
    @StateObject var router = Router.shared
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            TabView {
                HabitListView()
                    .tabItem {
                        Label("All Habits", systemImage: "list.bullet.rectangle")
                    }
                CurrentFocusView()
                    .tabItem {
                        Label("Current Focus", systemImage: "clock")
                    }
            }
            .environment(\.managedObjectContext, PersistenceController.shared.container.viewContext)
            .environmentObject(router)
            .onAppear {
                NotificationHelper.requestAuthorization()
            }
        }
    }
}
