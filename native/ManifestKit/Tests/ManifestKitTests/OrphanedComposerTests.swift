// Orphaned composer tests (lane N7, native-build-lanes, orphan-entry-takes-one-input,
// envelope-names-match-normname, orphaned-mail-never-decides).
//
// One input records an envelope. A tap on a suggestion adds a card, a second tap bumps
// it, and the return key records anything not in the ledger. Each composer keeps its own
// draft (key: the envelope id, or new). Cancel keeps the draft, and only Save ends it.
// Recording an envelope checks nothing in. The contract is in OrphanedTestSupport.swift.
//
// Fake fixtures only. These tests read no Keychain item.

import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class OrphanedComposerTests: XCTestCase {
    // MARK: input rules (the web composer, EnvelopeComposer in src/app.jsx)

    /// "Add as Typed" compares normalized names, as the web's exactHit does: a smart quote, case and punctuation are no difference.
    func testATypedNameThatNormalizesToASuggestionIsExact() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()

        for typed in ["Urza\u{2019}s Saga", "urza's  saga", " URZA-S SAGA "] {
            let got = await model.search(for: typed)
            XCTAssertEqual(got.found.map(\.name), ["Urza's Saga"], typed)
            XCTAssertTrue(got.exact, "\(typed) is Urza's Saga, so Add as Typed stays hidden")
        }
        let part = await model.search(for: "urza")
        XCTAssertFalse(part.exact, "a partial name still offers Add as Typed")
    }

    /// The web saves note.trim().
    func testSaveTrimsTheNoteOnANewAndAnEditedEnvelope() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Urza's Saga", 1)])]])
        let (model, _) = try await box.open()

        try await model.addName("Urza's Saga", for: .new)
        model.setNote("  from Ann  ", for: .new)
        try await model.save(.new)
        model.setNote("\u{00A0}blue mailer ", for: .edit("e1"))
        try await model.save(.edit("e1"))

        let notes = try box.savedEnvelopes().compactMap { $0["note"] as? String }.sorted()
        XCTAssertEqual(notes, ["blue mailer", "from Ann"])
    }

    /// The web's note is a one-line input, which drops line breaks.
    func testTheNoteTakesNoLineBreak() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()

        model.setNote("from\r\nAnn\n", for: .new)
        XCTAssertEqual(model.draft(for: .new).note, "fromAnn")
    }

    func testSaveNamesTheEditAndSaysWhyItIsOff() {
        XCTAssertEqual(OrphanedModel.saveTitle(.new), "Save Envelope")
        XCTAssertEqual(OrphanedModel.saveTitle(.edit("e1")), "Save Changes")
        XCTAssertEqual(OrphanedModel.saveReason(cards: 0), "Add a card first.")
        XCTAssertEqual(OrphanedModel.saveReason(cards: 1), "")
    }

    // MARK: suggestions

    /// The input suggests cards that are still outstanding. Each check-in lowers the count
    /// and the seller count, and a card nobody owes any more is not suggested.
    func testSuggestionsListOnlyCardsStillOutstanding() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, store) = try await box.open()

        var found = await model.suggestions(for: "bolt")
        XCTAssertEqual(
            found, [Suggestion(name: "Lightning Bolt", qty: 3, sellerCount: 3)],
            "Lightning Bolt is owed by three sellers, one copy each")
        found = await model.suggestions(for: "bolt lightning")
        XCTAssertEqual(found.map(\.name), ["Lightning Bolt"], "every token must match, in any order")

        try store.commitReceived(OrphanedSandbox.a1Bolt, count: 1)
        try await model.load()
        found = await model.suggestions(for: "bolt")
        XCTAssertEqual(
            found, [Suggestion(name: "Lightning Bolt", qty: 2, sellerCount: 2)],
            "one copy in leaves two owed by two sellers")

        try store.commitReceived("B1|0|pLightningBolt", count: 1)
        try store.commitReceived(OrphanedSandbox.c1Bolt, count: 1)
        try await model.load()
        found = await model.suggestions(for: "bolt")
        XCTAssertEqual(found, [], "a card nobody owes any more is not suggested")
    }

    // MARK: one input

    /// A tap adds a card at the front. A second tap bumps its count and moves it to the top.
    /// The input clears after each add, so the keyboard never has to drop.
    func testATapAddsACardAndASecondTapBumpsIt() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()
        model.open(.new)

        model.setInput("bolt", for: .new)
        try await model.addName("Lightning Bolt", for: .new)
        XCTAssertEqual(model.draft(for: .new).entries, orphanedCards(("Lightning Bolt", 1)), "a tap adds one copy")
        XCTAssertEqual(model.draft(for: .new).input, "", "the input clears after an add")

        try await model.addName("Lightning Bolt", for: .new)
        XCTAssertEqual(model.draft(for: .new).entries, orphanedCards(("Lightning Bolt", 2)), "a second tap bumps the count")

        try await model.addName("Counterspell", for: .new)
        XCTAssertEqual(
            model.draft(for: .new).entries, orphanedCards(("Counterspell", 1), ("Lightning Bolt", 2)), "a new card goes to the front")

        try await model.addName("Lightning Bolt", for: .new)
        XCTAssertEqual(
            model.draft(for: .new).entries, orphanedCards(("Lightning Bolt", 3), ("Counterspell", 1)),
            "a bumped card jumps to the top")
    }

    /// iOS smart punctuation types a curly apostrophe. The ledger keeps a straight one.
    /// Both reach the same card after normName, so the second add bumps the first.
    func testTypedNameMatchesAfterNormalizing() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()
        model.open(.new)

        try await model.addName("Urza's Saga", for: .new)
        try await model.addName("Urza\u{2019}s Saga", for: .new)

        XCTAssertEqual(
            model.draft(for: .new).entries, orphanedCards(("Urza's Saga", 2)),
            "a curly and a straight apostrophe are one card, and the first spelling stays")
        let found = await model.suggestions(for: "urza")
        XCTAssertEqual(found.map(\.name), ["Urza's Saga"], "the suggestion finds the straight spelling")
    }

    /// The return key records a name that is not in the ledger, trimmed, as typed.
    /// A blank input and a punctuation-only input add nothing.
    func testReturnRecordsANameNotInTheLedgerAsTyped() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()
        model.open(.new)

        model.setInput("  Mystery Card ", for: .new)
        try await model.addName(model.draft(for: .new).input, for: .new)
        XCTAssertEqual(model.draft(for: .new).entries, orphanedCards(("Mystery Card", 1)), "a typed name is recorded, trimmed")
        XCTAssertEqual(model.draft(for: .new).input, "", "the input clears")

        try await model.addName("   ", for: .new)
        try await model.addName("!!!", for: .new)
        XCTAssertEqual(model.draft(for: .new).entries, orphanedCards(("Mystery Card", 1)), "a blank or punctuation-only name adds nothing")
    }

    // MARK: a suggestion tap does not wait on the engine

    /// A model whose engine counts its normName calls. The count lives in the bundle, so the test reads it
    /// back through the engine like any other rule constant.
    private func countedComposer() async throws -> (model: OrphanedModel, normCalls: () async throws -> Int) {
        let probe = try probeBundleFile(
            "Rules.normCalls=0;(function(f){Rules.normName=function(s){Rules.normCalls++;return f(s)}})(Rules.normName)",
            for: self)
        let engine = try RulesEngine(bundleURL: probe)
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open(engine: engine)
        model.open(.new)
        return (model, {
            let json = try await engine.constant("normCalls")
            return try XCTUnwrap(Int(json))
        })
    }

    /// A name already in the suggestion pool adds with no normName call, so Save is ready the moment the
    /// card shows. A hop to the rules actor first left Save disabled while the app looked idle.
    /// Task.immediate runs addName up to its first suspension, so a draft already written when it
    /// returns shows that no hop came first.
    func testASuggestionTapWritesTheDraftBeforeAnyEngineCall() async throws {
        let (model, normCalls) = try await countedComposer()
        let before = try await normCalls()

        let tap = Task.immediate { try await model.addName("Lightning Bolt", for: .new) }
        XCTAssertEqual(
            model.draft(for: .new).entries, orphanedCards(("Lightning Bolt", 1)), "the draft is written before the tap returns")
        try await tap.value

        let bump = Task.immediate { try await model.addName("Lightning Bolt", for: .new) }
        XCTAssertEqual(model.draft(for: .new).entries, orphanedCards(("Lightning Bolt", 2)), "a second tap bumps with no wait too")
        try await bump.value

        let after = try await normCalls()
        XCTAssertEqual(after, before, "a name in the pool never reaches normName")
    }

    /// A typed name that is not in the pool still goes through normName: the ledger holds no key for it.
    func testATypedNameNotInThePoolStillGoesThroughTheEngine() async throws {
        let (model, normCalls) = try await countedComposer()
        let before = try await normCalls()

        try await model.addName("Mystery Card", for: .new)

        let after = try await normCalls()
        XCTAssertGreaterThan(after, before, "anchor: the counter counts a normName call")
        XCTAssertEqual(model.draft(for: .new).entries, orphanedCards(("Mystery Card", 1)), "the name still lands once the engine answers")
    }

    // MARK: save

    /// Save records the envelope at the top of the pile, writes it to the file, and checks
    /// nothing in. The draft ends and the composer closes.
    func testSaveRecordsAnEnvelopeAndChecksNothingIn() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, store) = try await box.open()
        let before = store.generation
        model.open(.new)
        try await model.addName("Lightning Bolt", for: .new)
        try await model.addName("Lightning Bolt", for: .new)
        model.setNote("9400 1111 0000", for: .new)
        box.clock.t = OrphanedSandbox.t0 + 1_000

        try await model.save(.new)

        XCTAssertEqual(model.envelopes.map(\.entries), [orphanedCards(("Lightning Bolt", 2))], "the model lists the new envelope")
        let rec = try box.savedEnvelopes()
        XCTAssertEqual(rec.count, 1, "the file holds one envelope")
        let e = try XCTUnwrap(rec.first)
        XCTAssertFalse((e["id"] as? String ?? "").isEmpty, "the envelope has an id")
        XCTAssertEqual(e["createdAt"] as? Double, OrphanedSandbox.t0 + 1_000, "createdAt is the store's clock")
        XCTAssertEqual(e["updatedAt"] as? Double, OrphanedSandbox.t0 + 1_000, "updatedAt is the store's clock")
        XCTAssertEqual(e["note"] as? String, "9400 1111 0000")
        XCTAssertEqual(OrphanedSandbox.entries(of: e), orphanedCards(("Lightning Bolt", 2)))
        XCTAssertEqual((e["photos"] as? [Any])?.count, 0, "a new envelope holds no photos")
        XCTAssertNil(e["deletedAt"], "a new envelope is live")
        XCTAssertGreaterThan(store.generation, before, "a save bumps the generation the sync client reads")
        XCTAssertEqual(try box.savedReceived(), [String: Int](), "recording checks no card in")
        XCTAssertEqual(try box.savedReceivedAt(), [String: Double](), "recording stamps no check-in time")
        XCTAssertNil(model.composing, "Save closes the composer")
        XCTAssertEqual(model.draft(for: .new), EnvelopeDraft(input: "", entries: [], note: ""), "Save ends the draft")

        // The next envelope sits above it.
        box.clock.t = OrphanedSandbox.t0 + 2_000
        model.open(.new)
        try await model.addName("Counterspell", for: .new)
        try await model.save(.new)
        XCTAssertEqual(
            try box.savedEnvelopes().map { OrphanedSandbox.entries(of: $0) },
            [orphanedCards(("Counterspell", 1)), orphanedCards(("Lightning Bolt", 2))], "newest first in the file")
        XCTAssertEqual(model.envelopes.map(\.entries), [orphanedCards(("Counterspell", 1)), orphanedCards(("Lightning Bolt", 2))], "and in the pile")
    }

    /// Two envelopes recorded at one instant still get two ids (web: newEnvelopeId has a sequence).
    func testTwoSavesAtOneInstantGetDistinctIds() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()
        for name in ["Lightning Bolt", "Counterspell"] {
            model.open(.new)
            try await model.addName(name, for: .new)
            try await model.save(.new)
        }
        let ids = try box.savedEnvelopes().compactMap { $0["id"] as? String }
        XCTAssertEqual(ids.count, 2, "two envelopes were recorded")
        XCTAssertEqual(Set(ids).count, 2, "the two ids differ")
    }

    // MARK: edit

    /// Editing keeps the id, createdAt, photos and any field the client does not name,
    /// and it stamps a fresh updatedAt so the edit beats a stale copy in a merge. A photos
    /// array that holds a non-string beside a real id keeps that id through the edit.
    func testEditKeepsIdCreatedAtPhotosAndUnknownFields() async throws {
        let box = try makeOrphanedSandbox()
        let created = OrphanedSandbox.t0 - OrphanedSandbox.day
        try box.write(extra: ["envelopes": [
            // A non-string entry sits beside the real photo id.
            OrphanedSandbox.env("e1", [("Lightning Bolt", 1)], created: created, updated: OrphanedSandbox.t0 - 1_000, note: "old",
                        extra: ["colour": "manila", "photos": [1, "pho-x"] as [Any]]),
        ]])
        let (model, _) = try await box.open()
        XCTAssertEqual(model.envelopes.map(\.id), ["e1"], "the envelope is live, so the composer can edit it")

        model.open(.edit("e1"))
        XCTAssertEqual(
            model.draft(for: .edit("e1")),
            EnvelopeDraft(input: "", entries: orphanedCards(("Lightning Bolt", 1)), note: "old", photos: ["pho-x"]),
            "an edit composer starts on the saved envelope, its string photo id included")
        try await model.addName("Counterspell", for: .edit("e1"))
        model.setNote("new", for: .edit("e1"))
        box.clock.t = OrphanedSandbox.t0 + 5_000
        try await model.save(.edit("e1"))

        XCTAssertEqual(try box.savedEnvelopes().count, 1, "an edit does not add a second envelope")
        let e = try box.savedEnvelope("e1")
        XCTAssertEqual(OrphanedSandbox.entries(of: e), orphanedCards(("Counterspell", 1), ("Lightning Bolt", 1)), "the edit is saved")
        XCTAssertEqual(e["note"] as? String, "new")
        XCTAssertEqual(e["updatedAt"] as? Double, OrphanedSandbox.t0 + 5_000, "an edit stamps a fresh updatedAt")
        XCTAssertEqual(e["createdAt"] as? Double, created, "an edit keeps createdAt")
        XCTAssertEqual((e["photos"] as? [Any] ?? []).compactMap { $0 as? String }, ["pho-x"],
                       "an edit keeps the string photo id beside the non-string entry")
        XCTAssertEqual(e["colour"] as? String, "manila", "an edit keeps a field the client does not name")
        XCTAssertEqual(model.envelopes.map(\.note), ["new"])
    }

    // MARK: drafts

    /// Opening a second composer never loses the first one's draft. Each target has its own.
    func testEachComposerKeepsItsOwnDraft() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Lightning Bolt", 1)], note: "saved")]])
        let (model, _) = try await box.open()

        model.open(.new)
        model.setInput("coun", for: .new)
        try await model.addName("Counterspell", for: .new)
        model.setInput("pat", for: .new)
        model.open(.edit("e1"))
        model.setInput("pon", for: .edit("e1"))
        try await model.addName("Ponder", for: .edit("e1"))

        XCTAssertEqual(
            model.draft(for: .new), EnvelopeDraft(input: "pat", entries: orphanedCards(("Counterspell", 1)), note: ""),
            "the new-envelope draft survived opening the second composer")
        XCTAssertEqual(
            model.draft(for: .edit("e1")),
            EnvelopeDraft(input: "", entries: orphanedCards(("Ponder", 1), ("Lightning Bolt", 1)), note: "saved"),
            "the edit draft is its own")
        XCTAssertEqual(model.composing, .edit("e1"), "the second composer is the open one")
    }

    /// Cancel closes the composer and keeps its draft, so reopening finds the work.
    /// Only Save ends a draft. Nothing is written to the file by typing or by Cancel.
    func testCancelKeepsTheDraftAndOnlySaveEndsIt() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, store) = try await box.open()
        let bytes = try box.bytes()

        model.open(.new)
        try await model.addName("Lightning Bolt", for: .new)
        model.setInput("coun", for: .new)
        model.setNote("tape on the flap", for: .new)
        model.cancel()

        XCTAssertNil(model.composing, "Cancel closes the composer")
        let kept = EnvelopeDraft(input: "coun", entries: orphanedCards(("Lightning Bolt", 1)), note: "tape on the flap")
        XCTAssertEqual(model.draft(for: .new), kept, "Cancel keeps the draft")
        XCTAssertEqual(try box.bytes(), bytes, "a draft is never written to the ledger")
        XCTAssertEqual(store.generation, 0, "typing and Cancel are not edits")

        model.open(.new)
        XCTAssertEqual(model.composing, .new)
        XCTAssertEqual(model.draft(for: .new), kept, "reopening finds the same draft")

        try await model.save(.new)
        XCTAssertEqual(model.draft(for: .new), EnvelopeDraft(input: "", entries: [], note: ""), "Save ends the draft")
    }

    // MARK: photos

    /// An envelope reads the photo ids its record names. A record with no photo field reads as none.
    func testAnEnvelopeReadsItsPhotosFromTheRecord() async throws {
        let box = try makeOrphanedSandbox()
        var bare = OrphanedSandbox.env("e2", [("Counterspell", 1)])
        bare.removeValue(forKey: "photos")
        try box.write(extra: ["envelopes": [
            OrphanedSandbox.env("e1", [("Lightning Bolt", 1)], photos: ["pho-1", "pho-2"]),
            bare,
        ]])
        let (model, _) = try await box.open()

        XCTAssertEqual(model.envelopes.map(\.id), ["e1", "e2"], "both envelopes are listed")
        XCTAssertEqual(model.envelopes.first(where: { $0.id == "e1" })?.photos, ["pho-1", "pho-2"],
                       "an envelope reads the photo ids in its record")
        XCTAssertEqual(model.envelopes.first(where: { $0.id == "e2" })?.photos, [],
                       "an envelope with no photo field reads as none")
    }

    /// addPhoto and removePhoto change the draft only. Typing a photo writes nothing until Save.
    func testAddAndRemovePhotoEditTheDraftOnly() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()
        model.open(.new)
        XCTAssertEqual(model.composing, .new, "the new-envelope composer is open")
        let bytes = try box.bytes()

        model.addPhoto("pho-a-1", for: .new)
        model.addPhoto("pho-b-1", for: .new)
        XCTAssertEqual(model.draft(for: .new).photos, ["pho-a-1", "pho-b-1"], "addPhoto appends to the draft")
        model.removePhoto("pho-a-1", for: .new)
        XCTAssertEqual(model.draft(for: .new).photos, ["pho-b-1"], "removePhoto takes that photo out of the draft")
        XCTAssertEqual(try box.bytes(), bytes, "a photo on a draft is written by Save, not by adding it")
    }

    /// Save writes the draft's photos to a new envelope, so the envelope is not saved with an empty list.
    func testSaveRecordsTheDraftsPhotosOnANewEnvelope() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()
        model.open(.new)
        try await model.addName("Lightning Bolt", for: .new)
        model.addPhoto("pho-a-1", for: .new)
        model.addPhoto("pho-b-1", for: .new)

        try await model.save(.new)

        XCTAssertEqual(model.envelopes.first?.photos, ["pho-a-1", "pho-b-1"], "the model lists the photos it saved")
        let saved = try box.savedEnvelopes()
        let e = try XCTUnwrap(saved.first)
        XCTAssertEqual(e["photos"] as? [String], ["pho-a-1", "pho-b-1"], "the new envelope keeps the photos its draft holds")
    }

    /// An edit composer starts with the photos its live record names.
    func testTheEditDraftStartsWithTheRecordsPhotos() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Lightning Bolt", 1)], photos: ["pho-1", "pho-2"])]])
        let (model, _) = try await box.open()
        XCTAssertEqual(model.envelopes.map(\.id), ["e1"], "the envelope is live, so the composer can edit it")

        XCTAssertEqual(model.draft(for: .edit("e1")).photos, ["pho-1", "pho-2"], "the edit draft seeds from the record")
    }

    /// An edit saves the draft's photos: a removed photo leaves the record, an added one joins it, and updatedAt moves.
    func testEditSavesTheDraftsPhotosAndBumpsUpdatedAt() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [
            OrphanedSandbox.env("e1", [("Lightning Bolt", 1)], updated: OrphanedSandbox.t0 - 1_000,
                                photos: ["pho-1", "pho-2"]),
        ]])
        let (model, _) = try await box.open()
        XCTAssertEqual(model.envelopes.map(\.id), ["e1"], "the envelope is live, so the composer can edit it")
        model.open(.edit("e1"))
        model.removePhoto("pho-1", for: .edit("e1"))
        model.addPhoto("pho-3", for: .edit("e1"))
        box.clock.t = OrphanedSandbox.t0 + 5_000

        try await model.save(.edit("e1"))

        let e = try box.savedEnvelope("e1")
        XCTAssertEqual(e["photos"] as? [String], ["pho-2", "pho-3"],
                       "the save writes the draft's photos, so the removed one leaves the record")
        XCTAssertEqual(e["updatedAt"] as? Double, OrphanedSandbox.t0 + 5_000, "an edit stamps a fresh updatedAt")
        XCTAssertEqual(try box.savedEnvelopes().count, 1, "an edit does not add an envelope")
    }

    /// Cancel closes the composer and keeps the draft's photos, as it keeps the draft's text.
    func testCancelKeepsThePhotosInTheDraft() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let (model, _) = try await box.open()
        model.open(.new)
        model.addPhoto("pho-a-1", for: .new)

        model.cancel()

        XCTAssertNil(model.composing, "Cancel closes the composer")
        XCTAssertEqual(model.draft(for: .new).photos, ["pho-a-1"], "Cancel keeps the draft's photos")
        model.open(.new)
        XCTAssertEqual(model.draft(for: .new).photos, ["pho-a-1"], "reopening finds the same photo")
    }

    /// Discard leaves a tombstone with its photos emptied (LedgerStore.discardEnvelope). An existing behaviour, pinned as a control.
    func testDiscardStillEmptiesThePhotosOfTheTombstone() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Lightning Bolt", 1)], photos: ["pho-1"])]])
        let (model, _) = try await box.open()
        XCTAssertEqual(model.envelopes.map(\.id), ["e1"], "the envelope is live before the discard")

        try await model.discard(envelope: "e1")

        let e = try box.savedEnvelope("e1")
        XCTAssertNotNil(e["deletedAt"], "the discard leaves a tombstone")
        XCTAssertEqual((e["photos"] as? [Any])?.count, 0, "the tombstone holds no photos")
    }
}
