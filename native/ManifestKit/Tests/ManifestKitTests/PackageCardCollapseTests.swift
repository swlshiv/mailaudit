// The native package card's open state and date line (src/app.jsx PackageCard; debts native-card-no-collapse and
// native-card-lost-flags-unbuilt). The press and layout halves are in PackageCardUITests.
//
// Red-first. The builder adds this API to ManifestKit:
//   PackagesModel.isOpen(_ gk: String) -> Bool       seeded when a card enters `rows`: open unless every line it shows
//                                                    is in. Kept while it stays in `rows`. A return to the tab seeds
//                                                    again (viewOpened()). The app's foreground resume calls
//                                                    showingChanged() (ManifestApp.showingChanged), which must not seed again.
//   PackagesModel.toggleOpen(_ gk: String)
//   PackagesModel.lostFlags: [String: LostFlag]      gk to the bundle's lostMail, at the store's clock. No entry
//                                                    for a package that is done, stamped or not flagged.
//   PackagesModel.dateText(_ gk: String) -> String   the whole date line, as the web card writes it.
//   public struct LostFlag: Equatable, Sendable { enum Tier { case maybe, deadline }; let tier: Tier; let days: Int }
//   LostFlag.Tier.token: String                      the shared/tokens.json name it paints with.
//
// Every date is fixed and every "now" is injected through the store's clock, so no case ages.
import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class PackageCardCollapseTests: XCTestCase {
    private typealias F = ShowingFixtures

    /// 2026-07-01 00:00 UTC in ms, the order date of P1.
    private static let ordered: Double = 1_782_864_000_000
    private static let day: Double = 86_400_000

    /// P1: two lines, untracked. P2: one line, tracked. P3: one line, neither.
    private static var lines: [[String: Any]] { [
        F.line(F.alpha, order: "P1", seller: "Seller S", name: "Alpha", tracking: "without tracking"),
        F.line(F.beta, order: "P1", seller: "Seller S", name: "Beta", tracking: "without tracking"),
        F.line("P2|0|pDelta", order: "P2", seller: "Seller T", name: "Delta", tracking: "with tracking"),
        F.line("P3|0|pEpsilon", order: "P3", seller: "Seller U", name: "Epsilon", tracking: ""),
    ] }

    /// The model over those lines, loaded, with Showing on Everything so that a done card stays listed.
    private func loaded(received: [String: Int] = [:], stamps: [String: Any] = [:], daysOld: Double = 40,
                        lessMs: Double = 0, rules: URL? = nil) async throws -> PackagesModel {
        let store = try F.store(in: self, label: "card-collapse", received: received, stamps: stamps, lines: Self.lines,
                                now: Self.ordered + daysOld * Self.day - lessMs)
        let engine = try rules.map { try RulesEngine(bundleURL: $0) } ?? F.engine()
        let model = PackagesModel(engine: engine, store: store, options: ViewOptions())
        try await model.load()
        try await model.setHideReceived(false)
        return model
    }

    // MARK: open and closed

    func testACardStartsClosedOnlyWhenEveryCopyIsInAndATapFlipsIt() async throws {
        let model = try await loaded(received: [F.alpha: 1, "P2|0|pDelta": 1])
        XCTAssertFalse(model.isOpen(F.p2), "a card with every copy in does not start closed")
        XCTAssertTrue(model.isOpen(F.p1), "a partly received card does not start open")
        XCTAssertTrue(model.isOpen(F.p3), "a card with nothing in does not start open")
        model.toggleOpen(F.p2)
        XCTAssertTrue(model.isOpen(F.p2), "a tap does not open a closed card")
        model.toggleOpen(F.p1)
        XCTAssertFalse(model.isOpen(F.p1), "a tap does not close an open card")
    }

    func testACardCompletedByACheckInStaysOpenUntilTheViewOpensAgain() async throws {
        let model = try await loaded()
        await model.tap(key: F.alpha)
        await model.tap(key: F.beta)
        try await model.bulk(gk: F.p2, on: true)
        XCTAssertTrue(model.isOpen(F.p1), "the check-in that completed a card closed it under the user")
        XCTAssertTrue(model.isOpen(F.p2), "Mark All closed its card under the user")
        try await model.load()
        XCTAssertTrue(model.isOpen(F.p1), "a reload closed a card the user had completed")
        try await model.showingChanged()  // what the app's foreground resume calls (ManifestApp.showingChanged)
        XCTAssertTrue(model.isOpen(F.p1), "a resume closed a card the user had completed")
        XCTAssertTrue(model.isOpen(F.p2), "a resume closed a card the user had marked")
        model.toggleOpen(F.p3)
        XCTAssertFalse(model.isOpen(F.p3), "a tap does not close an owed card")
        try await model.viewOpened()
        XCTAssertFalse(model.isOpen(F.p1), "a completed card is still open after the view opened again")
        XCTAssertFalse(model.isOpen(F.p2), "a marked card is still open after the view opened again")
        XCTAssertTrue(model.isOpen(F.p3), "an owed card the user closed is still closed after the view opened again")
    }

    /// As the web's keyed card: a card that stays listed keeps its state, and one that returns is seeded from what it shows.
    func testSearchKeepsAListedCardsStateAndSeedsAReturningOneFromItsShownLines() async throws {
        let model = try await loaded(received: [F.alpha: 1])
        model.toggleOpen(F.p1)
        try await model.setHideReceived(true)
        XCTAssertTrue(model.rows.contains { $0.gk == F.p1 }, "scope: P1 still owes Beta, so it stays listed under Unreceived")
        try await model.setHideReceived(false)
        XCTAssertFalse(model.isOpen(F.p1), "a Showing change reopened a card that stayed listed")
        try await model.setQuery("alpha")
        XCTAssertFalse(model.isOpen(F.p1), "a search that keeps the card listed reopened it")
        try await model.setQuery("delta")
        try await model.setQuery("")
        XCTAssertTrue(model.isOpen(F.p1), "a card that left under a search and came back was not seeded again")
        try await model.setQuery("delta")
        try await model.setQuery("alpha")
        XCTAssertFalse(model.isOpen(F.p1), "a card that returns showing only received lines does not start closed")
        await model.toggleReveal(F.p1)
        XCTAssertFalse(model.isOpen(F.p1), "Show All changed whether the card is open")
    }

    // MARK: the lost-mail flag

    func testTheLostFlagStartsAt14DaysAndTurnsAt30() async throws {
        let cases: [(days: Double, lessMs: Double, want: LostFlag.Tier?, n: Int)] = [
            (13, 0, nil, 0), (14, 1, nil, 0), (14, 0, .maybe, 14), (29, 0, .maybe, 29), (30, 1, .maybe, 29), (30, 0, .deadline, 30),
        ]
        for c in cases {
            let model = try await loaded(daysOld: c.days, lessMs: c.lessMs)
            let flag = model.lostFlags[F.p1]
            XCTAssertEqual(flag?.tier, c.want, "wrong tier at \(c.days) days less \(c.lessMs) ms")
            if c.want != nil { XCTAssertEqual(flag?.days, c.n, "wrong day count at \(c.days) days less \(c.lessMs) ms") }
        }
    }

    func testTrackedAndUnknownPackagesAreNeverFlagged() async throws {
        let model = try await loaded()
        XCTAssertNotNil(model.lostFlags[F.p1], "control: the untracked package is flagged")
        XCTAssertNil(model.lostFlags[F.p2], "a tracked package is flagged")
        XCTAssertNil(model.lostFlags[F.p3], "a package with no tracking value is flagged")
    }

    func testADoneOrStampedPackageHidesItsFlagWithNoReload() async throws {
        let model = try await loaded()
        await model.tap(key: F.alpha)
        XCTAssertNotNil(model.lostFlags[F.p1], "a partly received package lost its flag")
        await model.tap(key: F.beta)
        XCTAssertNil(model.lostFlags[F.p1], "a done package keeps its flag")
        await model.tap(key: F.beta)
        XCTAssertNotNil(model.lostFlags[F.p1], "the flag does not come back when a copy is owed again")
        try await model.stamp(F.p1, kind: "claim", note: "")
        XCTAssertNil(model.lostFlags[F.p1], "a stamped package keeps its flag")
        try await model.removeStamp(F.p1)
        XCTAssertNotNil(model.lostFlags[F.p1], "the flag does not come back when the stamp is removed")
    }

    /// The tier and the count are the bundle's lostMail, not a second copy of the rule in Swift.
    func testTheFlagIsTheBundlesLostMail() async throws {
        let real = try String(contentsOf: RulesGoldenTests.bundleURL, encoding: .utf8)
        let dir = try PhotoTestKit.tempDir("card-collapse-shim")
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appending(path: "rules.js")
        try (real + "\n;var Rules = Object.assign({}, Rules, {lostMail: function () { return { tier: 'maybe', days: 99 }; }});\n")
            .write(to: url, atomically: true, encoding: .utf8)
        let model = try await loaded(daysOld: 1, rules: url)
        XCTAssertEqual(model.lostFlags[F.p1]?.days, 99, "the flag does not come from the bundle's lostMail")
    }

    // MARK: the date line

    /// The text presentation selector is dropped, so a glyph kept from drawing as emoji still compares equal.
    private func line(_ model: PackagesModel, _ gk: String) -> String {
        model.dateText(gk).replacingOccurrences(of: "\u{FE0E}", with: "")
    }

    func testTheDateLineSaysTheWebsWords() async throws {
        let maybe = try await loaded(daysOld: 14)
        XCTAssertEqual(line(maybe, F.p1), "\u{26A0} 14d \u{2014} may be lost \u{00B7} 2026-07-01 \u{00B7} \u{25CB} untracked",
                       "the amber line differs from the web's")
        let late = try await loaded(daysOld: 30)
        XCTAssertEqual(line(late, F.p1),
                       "\u{26A0} 30d \u{2014} refund window closing, contact seller \u{00B7} 2026-07-01 \u{00B7} \u{25CB} untracked",
                       "the red line differs from the web's")
        XCTAssertEqual(line(late, F.p2), "2026-07-01 \u{00B7} \u{25CF} tracked", "the tracked line differs from the web's")
        let neither = line(late, F.p3)
        XCTAssertTrue(neither.hasPrefix("2026-07-01"), "a line with no tracking value does not start with the date: \(neither)")
        XCTAssertFalse(neither.contains("\u{25CF}") || neither.contains("\u{25CB}"), "no tracking value draws a glyph: \(neither)")
    }

    func testTheTiersPaintAmberAndRed() {
        XCTAssertEqual(LostFlag.Tier.maybe.token, "amber", "the may-be-lost flag is not amber")
        XCTAssertEqual(LostFlag.Tier.deadline.token, "red", "the refund-window flag is not red")
    }
}
