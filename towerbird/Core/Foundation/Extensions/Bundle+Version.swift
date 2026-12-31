import Foundation

extension Bundle {
    var version: String { object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0" }

    var versionAndBuild: String {
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }

    var versionTitle: String { String(localized: "Version \(versionAndBuild)") }
}
