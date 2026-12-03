// Refocus cases. Refocus is a request counter on PackagesModel (refocusRequest): it moves by one after a
// saved press that raises a count, while the device setting is on, Find holds a non-blank query, and the
// Find pill held the keys when the press saves (findHoldsKeys). It never moves on un-check, a stepper minus,
// Clear, Undo, a failed save, an empty or blank query, the setting off, a press made with the keys put away,
// or a load from sync. The setting is device-local and lives in UserDefaults, never in ledger.json.
//
// Every case reads and writes its setting in a throwaway UserDefaults suite, never in the standard
// defaults, so no case leaves a value on the Mac.
import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class PackagesRefocusTests: XCTestCase {
    /// The model over a fresh ledger with the setting as given, Find set to `query` (empty for none), and the Find pill's keys
    /// held as given. Held by default, so each case that is not about the keys isolates its own cause. A nil `holdsKeys`
    /// leaves the flag at its default, false.
    private func makeModel(query: String = "alpha", refocus: Bool = true, holdsKeys: Bool? = true, received: [String: Int] = [:],
                       label: String = "refocus") async throws -> (PackagesModel, LedgerStore, ViewOptions) {
        let store = try ShowingFixtures.store(in: self, label: label, received: received)
        let options = ViewOptions(defaults: try throwawayDefaults())
        options.refocusAfterCheckIn = refocus
        let model = PackagesModel(engine: try ShowingFixtures.engine(), store: store, options: options)
        if let holdsKeys { model.findHoldsKeys = holdsKeys }
        try await model.load()
        try await model.setQuery(query)
        return (model, store, options)
    }

    // MARK: the device setting

    /// With no saved value the setting is on.
    func testTheRefocusSettingDefaultsOnWhenNoValueIsSaved() throws {
        let suite = try throwawayDefaults()
        XCTAssertTrue(ViewOptions(defaults: suite).refocusAfterCheckIn,
                      "with no saved value, refocus after a check-in is on")
    }

    /// The setting is saved on this device under its own key, and a new options object reads it back.
    func testTheRefocusSettingIsSavedOnTheDevice() throws {
        let suite = try throwawayDefaults()
        ViewOptions(defaults: suite).refocusAfterCheckIn = false
        XCTAssertNotNil(suite.object(forKey: "dev.shivinate.manifest.refocusAfterCheckIn"),
                        "the setting is saved under its own key on this device")
        XCTAssertFalse(ViewOptions(defaults: suite).refocusAfterCheckIn, "a new options object reads the saved value back")
    }

    /// A throwaway UserDefaults suite, removed when the test ends, so no case leaves a value on the Mac.
    private func throwawayDefaults() throws -> UserDefaults {
        let name = "refocus-\(UUID().uuidString)"
        let suite = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { suite.removePersistentDomain(forName: name) }
        return suite
    }

    // MARK: the presses that move it

    /// A saved check-in with a Find query moves the request by one.
    func testACheckInWithAFindQueryMovesTheRefocusRequestByOne() async throws {
        let (model, _, _) = try await makeModel()
        let before = model.refocusRequest
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(model.refocusRequest, before + 1, "a saved check-in with a query moves the refocus request by one")
    }

    /// The stepper plus moves the request; the stepper minus, which lowers the count, does not.
    func testAStepperPlusMovesTheRefocusRequestAndMinusDoesNot() async throws {
        let (model, _, _) = try await makeModel()
        let before = model.refocusRequest
        await model.step(key: ShowingFixtures.alpha, by: 1)
        XCTAssertEqual(model.refocusRequest, before + 1, "a stepper plus that raises the count moves the request by one")
        let afterPlus = model.refocusRequest
        await model.step(key: ShowingFixtures.alpha, by: -1)
        XCTAssertEqual(model.refocusRequest, afterPlus, "a stepper minus does not move the request")
    }

    /// Mark all moves the request when it adds a copy, and does not when it adds none.
    func testMarkAllMovesTheRefocusRequestWhenItAddsACopy() async throws {
        let (model, _, _) = try await makeModel()
        let before = model.refocusRequest
        try await model.bulk(gk: ShowingFixtures.p1, on: true)
        XCTAssertEqual(model.refocusRequest, before + 1, "a Mark all that adds a copy moves the request by one")
        let afterAdd = model.refocusRequest
        try await model.bulk(gk: ShowingFixtures.p1, on: true)
        XCTAssertEqual(model.refocusRequest, afterAdd, "a Mark all that adds nothing does not move the request")
    }

    // MARK: the Find pill holds no keys

    /// A check-in under a query does not move the request while the Find pill holds no keys: the person put them away
    /// with Return. The flag is never set here, so this case runs on its default, false.
    func testACheckInWithNoFindKeysHeldDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel(holdsKeys: nil)
        let before = model.refocusRequest
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(model.refocusRequest, before, "a check-in with the Find pill holding no keys does not move the request")
    }

    /// A Mark all that adds copies does not move the request while the Find pill holds no keys.
    func testMarkAllWithNoFindKeysHeldDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel(holdsKeys: nil)
        let before = model.refocusRequest
        try await model.bulk(gk: ShowingFixtures.p1, on: true)
        XCTAssertEqual(model.refocusRequest, before, "a Mark all that adds copies with the Find pill holding no keys does not move the request")
    }

    // MARK: the presses that do not move it

    /// Un-checking a line does not move the request, though checking it in did.
    func testUnCheckDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel(received: [ShowingFixtures.alpha: 1])
        let before = model.refocusRequest
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(model.refocusRequest, before, "un-checking a line does not move the request")
    }

    /// Undo of a Mark all does not move the request.
    func testUndoDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel()
        try await model.bulk(gk: ShowingFixtures.p1, on: true)
        let before = model.refocusRequest
        try await model.undoBulk()
        XCTAssertEqual(model.refocusRequest, before, "Undo does not move the request")
    }

    /// Clearing Find does not move the request.
    func testClearingFindDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel()
        let before = model.refocusRequest
        try await model.setQuery("")
        XCTAssertEqual(model.refocusRequest, before, "clearing Find does not move the request")
    }

    /// A whitespace-only query is no query: a check-in under it does not move the request.
    func testAWhitespaceOnlyQueryDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel(query: "   ")
        let before = model.refocusRequest
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(model.refocusRequest, before, "a blank query is no query, so the request does not move")
    }

    /// With no query at all, a check-in does not move the request.
    func testAnEmptyQueryDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel(query: "")
        let before = model.refocusRequest
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(model.refocusRequest, before, "with no query the request does not move")
    }

    /// With the setting off, a check-in under a query does not move the request.
    func testTheSettingOffDoesNotMoveTheRefocusRequest() async throws {
        let (model, _, _) = try await makeModel(refocus: false)
        let before = model.refocusRequest
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(model.refocusRequest, before, "with the setting off the request does not move")
    }

    /// A check-in whose save fails does not move the request.
    func testAFailedSaveDoesNotMoveTheRefocusRequest() async throws {
        let url = try ShowingFixtures.ledgerURL(in: self, label: "refocus-save")
        let dir = url.deletingLastPathComponent()
        addTeardownBlock { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path) }
        let store = LedgerStore(fileURL: url, now: { ShowingFixtures.now })
        try store.load()
        let options = ViewOptions(defaults: try throwawayDefaults())
        options.refocusAfterCheckIn = true
        let model = PackagesModel(engine: try ShowingFixtures.engine(), store: store, options: options)
        model.findHoldsKeys = true
        try await model.load()
        try await model.setQuery("alpha")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        let before = model.refocusRequest
        _ = try? await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertNotNil(model.checkInError, "precondition: the save failed")
        XCTAssertEqual(model.refocusRequest, before, "a failed save does not move the refocus request")
    }

    /// A load from sync reads counts another device wrote, and does not move the request.
    func testALoadFromSyncDoesNotMoveTheRefocusRequest() async throws {
        let (model, store, _) = try await makeModel()
        let before = model.refocusRequest
        try store.commitReceived(ShowingFixtures.alpha, count: 1)
        try await model.load()
        XCTAssertEqual(model.refocusRequest, before, "a load that reads counts from another device does not move the request")
    }
}
