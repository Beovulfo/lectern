/// Build-time feature switches.
enum Features {
    /// When `false`, every extra (stats, clip sharing, themes, sync) is open to everyone and
    /// the unlock screen is never shown. When `true`, extras need the one-time unlock.
    static let extrasNeedUnlock = false
}
