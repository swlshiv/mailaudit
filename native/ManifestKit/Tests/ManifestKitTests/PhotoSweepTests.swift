// Photo sweep tests (debt native-photo-sweep-unbuilt; decisions orphan-sweep-drops-unused-photos,
// photo-sweep-two-guards, photo-ids-unreadable-local, orphan-entry-takes-one-input).
//
// The sweep deletes stored photos, so each case is about what must survive. A blob goes only when
// nothing holds it: no live envelope names it, no draft (open or closed) holds it, and no guard holds
// the sweep. The guards are an undo that is live, an open composer, and a sync that is out. They are
// checked again after the 2000 ms wait. A ledger that did not load, or a photo folder that cannot be
// read, removes nothing.
//
// The sweeper under test is `Sweeper`, which is PhotoSweeper in the app's Sources. Cases that stay green
// are controls: a sweep that removes only what is unused passes them.

import Foundation
import XCTest
@testable import ManifestKit

/// Records the wait a sweep asks for, so a case checks the 2000 ms and never waits for real time.
/// `syncing` is the sync flag a case flips during the wait.
final class SweepWaitSpy: @unchecked Sendable {
    var asked: [Int] = []
    var syncing = false
}

@MainActor
final class PhotoSweepTests: XCTestCase {
    typealias Kit = PhotoTestKit
    typealias Sweeper = PhotoSweeper

