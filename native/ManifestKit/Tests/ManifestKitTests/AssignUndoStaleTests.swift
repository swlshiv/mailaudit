// Assign undo against stale data (debt native-assign-undo-stale; ruling undo-removes-only-its-delta).
//
// Undo runs only while the envelope's record still holds the updatedAt that the assign wrote. A newer
// copy from a server reply, a composer save or a discard after the assign moves it. Then undoAssign
// writes nothing: the ledger bytes and the store generation stay, the Undo notice stays up, and no
// error is set. A Reset or a version restore clears the notice on the next load, and an undo with no
// load in between writes nothing either.
//
// The refusal and Reset and restore cases are red on the old code. The three cases at the end are
// green controls: a remote apply that leaves the envelope alone keeps the notice through a load, and a
// restore or Reset that fails keeps it.
//
// The fake clock moves between the assign and every later write, so an equal stamp cannot let a stale
// Undo through. Fake fixtures only. These tests read no Keychain item.

import Foundation
import Testing
@testable import ManifestKit

@Suite(.serialized) @MainActor
struct AssignUndoStaleTests {
    /// The ledger file and the store generation, read before and after an Undo.
    private struct Written: Equatable {
        let bytes: Data
        let generation: Int
    }

    // MARK: a newer copy from the server, or a discard

