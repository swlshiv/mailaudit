// Shared fixtures for the Showing and refocus cases (PackagesShowingTests, PackagesShowingAPITests,
// PackagesRefocusTests). One home for a Showing ledger, so no case file copies one.
//
// Every ledger goes in this run's folder (PhotoTestKit.tempDir, test-temp-standard). A teardown
// removes it when the test that asked for it ends. The clock is fixed: no case reads the real date.
import Foundation
import XCTest
@testable import ManifestKit

enum ShowingFixtures {
    static let now: Double = 1_786_543_380_000

    /// One ledger line, shaped as the store reads it. Quantity is one, so a line is either in or owed.
    static func line(_ key: String, order: String, seller: String, name: String, date: String = "2026-07-01",
                     tracking: String = "shipped") -> [String: Any] {
        ["key": key, "orderId": order, "seller": seller, "name": name, "set": "Test Set", "condition": "Near Mint",
         "finish": "", "qty": 1, "price": 1.0, "date": date, "tracking": tracking, "line": "Magic"]
    }

    /// Package P1 (Seller S) has three lines, Alpha, Beta and Gamma. P2 (Seller T) and P3 (Seller U) have one line each.
    static var items: [[String: Any]] { [
        line("P1|0|pAlpha", order: "P1", seller: "Seller S", name: "Alpha"),
        line("P1|1|pBeta", order: "P1", seller: "Seller S", name: "Beta"),
        line("P1|2|pGamma", order: "P1", seller: "Seller S", name: "Gamma"),
        line("P2|0|pDelta", order: "P2", seller: "Seller T", name: "Delta"),
        line("P3|0|pEpsilon", order: "P3", seller: "Seller U", name: "Epsilon"),
    ] }

    static let p1 = "P1::Seller S"
    static let p2 = "P2::Seller T"
    static let p3 = "P3::Seller U"
    static let alpha = "P1|0|pAlpha"
    static let beta = "P1|1|pBeta"
    static let gamma = "P1|2|pGamma"

    /// A stamp on P1, so the stamped list holds that one package.
    static var stampOnP1: [String: Any] { ["P1::Seller S": ["kind": "claim", "note": "", "at": "2026-07-01", "updatedAt": 1]] }

    /// A ledger file with `items`, `received` and `stamps` written in before the load.
    static func ledgerURL(in test: XCTestCase, label: String, received: [String: Int] = [:],
                          stamps: [String: Any] = [:], lines: [[String: Any]]? = nil) throws -> URL {
        let dir = try PhotoTestKit.tempDir(label)
        test.addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let doc: [String: Any] = ["mailday": 1, "items": lines ?? items, "received": received, "stamps": stamps]
        let url = dir.appending(path: "ledger.json")
        try JSONSerialization.data(withJSONObject: doc).write(to: url)
        return url
    }

    /// The store over that ledger, read on load as the app reads it.
    static func store(in test: XCTestCase, label: String, received: [String: Int] = [:],
                      stamps: [String: Any] = [:], lines: [[String: Any]]? = nil, now: Double = ShowingFixtures.now) throws -> LedgerStore {
        let url = try ledgerURL(in: test, label: label, received: received, stamps: stamps, lines: lines)
        let store = LedgerStore(fileURL: url, now: { now })
        try store.load()
        return store
    }

    /// The rules engine over the bundle the Kit ships.
    static func engine() throws -> RulesEngine {
        try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
    }

    /// The keys of the lines a package shows, as a set (the order is the bundle's, not the case's).
    static func shownKeys(_ rows: [Package], _ gk: String) -> Set<String>? {
        rows.first { $0.gk == gk }.map { Set($0.items.map(\.key)) }
    }
}
