// Test-only stand-in for the planned PhotoSweeper (debt native-photo-sweep-unbuilt). It lets the
// sweep cases compile on the current head, so they go red on an assert and not on a missing name.
//
// It does the stale plan: the keep set is the ledger's photo ids only. It has no guards (undo, composer,
// sync), no draft keep, and no re-check after the wait. The cases in PhotoSweepTests.swift that go red
// name what it lacks.
//
// When the builder lands PhotoSweeper in Sources, it points `typealias Sweeper` in PhotoSweepTests.swift
// at PhotoSweeper and deletes this file in the same commit.

import Foundation
@testable import ManifestKit

@MainActor
final class PhotoSweeperStale {
    private let photos: PhotoStore
    private let ledger: LedgerStore
    private let model: OrphanedModel
    private let syncing: @MainActor () -> Bool
    private let sleep: @Sendable (Int) async -> Void

    init(
        photos: PhotoStore, ledger: LedgerStore, model: OrphanedModel,
        syncing: @escaping @MainActor () -> Bool, sleep: @escaping @Sendable (Int) async -> Void
    ) {
        self.photos = photos
        self.ledger = ledger
        self.model = model
        self.syncing = syncing
        self.sleep = sleep
    }

    func schedule() async {
        await sleep(2_000)
        await sweepNow()
    }

    func sweepNow() async {
        guard let held = await photos.heldIds() else { return }
        let keep = Set(ledger.photoIDs())
        for id in held.subtracting(keep) {
            try? await photos.remove(id: id)
        }
    }
}
