/// The advisory line on the working screens (ruled-head-one-advisory-entrance): which state it names, and its words.
/// Both are the web's (src/app.jsx `syncBroken` and `syncSays`). The Ledger tab's Sync row reads the same answer.
public enum SyncLine {
    /// nil is no line. The first match wins. `advisory` is SyncClient's syncStatus code. `hasKey` nil is
    /// "not looked", which is not "no key". The limit `staleMs` is SYNC_STALE_MS from the rules bundle.
    public static func code(advisory: String?, photosUnreadable: Bool, hasKey: Bool?, panelOpen: Bool,
                            lastSyncAt: Double?, now: Double, staleMs: Double) -> String? {
        if let advisory { return advisory }
        if photosUnreadable { return "photos-unreadable" }
        guard let hasKey else { return nil }
        if !hasKey { return panelOpen ? nil : "sync-key" }
        if let lastSyncAt, now - lastSyncAt > staleMs { return "stale" }
        return nil
    }

    /// The web's wording, with its " \u{2014} tap to fix": the line opens the Ledger tab's Sync panel. The no-key
    /// line has no tail, because native has no field to paste a key into (native-key-via-url-scheme).
    public static func text(for code: String?, lastSyncAt: Double?) -> String? {
        let tail = " \u{2014} tap to fix"
        return switch code {
        case "unknown": "The sync server could not be reached" + tail
        case "no-access": "This device\u{2019}s sync key was refused" + tail
        case "too-big": "The ledger is too big for the sync server" + tail
        case "bad-shape": "The sync server refused this ledger\u{2019}s shape, so it is not backed up."
        case "photos-unreadable": "This device\u{2019}s photos could not be read, so no new photos were backed up" + tail
        case "sync-key": "This device has no sync key"
        case "stale": lastSyncAt.map { "Not backed up since \(SyncPanel.isoDay($0))" + tail }
        default: nil
        }
    }
}
