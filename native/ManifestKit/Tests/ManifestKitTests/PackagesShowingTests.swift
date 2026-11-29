// Packages Showing cases the base can show red (the web is the expectation: src/app.jsx hideDone,
// sticky, bulkSet, revealed, and filterPackages in src/view-rules.mjs). They use only the base's API,
// so each runs on the base and fails on an XCTAssert. The cases that need the new API are in
// PackagesShowingAPITests, behind the red stubs in ShowingRedStubs.swift.
//
// Each case names one cause in its message. A control line in each case is the part that holds on the base.
import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class PackagesShowingTests: XCTestCase {
    /// The model over a fresh ledger, loaded as the app loads it: the default Showing is the product's, not set here.
    private func loaded(received: [String: Int] = [:], stamps: [String: Any] = [:],
                        label: String = "showing") async throws -> (PackagesModel, LedgerStore) {
        let store = try ShowingFixtures.store(in: self, label: label, received: received, stamps: stamps)
        let model = PackagesModel(engine: try ShowingFixtures.engine(), store: store)
        try await model.load()
        return (model, store)
    }

    // MARK: the default Showing

    /// A package whose lines are all in is not listed under the default Showing (Unreceived), as the web drops it.
    func testAFullyInPackageIsNotListedOnLoad() async throws {
        let (model, _) = try await loaded(received: ["P3|0|pEpsilon": 1])
        XCTAssertFalse(model.rows.contains { $0.gk == ShowingFixtures.p3},
                       "a package whose lines are all in must not be listed under the default Showing")
        XCTAssertTrue(model.rows.contains { $0.gk == ShowingFixtures.p2 },
                      "control: P2 has a line owed and is listed")
    }

    // MARK: the sticky lines

    /// A line checked in stays listed under Showing, and the finished line beside it hides.
    func testACheckedInLineStaysAndItsFinishedSiblingHides() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        try await model.toggle(key: ShowingFixtures.alpha)
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.alpha, ShowingFixtures.beta],
                       "the checked-in Alpha stays and the finished Gamma hides, so P1 shows Alpha and Beta")
    }

    /// A package whose last owed line is checked in drops at once, even though one of its lines is sticky.
    func testAFullyInPackageDropsAtOnceEvenWhileALineIsSticky() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        try await model.toggle(key: ShowingFixtures.alpha)
        try await model.toggle(key: ShowingFixtures.beta)
        XCTAssertFalse(model.rows.contains { $0.gk == ShowingFixtures.p1 },
                       "P1 has every line in, so it drops even while Alpha is sticky")
        XCTAssertTrue(model.rows.contains { $0.gk == ShowingFixtures.p2 }, "control: P2 has a line owed and is listed")
    }

    /// A load keeps the sticky line: it is still listed after a reload, and the finished sibling still hides.
    func testALoadKeepsAStickyLine() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        try await model.toggle(key: ShowingFixtures.alpha)
        try await model.load()
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.alpha, ShowingFixtures.beta],
                       "a load keeps the sticky Alpha and still hides the finished Gamma")
    }

    /// A query change ends the sticky lines: after Find is cleared, the checked-in Alpha is no longer kept.
    func testAQueryChangeEndsTheStickyLines() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        try await model.toggle(key: ShowingFixtures.alpha)
        try await model.setQuery("beta")
        try await model.setQuery("")
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.beta],
                       "a query change ends the sticky Alpha, so the finished Alpha hides and only Beta is owed")
    }

    /// The stamped toggle ends the sticky lines: back on the live list, the finished Alpha hides.
    func testTheStampedToggleEndsTheStickyLines() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1], stamps: ShowingFixtures.stampOnP1)
        try await model.toggle(key: ShowingFixtures.alpha)
        try await model.toggleStamped()
        try await model.toggleStamped()
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.beta],
                       "the stamped toggle ends the sticky Alpha, so the finished Alpha hides on the live list")
    }

    // MARK: Find, Mark all and reveal

    /// Mark all under Find marks only the lines Find shows, and adds no sticky line: the card drops at once.
    func testMarkAllUnderFindAddsNoStickyLine() async throws {
        let (model, store) = try await loaded()
        try await model.setQuery("alpha")
        try await model.bulk(gk: ShowingFixtures.p1, on: true)
        XCTAssertNil(store.received()[ShowingFixtures.beta], "control: Find hid Beta, so Mark all left Beta alone")
        XCTAssertFalse(model.rows.contains { $0.gk == ShowingFixtures.p1 },
                       "Mark all adds no sticky line, so the card with only its shown line now in drops at once")
    }

    /// Reveal shows the whole order, finished lines and all. Without it, the finished Gamma hides.
    func testRevealShowsTheWholeOrderWhileShowingHidesTheFinishedLine() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1])
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.alpha, ShowingFixtures.beta],
                       "Showing hides the finished Gamma from P1")
        await model.toggleReveal(ShowingFixtures.p1)
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1),
                       [ShowingFixtures.alpha, ShowingFixtures.beta, ShowingFixtures.gamma],
                       "control: a revealed package shows its whole order")
    }

    // MARK: the stamped list

    /// The stamped list obeys Showing: a stamped package shows its owed lines only.
    func testTheStampedListObeysShowing() async throws {
        let (model, _) = try await loaded(received: [ShowingFixtures.gamma: 1], stamps: ShowingFixtures.stampOnP1)
        try await model.toggleStamped()
        XCTAssertEqual(ShowingFixtures.shownKeys(model.rows, ShowingFixtures.p1), [ShowingFixtures.alpha, ShowingFixtures.beta],
                       "on the stamped list, P1 shows its owed Alpha and Beta, and the finished Gamma hides")
    }
}
