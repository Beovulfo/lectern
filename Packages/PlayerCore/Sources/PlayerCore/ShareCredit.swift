import Foundation

/// The small credit line that goes with everything shared from the app.
public enum ShareCredit {
    /// The App Store page, once the app is published there. Nil until then.
    public static let appStoreURL: String? = nil

    /// "Shared with Lectern", followed by the App Store link once there is one.
    public static var line: String {
        ["Shared with Lectern", appStoreURL].compactMap { $0 }.joined(separator: " · ")
    }
}
