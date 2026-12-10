import Foundation
import Testing

@testable import HabitPandaSwiftUI

/// What the phone shows of the app's name and version. Each install to the phone gets its own build number from
/// `make device`, so About shows the build as well as the version.
@Suite struct AppVersionTests {
    @Test func aboutShowsTheVersionAndTheBuild() {
        let info: [String: Any] = ["CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "20261210.1532"]
        #expect(AppVersion.text(infoDictionary: info) == "v0.1.0 (20261210.1532)")
    }

    @Test func aboutShowsTheVersionAloneWhenThereIsNoBuild() {
        #expect(AppVersion.text(infoDictionary: ["CFBundleShortVersionString": "0.1.0"]) == "v0.1.0")
    }

    @Test func aboutShowsNothingWhenThereIsNoVersion() {
        #expect(AppVersion.text(infoDictionary: nil) == "")
        #expect(AppVersion.text(infoDictionary: ["CFBundleVersion": "1"]) == "")
    }

    /// The app hosts the tests, so its Info.plist is the main bundle's.
    @Test func thePhoneShowsHabitPanda() {
        #expect(Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String == "HabitPanda")
    }
}
