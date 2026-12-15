/// The extras that can sit behind the one-time unlock. Everything else in Lectern is always open.
public enum Extra: String, CaseIterable, Sendable {
    case stats
    case clips
    case themes
    case sync
}

/// Decides whether an extra is available.
public enum ExtrasAccess {
    /// Available when it doesn't need the unlock, or the unlock was bought.
    public static func isAvailable(_ extra: Extra, needingUnlock: Set<Extra>, unlocked: Bool) -> Bool {
        unlocked || !needingUnlock.contains(extra)
    }
}
