import Foundation
import PlayerCore

/// Build-time feature switches.
enum Features {
    /// The extras that need the one-time unlock. Empty: everything is open to everyone and the
    /// unlock screen never shows. To lock one, add it here, e.g. `[.stats, .themes]`.
    /// Everything not in `Extra` (playback, notes, bookmarks, sharing notes…) is always open.
    static let needingUnlock: Set<Extra> = []

    /// Syncs where each playlist was left off through iCloud. Needs the iCloud key-value
    /// capability, which a personal (free) signing team can't use, so it stays off until
    /// the entitlement in `project.yml` is turned on.
    static let iCloudSync = false

    /// Shows the optional tips ("Support Lectern") on the unlock and Appearance screens.
    /// Needs the tip products set up in App Store Connect first.
    static let tips = false

    /// The AI connector (Library › sparkles): lets Claude or ChatGPT read playlists the person shares
    /// and add topics. Shown in development and TestFlight builds; hidden in App Store builds until
    /// the App Store privacy label and PRIVACY.md cover it.
    static var aiConnector: Bool {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
            || !(Bundle.main.appStoreReceiptURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false)
        #endif
    }

    /// Where the connector runs (connector/ in the repo, on Cloudflare's free plan).
    static let connectorBaseURL = URL(string: "https://lectern-connector.lectern-connector.workers.dev")!

    /// UI tests launch with this to check the locked state of every extra.
    static let lockAllForTestsArgument = "-uitest-lock-extras"

    /// `needingUnlock`, or every extra when a UI test asks for the locked state.
    static var effectiveNeedingUnlock: Set<Extra> {
        ProcessInfo.processInfo.arguments.contains(lockAllForTestsArgument) ? Set(Extra.allCases) : needingUnlock
    }
}
