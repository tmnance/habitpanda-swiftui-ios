import SwiftUI

// Only there because a UI test bundle needs a host app. The benchmarks drive HabitPanda itself, by bundle ID.
@main
struct BenchmarkHostApp: App {
    var body: some Scene {
        WindowGroup { Text("HabitPanda benchmarks") }
    }
}
