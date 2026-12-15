/// Build-time feature switches.
enum Features {
    /// When `false`, every extra (stats, clip sharing, themes, sync) is open to everyone and
    /// the unlock screen is never shown. When `true`, extras need the one-time unlock.
    static let extrasNeedUnlock = false

    /// Syncs where each playlist was left off through iCloud. Needs the iCloud key-value
    /// capability, which a personal (free) signing team can't use, so it stays off until
    /// the entitlement in `project.yml` is turned on.
    static let iCloudSync = false
}
