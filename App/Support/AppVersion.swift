import Foundation

/// The app's version, read from Info.plist (set by MARKETING_VERSION and CURRENT_PROJECT_VERSION in project.yml).
enum AppVersion {
    static var marketing: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
    }

    /// "Lectern 0.2.0 (2)"
    static var displayString: String { "Lectern \(marketing) (\(build))" }
}
