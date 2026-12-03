import Foundation

/// The words the photo screens show, and when a lost photo is flagged. The text is the web's
/// (src/app.jsx: PHOTO_SAYS, NO_PHOTO_BACKUP, LOST_PHOTO_SAYS, LOST_GRACE_MS).
public enum PhotoNotice {
    public static let lostSays = "Photo lost: neither this device nor the backup has it."
    /// A photo made this recently may still be uploading from the device that took it.
    public static let graceMs: Double = 7 * 86_400_000

    private static let backupLine =
        "Some photos are not backed up yet. They stay on this device and sync again on their own."
    private static let unreadableLine = "This device\u{2019}s photos could not be read, so no new photos were backed up."

    /// Flagged only when it is in the lost set, no photo store here holds it, and it is older than the grace.
    public static func showsLost(id: String, createdAt: Double, now: Double, lost: Set<String>, held: Bool) -> Bool {
        lost.contains(id) && !held && now - createdAt > graceMs
    }

    /// pushPhotos' order: unreadable, a Stop (silent), an unknown list, a failed upload, then a too-big
    /// photo, which the still-to-go line replaces when both hold.
    public static func pushLine(_ r: PhotoSyncReport) -> String? {
        if r.unreadable { return unreadableLine }
        if r.stopped { return nil }
        if !r.known { return backupLine }
        if r.failed { return r.pushed.isEmpty ? backupLine : "\(r.pushed.count) of \(r.batch) photos synced. \(backupLine)" }
        if r.left > 0 {
            return "\(r.pushed.count) photos sent \u{00B7} \(r.left) still to go \u{2014} they send on the next sync."
        }
        return r.tooBig.isEmpty ? nil : backupLine
    }

    /// pullPhotos shows no line for an unreadable store (the screen shows the ledger advisory), and a pull names no photo lost.
    public static func pullLine(_ r: PhotoSyncReport) -> String? {
        if r.unreadable || r.stopped { return nil }
        if !r.known { return backupLine }
        return r.left > 0 ? "\(r.left) more will arrive on the next sync." : nil
    }
}
