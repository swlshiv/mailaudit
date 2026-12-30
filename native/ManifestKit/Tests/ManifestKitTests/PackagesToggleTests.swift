// Packages check-in toggle through the bundle (lane N5, rules-run-in-javascriptcore,
// no-native-dialogs, never-drop-an-item-silently).
//
// PackagesModel.toggle(key:) asks the bundle's toggleCount for the count to write, and
// writes it through checkIn. The probe below proves that: the bundle is the real
// rules.js plus an override that returns a sentinel. If the model copied the rule
// instead of calling the bundle, the sentinel would never reach the store.
//
// A failed save is surfaced: PackagesModel.checkInError holds the message, so the view
// can show it. The view's `try?` is what drops it today.
//
// The fault cases (toggle rule throws or returns a non-integer; label refresh fails
// after a good save) surface checkInError. The done-state cases assert model.done[key]
// matches the saved count. A throwing isDone does not stop the label refresh: countLabel
// still runs, and checkInError is set (testIsDoneThrowStillRefreshesLabelAndSurfacesError).
//
// Fake fixtures only. No Keychain item is read.

import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class PackagesToggleTests: XCTestCase {
    static let checkedKey = "A1|0|pLightningBolt"
    static let sentinel = 777
    /// Urza's Saga sits alone in D1, so a tap on it touches no other envelope.
    static let urzaLine = "D1|0|pUrzasSaga"
    /// Lightning Bolt and Path to Exile in C1, the envelope the held card and the typed card post to.
    static let heldBoltC1 = "C1|0|pLightningBolt"
    static let pathC1 = "C1|1|pPathtoExile"

    /// A ledger copy in this run's folder (test-temp-standard), removed at teardown.
    func freshLedgerURL() throws -> URL {
        let dir = try PhotoTestKit.tempDir("n5-toggle")
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appending(path: "ledger.json")
        try FileManager.default.copyItem(
            at: RulesGoldenTests.root.appending(path: "shared/fixtures/ledger.json"), to: url)
        return url
    }

    /// The real bundle, with toggleCount overridden to return a sentinel.
    func sentinelBundle() throws -> URL {
        let real = try String(contentsOf: RulesGoldenTests.bundleURL, encoding: .utf8)
        let probe = PhotoTestKit.runFolder
            .appending(path: "n5-toggle-probe-\(UUID().uuidString).js")
        let override = "\n;Rules.toggleCount=function(){return \(Self.sentinel)};\n"
        try (real + override).write(to: probe, atomically: true, encoding: .utf8)
        return probe
    }

    /// The model's toggle writes the bundle's count, not a count the model worked out.
    func testToggleWritesTheCountTheBundleGives() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: try sentinelBundle())
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()

        try await model.toggle(key: Self.checkedKey)

        XCTAssertEqual(store.received()[Self.checkedKey], Self.sentinel,
                       "toggle wrote a count the bundle did not give")
        let obj = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let received = try XCTUnwrap(obj["received"] as? [String: Any])
        XCTAssertEqual(received[Self.checkedKey] as? Int, Self.sentinel, "the saved file did not take the bundle's count")
    }

    /// A successful toggle through the real bundle sets done to match the count it wrote:
    /// a tap on an empty line checks it in (done), a second tap un-checks it (not done).
    func testSuccessfulToggleSetsDoneToMatchTheCount() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()
        XCTAssertEqual(model.done[Self.checkedKey], false, "an empty line is not done")

        try await model.toggle(key: Self.checkedKey)
        XCTAssertEqual(store.received()[Self.checkedKey], 1, "the first tap writes the full quantity")
        XCTAssertEqual(model.done[Self.checkedKey], true, "a saved full line must read as done")

        try await model.toggle(key: Self.checkedKey)
        XCTAssertEqual(store.received()[Self.checkedKey] ?? 0, 0, "the second tap un-checks to zero")
        XCTAssertEqual(model.done[Self.checkedKey], false, "an un-checked line must not read as done")
    }

    /// A failed save is kept on the model, so the view can show it.
    func testFailedSaveSurfacesTheError() async throws {
        let url = try freshLedgerURL()
        let dir = url.deletingLastPathComponent()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()
        XCTAssertNil(model.checkInError, "no error before any check-in")

        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path) }
        do {
            try await model.checkIn(key: Self.checkedKey, count: 1)
            XCTFail("a check-in must throw when the save fails")
        } catch {}

        XCTAssertNotNil(model.checkInError, "a failed save must leave an error the view can show")

        // A later save that works clears the error.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
        try await model.checkIn(key: Self.checkedKey, count: 1)
        XCTAssertNil(model.checkInError, "a successful save must clear the error")
    }

    /// The save fails from here on: an empty folder sits where the ledger file is, so the atomic write cannot land. A case
    /// restores the file by removing the folder. Every failed-tap case uses this one step.
    func breakSaves(_ url: URL) throws {
        try FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    }

    /// Card in Hand's line tap is `tap(key:)`, which drops the throw, and HandScreen reads PackagesModel.checkInError. So this is
    /// the model half of DuoHandUITests.testFailedLineCheckInShowsInHand: a tap whose save fails leaves the failure line that
    /// test expects, and saves nothing. GREEN on main by design: it pins the line's text and the `tap` path, and the UI test
    /// pins that the hand page draws it. The save fails by an empty folder in the ledger file's place, the way
    /// -ManifestUITestLedgerUnwritable fails the app's save, so this also proves that way fails a save.
    func testFailedTapLeavesTheSaveFailureLineAndSavesNothing() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()

        try breakSaves(url)
        await model.tap(key: Self.checkedKey)

        let line = try XCTUnwrap(model.checkInError, "a tap whose save fails must leave a failure line for the hand page")
        XCTAssertTrue(line.hasPrefix("Could not save the check-in."), "the failure line reads \"\(line)\"")
        XCTAssertNil(store.received()[Self.checkedKey], "a failed save must leave the check-in out of the store")
        XCTAssertNil(model.received[Self.checkedKey], "a failed save must leave the check-in out of the model")

        // A tap whose save works clears the line, so the hand page's line goes with it.
        try FileManager.default.removeItem(at: url)
        await model.tap(key: Self.checkedKey)
        XCTAssertNil(model.checkInError, "a good save must clear the failure line")
        XCTAssertEqual(store.received()[Self.checkedKey], 1, "the second tap did not check the line in")
    }

    /// HandScreen's Post runs HandModel.post, then the Packages reload (afterWrite). A line tap that failed left its failure on
    /// checkInError, which HandScreen shows as hand-checkin-error. A Post that saves must clear it. This runs the same two model
    /// calls in that order. The save fails only for the failed tap.
    func testGoodPostClearsTheFailedLineCheckInError() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()
        let hand = HandModel(engine: engine, store: store)
        // Lightning Bolt sits in three open envelopes, so it is held and offers nothing. Path to Exile names one of them.
        try await hand.type("Lightning Bolt")

        try breakSaves(url)
        await model.tap(key: Self.urzaLine)
        XCTAssertNotNil(model.checkInError, "the setup is real: the failed line check-in left its error")

        try FileManager.default.removeItem(at: url)
        try await hand.type("Path to Exile")
        XCTAssertNotNil(hand.offer, "the setup is real: the next card names one envelope, so it offers a post")
        try await hand.post()
        try await model.load()

        XCTAssertNil(hand.error, "the setup is real: the Post saved")
        XCTAssertEqual(store.received(), [Self.heldBoltC1: 1, Self.pathC1: 1],
                       "the setup is real: the Post checked in the held copy and the typed one")
        XCTAssertNil(model.checkInError, "a good Post must clear the failed line check-in's error, or hand-checkin-error stays up")
    }

    /// A line tap that fails after a Post keeps its error through the next load. The Post saved before the tap failed, so
    /// the load must not read that Post as a later write. This order leaves out the Post's own reload, as when that reload
    /// is still in flight when the tap fails.
    func testLoadAfterAPostKeepsAFailedLineTapError() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()
        let hand = HandModel(engine: engine, store: store)
        try await hand.type("Path to Exile")
        XCTAssertNotNil(hand.offer, "the setup is real: the card names one envelope, so it offers a post")
        try await hand.post()
        XCTAssertNil(hand.error, "the setup is real: the Post did not fail")
        XCTAssertEqual(store.postsSaved, 1, "the setup is real: the Post counted as saved")

        try breakSaves(url)
        await model.tap(key: Self.urzaLine)
        let line = try XCTUnwrap(model.checkInError, "the setup is real: the failed line check-in left its error")

        try await model.load()

        XCTAssertEqual(model.checkInError, line, "a load after a Post must not clear a line tap's error that came later")
    }

    /// A load with no Post in between keeps a failed line tap's error. Only a Post clears it.
    func testPlainLoadKeepsAFailedLineTapError() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()

        try breakSaves(url)
        await model.tap(key: Self.urzaLine)
        let line = try XCTUnwrap(model.checkInError, "the setup is real: the failed line check-in left its error")
        XCTAssertEqual(store.postsSaved, 0, "the setup is real: no Post happened")

        try await model.load()

        XCTAssertEqual(model.checkInError, line, "a load with no Post must keep the failed line tap's error")
    }

    /// The real bundle with `override` appended. The override reassigns the global
    /// `Rules` object, so the glue reads the replaced functions.
    func overriddenBundle(_ override: String) throws -> URL {
        let real = try String(contentsOf: RulesGoldenTests.bundleURL, encoding: .utf8)
        let probe = PhotoTestKit.runFolder
            .appending(path: "n5-toggle-fault-\(UUID().uuidString).js")
        try (real + "\n" + override + "\n").write(to: probe, atomically: true, encoding: .utf8)
        return probe
    }

    /// A toggle whose rule throws changes nothing, and the failure reaches checkInError.
    func testToggleRuleThrowSurfacesErrorAndKeepsRows() async throws {
        try await assertToggleFaultSurfaces(
            "Rules=Object.assign({},Rules,{toggleCount:function(){throw new Error('toggle boom')}});")
    }

    /// A toggle whose rule returns a non-integer is refused the same way.
    func testToggleRuleNonIntegerSurfacesErrorAndKeepsRows() async throws {
        try await assertToggleFaultSurfaces(
            "Rules=Object.assign({},Rules,{toggleCount:function(){return 1.5}});")
    }

    func assertToggleFaultSurfaces(_ override: String) async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: try overriddenBundle(override))
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()
        let rowsBefore = model.rows
        let receivedBefore = store.received()
        XCTAssertNil(model.checkInError, "no error before the toggle")

        do {
            try await model.toggle(key: Self.checkedKey)
            XCTFail("a toggle whose rule fails must throw")
        } catch {}

        XCTAssertNotNil(model.checkInError, "a failed toggle rule must surface checkInError")
        XCTAssertEqual(model.rows, rowsBefore, "a failed toggle must leave the rows unchanged")
        XCTAssertEqual(store.received(), receivedBefore, "a failed toggle must write nothing")
    }

    /// A label refresh that fails after a good save surfaces an error. The save stands.
    func testLabelRefreshFailureAfterGoodSaveSurfacesError() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: try overriddenBundle(
            "var __realCountLabel=Rules.countLabel;"
            + "Rules=Object.assign({},Rules,{countLabel:function(r,q){"
            + "if(r>0)throw new Error('label boom');return __realCountLabel(r,q);}});"))
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()
        XCTAssertNil(model.checkInError, "no error before the check-in")

        do {
            try await model.checkIn(key: Self.checkedKey, count: 1)
            XCTFail("a label refresh that fails must throw")
        } catch {}

        let obj = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let received = try XCTUnwrap(obj["received"] as? [String: Any])
        XCTAssertEqual(received[Self.checkedKey] as? Int, 1, "the save before the refresh must stand")
        XCTAssertNotNil(model.checkInError, "a label refresh failure after a good save must surface checkInError")

        // The fixture qty for checkedKey is 1, so the saved count of 1 is done.
        let saved = received[Self.checkedKey] as? Int ?? 0
        XCTAssertEqual(model.done[Self.checkedKey], saved >= 1,
                       "done must match the saved count even when the label refresh fails")
    }

    /// When the bundle's isDone throws during a label refresh, the label still refreshes from
    /// countLabel, and checkInError is set. The save stands.
    func testIsDoneThrowStillRefreshesLabelAndSurfacesError() async throws {
        let url = try freshLedgerURL()
        let store = LedgerStore(fileURL: url, now: { 1_786_543_380_000 })
        let engine = try RulesEngine(bundleURL: try overriddenBundle(
            "Rules=Object.assign({},Rules,{isDone:function(r,q){"
            + "if(r>0)throw new Error('done boom');return false;}});"))
        try store.load()
        let model = PackagesModel(engine: engine, store: store)
        try await model.load()
        XCTAssertEqual(model.labels[Self.checkedKey], "0 of 1", "an empty line reads 0 of 1 at load")

        do {
            try await model.checkIn(key: Self.checkedKey, count: 1)
            XCTFail("a label refresh that fails at isDone must throw")
        } catch {}

        let obj = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let received = try XCTUnwrap(obj["received"] as? [String: Any])
        XCTAssertEqual(received[Self.checkedKey] as? Int, 1, "the save before the refresh must stand")
        XCTAssertNotNil(model.checkInError, "an isDone throw during refresh must surface checkInError")
        XCTAssertEqual(model.labels[Self.checkedKey], "1 of 1",
                       "an isDone throw must not stop the label refreshing from countLabel")
    }
}
