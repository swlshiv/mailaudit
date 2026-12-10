import Foundation

/// Removes the stored photos that nothing names (orphan-sweep-drops-unused-photos). It deletes, so when
/// unsure it keeps: it removes nothing while the ledger is not loaded, an Undo is live, a composer is open
/// or a sync is out, or when the photo folder cannot be read (photo-ids-unreadable-local).
@MainActor
public final class PhotoSweeper {
    private let photos: PhotoStore
    private let ledger: LedgerStore
    private let model: OrphanedModel
    private let syncing: @MainActor () -> Bool
    private let sleep: @Sendable (Int) async -> Void

    public init(
        photos: PhotoStore, ledger: LedgerStore, model: OrphanedModel,
        syncing: @escaping @MainActor () -> Bool, sleep: @escaping @Sendable (Int) async -> Void
    ) {
        self.photos = photos
        self.ledger = ledger
        self.model = model
        self.syncing = syncing
        self.sleep = sleep
    }

    private var clear: Bool { ledger.loaded && model.undo == nil && model.composing == nil && !syncing() }

    /// Waits the web's 2000 ms, then sweeps. Cancel the task to start the wait over: a cancelled one sweeps nothing.
    public func schedule() async {
        guard clear else { return }
        await sleep(2_000)
        guard !Task.isCancelled else { return }
        await sweepNow()
    }

    /// Removes each stored blob that no live envelope, draft or capture in flight holds.
    public func sweepNow() async {
        guard let files = await photos.files() else { return }
        // No await from here down. The guards are read after the listing, and no sync, composer or capture
        // can start between them and a removal. That keeps PhotoSync.pull, which writes blobs before the
        // ledger names them, apart from this (photo-sweep-two-guards).
        guard clear else { return }
        let keep = Set(ledger.photoIDs()).union(model.draftPhotoIDs).union(PhotoCapture.inFlight)
        for file in files where !keep.contains(file.id) { photos.removeFile(named: file.name) }
    }
}