    private let jpeg = PhotoBlob(data: Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]), mime: "image/jpeg")

    /// The photos folder beside the sandbox's ledger, as the app lays it out (native-files-are-frozen).
    private func photoStore(_ box: OrphanedSandbox) throws -> PhotoStore {
        PhotoStore(folder: PhotoStore.folder(besideLedger: box.fileURL), engine: try Kit.engine())
    }

    private func sweeper(
        _ photos: PhotoStore, _ ledger: LedgerStore, _ model: OrphanedModel,
        syncing: @escaping @MainActor () -> Bool = { false },
        sleep: @escaping @Sendable (Int) async -> Void = { _ in }
    ) -> Sweeper {
        Sweeper(photos: photos, ledger: ledger, model: model, syncing: syncing, sleep: sleep)
    }

    // MARK: what the keep set holds

    /// A cancelled composer keeps its draft, so the draft's photo is held by the sweep.
    func testAClosedDraftsPhotoSurvivesTheSweep() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-draft-1", blob: jpeg)
        model.open(.new)
        model.addPhoto("pho-draft-1", for: .new)
        model.cancel()

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-draft-1"]), "a closed draft's photo was swept")
    }

    /// An edit's cancelled composer keeps the photo it added, next to the photo the envelope already names.
    func testAnEditDraftsNewPhotoSurvivesWhenItsComposerCloses() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [
            OrphanedSandbox.env("e1", [("Counterspell", 1)], photos: ["pho-kept-1"]),
        ]])
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-kept-1", blob: jpeg)
        try await photos.put(id: "pho-added-2", blob: jpeg)
        model.open(.edit("e1"))
        model.addPhoto("pho-added-2", for: .edit("e1"))
        model.cancel()

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-added-2", "pho-kept-1"]), "a cancelled edit's new photo was swept")
    }

    /// A live envelope's photo is held, with no draft and no guard in the way.
    func testAnEnvelopePhotoSurvivesTheSweep() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1)], photos: ["pho-env-1"])]])
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-env-1", blob: jpeg)

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-env-1"]), "a live envelope's photo was swept")
    }

    /// A live envelope's photos can hold an entry that is not a string. The id beside it is still a photo
    /// the envelope names, so its blob survives. The unreferenced blob beside it shows that the sweep ran.
    func testAnEnvelopePhotoBesideANonStringEntrySurvivesTheSweep() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [
            OrphanedSandbox.env("e1", [("Counterspell", 1)], extra: ["photos": [1, "pho-mixed-1"] as [Any]]),
        ]])
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-mixed-1", blob: jpeg)
        try await photos.put(id: "pho-stray-1", blob: jpeg)

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after?.contains("pho-stray-1"), false, "anchor: the sweep did not run")
        XCTAssertEqual(after, Set(["pho-mixed-1"]), "a non-string entry in an envelope's photos cost the id beside it its blob")
    }

    /// A blob that stage has written and not yet returned is held by the sweep, so a capture in flight keeps
    /// its photo. Once stage returns, nothing holds it, and the sweep takes it.
    func testAStagedBlobSurvivesTheSweepBeforeStageReturns() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        let sweep = sweeper(photos, ledger, model)
        let capture = PhotoCapture(store: photos, ledger: ledger)
        var seenBeforeSweep: Set<String>?
        var during: Set<String>?
        capture.afterWrite = {
            seenBeforeSweep = await photos.heldIds()
            await sweep.sweepNow()
            during = await photos.heldIds()
        }

        let id = try await capture.stage(Kit.jpeg(width: 8, height: 8))

        XCTAssertEqual(seenBeforeSweep, Set([id]), "anchor: the seam did not run after stage wrote the blob")
        XCTAssertEqual(during, Set([id]), "the sweep took a blob stage had written and not returned")
        await sweep.sweepNow()
        let after = await photos.heldIds()
        XCTAssertEqual(after, Set<String>(), "a staged blob that got no home was kept after stage returned")
    }

    // MARK: what goes

    /// With nothing holding it, a blob goes, and the sweep asks for the 2000 ms the web's sweep waits.
    func testAnUnusedBlobGoesAfterTheTwoSecondWait() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-orphan-1", blob: jpeg)
        let spy = SweepWaitSpy()

        await sweeper(photos, ledger, model, sleep: { ms in spy.asked.append(ms) }).schedule()

        XCTAssertEqual(spy.asked, [2_000], "the sweep waits 2000 ms, as the web's sweep does")
        let after = await photos.heldIds()
        XCTAssertEqual(after, Set<String>(), "an unused blob was left behind")
    }

    /// Assign takes the only card, so the envelope is discarded and its photo is unused. While the Undo
    /// is live, the sweep holds that photo, since Undo brings the envelope back with it.
    func testALiveUndoHoldsTheSweepOverAnAssignedAwayBlob() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1)], photos: ["pho-undo-1"])]])
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-undo-1", blob: jpeg)
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        XCTAssertNotNil(model.undo, "anchor: the assign left an Undo")
        XCTAssertEqual(ledger.photoIDs(), [], "anchor: the assign emptied the envelope's photos")

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-undo-1"]), "the sweep took a blob while the Undo was live")
    }

    /// Once the Undo ends, the same assigned-away photo is unused and the sweep takes it.
    func testAnAssignedAwayBlobGoesOnceTheUndoEnds() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1)], photos: ["pho-undo-1"])]])
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-undo-1", blob: jpeg)
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        model.dismissUndo()
        XCTAssertNil(model.undo, "anchor: the Undo has ended")

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set<String>(), "an assigned-away blob outlived its Undo")
    }

    /// A discarded envelope empties its photos, and with no Undo live the sweep takes them.
    func testADiscardedEnvelopesBlobGoes() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1)], photos: ["pho-disc-1"])]])
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-disc-1", blob: jpeg)
        try await model.discard(envelope: "e1")
        XCTAssertNil(model.undo, "anchor: a discard leaves no Undo")

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set<String>(), "a discarded envelope's blob was kept")
    }

    // MARK: the guards

    /// An open composer can still bring photo ids back, so the sweep holds while it is open.
    func testAnOpenComposerHoldsTheSweep() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-open-1", blob: jpeg)
        model.open(.new)

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-open-1"]), "the sweep ran while a composer was open")
    }

    /// A sync that is out may be downloading blobs the ledger has not caught up with, so the sweep holds.
    func testSyncingHoldsTheSweep() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-sync-1", blob: jpeg)

        await sweeper(photos, ledger, model, syncing: { true }).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-sync-1"]), "the sweep ran while a sync was out")
    }

    /// The guards are checked again after the wait. A composer opened during the 2000 ms holds the sweep.
    func testAComposerOpenedDuringTheWaitHoldsTheSweep() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-wait-1", blob: jpeg)
        let openDuringWait: @Sendable (Int) async -> Void = { _ in
            await MainActor.run { model.open(.new) }
        }

        await sweeper(photos, ledger, model, sleep: openDuringWait).schedule()

        XCTAssertEqual(model.composing, .new, "anchor: the composer opened during the wait")
        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-wait-1"]), "a composer opened during the 2000 ms wait did not hold the sweep")
    }

    /// A sync that starts during the wait is checked again after it, so it holds the sweep.
    func testASyncStartedDuringTheWaitHoldsTheSweep() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-syncwait-1", blob: jpeg)
        let spy = SweepWaitSpy()
        let startSync: @Sendable (Int) async -> Void = { ms in
            spy.asked.append(ms)
            spy.syncing = true
        }

        await sweeper(photos, ledger, model, syncing: { spy.syncing }, sleep: startSync).schedule()

        XCTAssertEqual(spy.asked, [2_000], "anchor: the sweep did not reach the 2000 ms wait")
        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-syncwait-1"]), "a sync that started during the 2000 ms wait did not hold the sweep")
    }

    /// No sync client is not a sync in progress, so the sweep runs.
    func testWithNoSyncClientTheSweepRuns() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let photos = try photoStore(box)
        try await photos.put(id: "pho-nosync-1", blob: jpeg)
        let noClient: SyncClient? = nil

        await sweeper(photos, ledger, model, syncing: { noClient?.syncing ?? false }).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set<String>(), "a missing sync client held the sweep")
    }

    // MARK: what removes nothing

    /// A ledger that never loaded knows no envelope, so an empty keep set would sweep a photo the file names.
    func testALedgerThatNeverLoadedRemovesNothing() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1)], photos: ["pho-unloaded-1"])]])
        let clock = box.clock
        let ledger = LedgerStore(fileURL: box.fileURL, now: { clock.t })
        let model = OrphanedModel(engine: try Kit.engine(), store: ledger)
        let photos = try photoStore(box)
        try await photos.put(id: "pho-unloaded-1", blob: jpeg)
        XCTAssertFalse(ledger.loaded, "anchor: the ledger was never loaded")

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-unloaded-1"]), "a sweep over a ledger that never loaded removed a blob")
    }

    /// A ledger that fails to load names photos the sweep cannot see. The sweep must not take them.
    func testAFailedLedgerLoadRemovesNothing() async throws {
        let box = try makeOrphanedSandbox()
        let unreadable: [String: Any] = [
            "mailday": 2, "items": [Any](),
            "envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1)], photos: ["pho-failed-1"])],
        ]
        try JSONSerialization.data(withJSONObject: unreadable, options: [.sortedKeys]).write(to: box.fileURL)
        let clock = box.clock
        let ledger = LedgerStore(fileURL: box.fileURL, now: { clock.t })
        XCTAssertThrowsError(try ledger.load(), "anchor: the ledger did not load")
        let model = OrphanedModel(engine: try Kit.engine(), store: ledger)
        let photos = try photoStore(box)
        try await photos.put(id: "pho-failed-1", blob: jpeg)

        await sweeper(photos, ledger, model).schedule()

        let after = await photos.heldIds()
        XCTAssertEqual(after, Set(["pho-failed-1"]), "a failed ledger load let the sweep remove a blob it names")
    }

    /// A photo folder that cannot be read is nil, not empty. The sweep neither lists nor removes it.
    func testAnUnreadablePhotoFolderRemovesNothing() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, ledger) = try await box.open()
        let folder = PhotoStore.folder(besideLedger: box.fileURL)
        try Data("a file where the folder should be".utf8).write(to: folder)
        let photos = PhotoStore(folder: folder, engine: try Kit.engine())
        let held = await photos.heldIds()
        XCTAssertNil(held, "anchor: the photo folder cannot be read")

        await sweeper(photos, ledger, model).schedule()

        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.path), "the sweep touched an unreadable photo folder")
    }
}
