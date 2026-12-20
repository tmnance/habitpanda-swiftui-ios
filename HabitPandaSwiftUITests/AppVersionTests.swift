import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What the phone shows of the app's name and version. Each install to the phone gets its own build number from
/// `make device`, so Settings shows the build as well as the version.
@Suite struct AppVersionTests {
    @Test func settingsShowsTheVersionAndTheBuild() {
        let info: [String: Any] = ["CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "20261210.1532"]
        #expect(AppVersion.text(infoDictionary: info) == "HabitPanda 0.1.0\nBuild 20261210.1532")
    }

    @Test func settingsShowsTheVersionAloneWhenThereIsNoBuild() {
        #expect(AppVersion.text(infoDictionary: ["CFBundleShortVersionString": "0.1.0"]) == "HabitPanda 0.1.0")
    }

    @Test func settingsShowsNothingWhenThereIsNoVersion() {
        #expect(AppVersion.text(infoDictionary: nil) == "")
        #expect(AppVersion.text(infoDictionary: ["CFBundleVersion": "1"]) == "")
    }

    /// The app hosts the tests, so its Info.plist is the main bundle's.
    @Test func thePhoneShowsHabitPanda() {
        #expect(Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String == "HabitPanda")
    }
}
