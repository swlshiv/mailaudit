// Packages Showing cases that need the new API: the Showing default, a Showing change and viewOpened
// ending the sticky lines, the empty texts, one Showing shared with Tally, the resume reset, and the
// choice kept out of ledger.json. They call the red stubs in ShowingRedStubs.swift, so each fails on an
// XCTAssert on the base, never on a compile error. The builder deletes the stubs when the product lands.
//
// Each case names one cause in its message. A control line in a case is the part that already holds.
import Foundation
import XCTest
@testable import ManifestKit

/// A clock the store reads, moved by a case. Synthetic: no real time is read.
final class ShowingClock {
    var t: Double = ShowingFixtures.now
}

@MainActor
final class PackagesShowingAPITests: XCTestCase {
    /// The model over a fresh ledger, loaded as the app loads it, with the shared options.
    private func loaded(received: [String: Int] = [:], lines: [[String: Any]]? = nil,
                        label: String = "showing-api") async throws -> (PackagesModel, LedgerStore) {
        let store = try ShowingFixtures.store(in: self, label: label, received: received, lines: lines)
        let model = PackagesModel(engine: try ShowingFixtures.engine(), store: store, options: ViewOptions())
        try await model.load()
        return (model, store)
    }

    // MARK: the Showing default and its changes

    /// Showing starts on Unreceived, the web's hideDone default.
    func testShowingStartsOnUnreceived() async throws {
        let (model, _) = try await loaded()
        XCTAssertTrue(model.hideReceived, "Showing starts on Unreceived, as the web's hideDone does")
    }

    /// The shared options start on Unreceived too.
    func testTheSharedOptionsStartOnUnreceived() {
        XCTAssertTrue(ViewOptions().hideDone, "the shared options start with Showing on, Unreceived")
    }

    /// A Showing change ends the sticky lines: after Showing goes off and back on, the checked-in Alpha is not kept.
    func testAShowingChangeEndsTheStickyLines() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        try await model.toggle(key: ShowingFixtures.alpha)
        try await model.setHideReceived(false)
        try await model.setHideReceived(true)
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.beta],
                       "a Showing change ends the sticky Alpha, so the finished Alpha hides")
    }

    /// Coming back to Packages ends the sticky lines, as the web's view-change effect does.
    func testViewOpenedEndsTheStickyLines() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        try await model.toggle(key: ShowingFixtures.alpha)
        try await model.viewOpened()
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.beta],
                       "viewOpened ends the sticky Alpha, so the finished Alpha hides")
    }

    // MARK: the empty texts

    /// The empty text is nil while a row shows.
    func testEmptyLineIsNilWhileRowsShow() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        XCTAssertFalse(model.rows.isEmpty, "precondition: P1 and P2 are listed")
        XCTAssertNil(model.emptyLine, "no empty text while a row shows")
    }

    /// A ledger with no item has no empty text: there is nothing to say the list holds nothing.
    func testEmptyLineIsNilOnAnEmptyLedger() async throws {
        let (model, _) = try await loaded(lines: [])
        XCTAssertNil(model.emptyLine, "a ledger with no item shows no empty text")
    }

    /// With every line in and no query, the list says everything here is checked in.
    func testEmptyLineSaysEverythingIsCheckedIn() async throws {
        let all = [ShowingFixtures.alpha: 1, ShowingFixtures.beta: 1, ShowingFixtures.gamma: 1,
                   "P2|0|pDelta": 1, "P3|0|pEpsilon": 1]
        let (model, _) = try await loaded(received: all)
        XCTAssertTrue(model.rows.isEmpty, "precondition: every package is in, so no row shows under Showing")
        XCTAssertEqual(model.emptyLine, "Everything here has been checked in.")
    }

    /// With a query that matches no line, the list says no cards match.
    func testEmptyLineSaysNoCardsMatchWhenTheQueryHasNoHits() async throws {
        let (model, _) = try await loaded()
        try await model.setQuery("zzz")
        XCTAssertTrue(model.rows.isEmpty, "precondition: no line matches zzz")
        XCTAssertEqual(model.emptyLine, "No cards match that search.")
    }

    // MARK: one Showing for Packages and Tally

    /// Packages and Tally read one Showing: a change through the shared options reaches both.
    func testPackagesAndTallyShareOneShowing() async throws {
        let options = ViewOptions()
        let store = try ShowingFixtures.store(in: self, label: "showing-shared")
        let packages = PackagesModel(engine: try ShowingFixtures.engine(), store: store, options: options)
        let tally = TallyModel(engine: try ShowingFixtures.engine(), store: store, options: options)
        options.hideDone = false
        XCTAssertFalse(packages.hideReceived, "precondition: Showing is off through the shared options")
        options.hideDone = true
        XCTAssertTrue(packages.hideReceived, "Packages reads the Showing the shared options hold")
        XCTAssertTrue(tally.hideReceived, "Tally reads the same Showing the shared options hold")
    }

    // MARK: the resume reset

    /// A return starts Showing over only after the resume threshold, and keeps Find.
    func testAReturnStartsShowingOverOnlyAfterTheResumeThreshold() async throws {
        let engine = try ShowingFixtures.engine()
        let thresholdText = try await engine.constant("RESUME_RESET_MS")
        let threshold = try XCTUnwrap(Double(thresholdText), "RESUME_RESET_MS is a bundle constant")
        let clock = ShowingClock()
        let url = try ShowingFixtures.ledgerURL(in: self, label: "showing-resume")
        let store = LedgerStore(fileURL: url, now: { clock.t })
        try store.load()
        let options = ViewOptions()
        let model = PackagesModel(engine: engine, store: store, options: options)
        try await model.load()
        try await model.setQuery("beta")
        options.hideDone = false

        options.leftForeground(in: store)
        clock.t += threshold - 1
        let early = try await options.returnedToForeground(in: store, engine: engine)
        XCTAssertFalse(early, "a return one millisecond before the threshold does not reset")
        XCTAssertFalse(options.hideDone, "a return before the threshold keeps Showing off")

        options.leftForeground(in: store)
        clock.t += threshold
        let late = try await options.returnedToForeground(in: store, engine: engine)
        XCTAssertTrue(late, "a return at the threshold resets")
        XCTAssertTrue(options.hideDone, "a return at the threshold sets Showing back to Unreceived")
        XCTAssertEqual(model.query, "beta", "control: a reset keeps Find")
    }

    // MARK: the saved file

    /// The Showing choice stays out of ledger.json: a check-in saves the counts and not the choice.
    func testShowingIsNotSavedInLedgerJSON() async throws {
        let url = try ShowingFixtures.ledgerURL(in: self, label: "showing-saved")
        let store = LedgerStore(fileURL: url, now: { ShowingFixtures.now })
        try store.load()
        let model = PackagesModel(engine: try ShowingFixtures.engine(), store: store, options: ViewOptions())
        try await model.load()
        try await model.setHideReceived(true)
        XCTAssertTrue(model.hideReceived, "precondition: Showing is on, so the save below carries the choice")
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(store.received()[ShowingFixtures.alpha], 1, "control: the check-in was saved")
        let doc = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        for key in ["hideDone", "hideReceived", "showing", "refocusAfterCheckIn"] {
            XCTAssertNil(doc[key], "Showing is device-local and never in ledger.json (\(key) was saved)")
        }
    }
}