    /// The full assign left a tombstone. A newer live copy of the same envelope from a server reply
    /// is what the Undo would overwrite.
    @Test func undoRefusesAFullAssignAfterANewerRemoteCopy() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1)])]])
        let (model, store) = try await box.open()
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        let stamp = try Self.updatedAt(box, "e1")
        try #require(stamp == OrphanedSandbox.t0 + 1_000, "anchor: the full assign tombstoned e1 at the assign's time")

        let remote = try Self.remoteCopy(box) {
            Self.replacing($0, "e1", with: OrphanedSandbox.env("e1", [("Counterspell", 1)], updated: OrphanedSandbox.t0 + 3_000))
        }
        try store.adopt(remote)
        try await model.load()
        box.clock.t = OrphanedSandbox.t0 + 2_000

        try await Self.expectRefused(box, store, model, cause: "a newer live copy of the envelope came from a server reply")
    }

    /// A partial assign shrank the envelope. A composer save of it after the assign is a newer edit,
    /// and the Undo must not write the pre-assign record over it.
    @Test func undoRefusesAPartialAssignAfterAComposerSave() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let (model, store) = try await box.open()
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        let stamp = try Self.updatedAt(box, "e1")
        try #require(stamp == OrphanedSandbox.t0 + 1_000, "anchor: the partial assign stamped the shrunk envelope")

        box.clock.t = OrphanedSandbox.t0 + 2_000
        model.open(.edit("e1"))
        model.setNote("edited in the composer", for: .edit("e1"))
        try await model.save(.edit("e1"))
        let note = try Self.savedEnvelope(box, "e1")["note"] as? String
        try #require(note == "edited in the composer", "anchor: the composer save was written")

        try await Self.expectRefused(box, store, model, cause: "a composer save of the envelope came after the partial assign")
    }

    /// A partial assign, then a discard from a server reply. The Undo must not bring the envelope back.
    @Test func undoRefusesAPartialAssignAfterARemoteDiscard() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let (model, store) = try await box.open()
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        let stamp = try Self.updatedAt(box, "e1")
        try #require(stamp == OrphanedSandbox.t0 + 1_000, "anchor: the partial assign stamped the shrunk envelope")

        let remote = try Self.remoteCopy(box) {
            Self.replacing($0, "e1", with: Self.tombstone("e1", at: OrphanedSandbox.t0 + 3_000))
        }
        try store.adopt(remote)
        try await model.load()
        box.clock.t = OrphanedSandbox.t0 + 2_000

        try await Self.expectRefused(box, store, model, cause: "a discard of the envelope came from a server reply after the partial assign")
    }

    // MARK: a Reset or a version restore

    /// A Reset empties the ledger. The load after it must take the Undo notice down, and the Undo must
    /// write nothing: the pre-assign record it holds is not the ledger's.
    @Test func resetThenLoadClearsTheUndoNoticeAndUndoWritesNothing() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let (model, store) = try await box.open()
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        try #require(model.undo != nil, "anchor: the assign left an Undo notice")
        box.clock.t = OrphanedSandbox.t0 + 2_000

        try store.reset()
        try await model.load()

        #expect(model.undo == nil, "a Reset and a load left the Undo notice up")
        try await Self.expectNoWrite(box, store, model, cause: "an undo after a Reset and a load wrote to the ledger")
    }

    /// Without the load, the Undo still writes nothing after a Reset.
    @Test func undoAfterAResetWithoutALoadWritesNothing() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let (model, store) = try await box.open()
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        box.clock.t = OrphanedSandbox.t0 + 2_000
        try store.reset()
        try #require(store.envelopeRecords().isEmpty, "anchor: the Reset emptied the envelopes")

        try await Self.expectNoWrite(box, store, model, cause: "an undo after a Reset with no load wrote to the ledger")
    }

    /// A version restore brings back the envelope as it was before the assign. The load after it must
    /// take the Undo notice down, and the Undo must write nothing.
    @Test func restoreThenLoadClearsTheUndoNoticeAndUndoWritesNothing() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let versions = VersionStore(directory: VersionStore.folder(besideLedger: box.fileURL), now: { [clock = box.clock] in clock.t })
        let version = try versions.put(try box.bytes(), label: "before reset")
        let (model, store) = try await box.open(versions: versions)
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        try #require(model.undo != nil, "anchor: the assign left an Undo notice")
        box.clock.t = OrphanedSandbox.t0 + 2_000

        try store.restore(version.id)
        try await model.load()

        #expect(model.undo == nil, "a version restore and a load left the Undo notice up")
        try await Self.expectNoWrite(box, store, model, cause: "an undo after a restore and a load wrote to the ledger")
    }

    /// Without the load, the Undo still writes nothing after a version restore.
    @Test func undoAfterARestoreWithoutALoadWritesNothing() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let versions = VersionStore(directory: VersionStore.folder(besideLedger: box.fileURL), now: { [clock = box.clock] in clock.t })
        let version = try versions.put(try box.bytes(), label: "before reset")
        let (model, store) = try await box.open(versions: versions)
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        box.clock.t = OrphanedSandbox.t0 + 2_000
        try store.restore(version.id)
        let restored = try Self.entries(Self.savedEnvelope(box, "e1"))
        try #require(restored == orphanedCards(("Counterspell", 1), ("Black Lotus", 1)), "anchor: the restore put the version's envelope back")

        try await Self.expectNoWrite(box, store, model, cause: "an undo after a restore with no load wrote to the ledger")
    }

    // MARK: controls that must stay green

    /// A remote apply that leaves the envelope alone keeps the Undo through a load, and the Undo still
    /// gives the envelope its cards back. The other device's envelope survives it.
    @Test func aRemoteApplyThatLeavesTheEnvelopeAloneKeepsTheUndo() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [
            OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)]),
            OrphanedSandbox.env("e2", [("Ponder", 1)]),
        ]])
        let (model, store) = try await box.open()
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        let stamp = try Self.updatedAt(box, "e1")
        try #require(stamp == OrphanedSandbox.t0 + 1_000, "anchor: the partial assign stamped e1")

        let remote = try Self.remoteCopy(box) {
            Self.replacing($0, "e2", with: OrphanedSandbox.env("e2", [("Ponder", 1)], updated: OrphanedSandbox.t0 + 1_500, note: "from the other device"))
        }
        try store.adopt(remote)
        try await model.load()
        #expect(model.undo != nil, "a remote apply that leaves e1 alone took the Undo notice down")
        box.clock.t = OrphanedSandbox.t0 + 2_000

        try await model.undoAssign()

        let e1 = try Self.savedEnvelope(box, "e1")
        let e1Stamp = e1["updatedAt"] as? Double
        let e2 = try Self.savedEnvelope(box, "e2")
        let e2Note = e2["note"] as? String
        let received = try box.savedReceived()
        #expect(Self.entries(e1) == orphanedCards(("Counterspell", 1), ("Black Lotus", 1)), "the Undo gave e1 its cards back")
        #expect(e1Stamp == OrphanedSandbox.t0 + 2_000, "the Undo stamped e1 with its own time")
        #expect(received == [String: Int](), "the Undo took back the assign's copy")
        #expect(e2Note == "from the other device", "the other device's envelope survived the Undo")
        #expect(model.undo == nil, "the Undo cleared its notice")
    }

    /// A version restore that fails changes nothing and keeps the Undo notice through a load. The Undo
    /// still runs afterwards.
    @Test func aRestoreThatFailsKeepsTheUndoNotice() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let versions = VersionStore(directory: VersionStore.folder(besideLedger: box.fileURL), now: { [clock = box.clock] in clock.t })
        let (model, store) = try await box.open(versions: versions)
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        box.clock.t = OrphanedSandbox.t0 + 2_000

        #expect(throws: VersionError.unreadable("v-missing")) { try store.restore("v-missing") }
        try await model.load()
        #expect(model.undo != nil, "a restore that failed took the Undo notice down")

        box.clock.t = OrphanedSandbox.t0 + 3_000
        try await model.undoAssign()

        let e1 = try Self.entries(Self.savedEnvelope(box, "e1"))
        #expect(model.undo == nil, "the Undo after the failed restore cleared its notice")
        #expect(e1 == orphanedCards(("Counterspell", 1), ("Black Lotus", 1)), "the Undo after the failed restore gave e1 its cards back")
    }

    /// A Reset that cannot save changes nothing and keeps the Undo notice through a load. The folder is
    /// read-only while the Reset runs, so its save fails.
    @Test func aResetThatFailsKeepsTheUndoNotice() async throws {
        let box = try OrphanedSandbox()
        defer { box.cleanup() }
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Counterspell", 1), ("Black Lotus", 1)])]])
        let (model, store) = try await box.open()
        box.clock.t = OrphanedSandbox.t0 + 1_000
        try await model.assign(envelope: "e1", to: OrphanedSandbox.a1)
        box.clock.t = OrphanedSandbox.t0 + 2_000

        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: box.dir.path)
        var resetFailed = false
        do { try store.reset() } catch { resetFailed = true }
        try #require(resetFailed, "anchor: the Reset could not save into the read-only folder")
        try await model.load()
        #expect(model.undo != nil, "a Reset that failed took the Undo notice down")

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: box.dir.path)
        box.clock.t = OrphanedSandbox.t0 + 3_000
        try await model.undoAssign()

        let e1 = try Self.entries(Self.savedEnvelope(box, "e1"))
        #expect(model.undo == nil, "the Undo after the failed Reset cleared its notice")
        #expect(e1 == orphanedCards(("Counterspell", 1), ("Black Lotus", 1)), "the Undo after the failed Reset gave e1 its cards back")
    }

    // MARK: helpers

    /// undoAssign refuses: it writes nothing, keeps the notice, sets no error, and does not throw.
    /// `cause` names the case in each failure message.
    private static func expectRefused(
        _ box: OrphanedSandbox, _ store: LedgerStore, _ model: OrphanedModel, cause: String
    ) async throws {
        try await expectNoWrite(box, store, model, cause: cause)
        #expect(model.undo != nil, "\(cause): the refused Undo took the notice down")
        #expect(model.error == nil, "\(cause): the refused Undo set an error")
    }

    /// undoAssign writes nothing and does not throw: the ledger file and the store generation stay as
    /// they were.
    private static func expectNoWrite(
        _ box: OrphanedSandbox, _ store: LedgerStore, _ model: OrphanedModel, cause: String
    ) async throws {
        let before = Written(bytes: try box.bytes(), generation: store.generation)
        var thrown: Error?
        do { try await model.undoAssign() } catch { thrown = error }
        #expect(thrown == nil, "\(cause): undoAssign threw \(String(describing: thrown))")
        let after = Written(bytes: try box.bytes(), generation: store.generation)
        let same = after == before
        #expect(same, "\(cause): the ledger file or the store generation changed")
    }

    /// One envelope as the file holds it. A missing one fails the test, which stops it here.
    private static func savedEnvelope(_ box: OrphanedSandbox, _ id: String) throws -> [String: Any] {
        let envelopes = try box.savedEnvelopes()
        return try #require(envelopes.first { ($0["id"] as? String) == id }, "envelope \(id) is in the file")
    }

    private static func updatedAt(_ box: OrphanedSandbox, _ id: String) throws -> Double? {
        try savedEnvelope(box, id)["updatedAt"] as? Double
    }

    private static func entries(_ envelope: [String: Any]) -> [EnvelopeEntry] {
        OrphanedSandbox.entries(of: envelope)
    }

    /// The ledger a server would send: the file as it stands, with `edit` applied to its envelopes.
    private static func remoteCopy(_ box: OrphanedSandbox, _ edit: ([[String: Any]]) -> [[String: Any]]) throws -> Data {
        var doc = try box.saved()
        doc["envelopes"] = edit(doc["envelopes"] as? [[String: Any]] ?? [])
        return try JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys])
    }

    /// The envelope list with the record of `id` replaced by `record`.
    private static func replacing(_ envelopes: [[String: Any]], _ id: String, with record: [String: Any]) -> [[String: Any]] {
        envelopes.map { ($0["id"] as? String) == id ? record : $0 }
    }

    /// The tombstone a discard leaves: deletedAt set, entries and photos emptied.
    private static func tombstone(_ id: String, at time: Double) -> [String: Any] {
        [
            "id": id, "createdAt": OrphanedSandbox.t0 - OrphanedSandbox.day, "updatedAt": time, "deletedAt": time,
            "note": "", "photos": [String](), "entries": [Any](),
        ]
    }
}
