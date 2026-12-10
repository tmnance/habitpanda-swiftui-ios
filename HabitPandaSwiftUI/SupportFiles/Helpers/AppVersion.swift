import Foundation

// The version About shows, with the build: "v0.1.0 (20261210.1532)". `make device` sets the build number to the
// time of the build, so the build is what tells installs to the phone apart.
enum AppVersion {
    static func text(infoDictionary info: [String: Any]?) -> String {
        guard let version = info?["CFBundleShortVersionString"] as? String else {
            return ""
        }
        guard let build = info?["CFBundleVersion"] as? String else {
            return "v\(version)"
        }
        return "v\(version) (\(build))"
    }
}
