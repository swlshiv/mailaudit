// Shared set-up for the native Recent log tests (recent-checks-can-be-undone). The entries must have the web's shape:
// src/app.jsx logAction, setCount, bulkSet, setStamp, the envelope writers and undoRecent. A case compares the whole
// entry except `id` and `at`.

import Foundation
import XCTest
@testable import ManifestKit

enum RecentKit {
    static let t0 = OrphanedSandbox.t0
    static let bolt = OrphanedSandbox.a1Bolt, counter = OrphanedSandbox.a1Counter, brain = OrphanedSandbox.a1Brain
    static let a1 = OrphanedSandbox.a1, d1 = OrphanedSandbox.d1

    /// A count entry in the web's shape.
    static func count(_ key: String, _ before: Int, _ after: Int, checkedBefore: Double? = nil) -> [String: Any] {
        ["kind": "count", "key": key, "before": before, "after": after, "checkedBefore": orNull(checkedBefore)]
    }

    static func line(_ key: String, _ before: Int, _ after: Int, checkedBefore: Double? = nil) -> [String: Any] {
        ["key": key, "before": before, "after": after, "checkedBefore": orNull(checkedBefore)]
    }

    static func orNull(_ v: Any?) -> Any { v ?? NSNull() }

    /// A seeded entry: `id` and `at` added.
    static func seeded(_ id: String, _ at: Double, _ entry: [String: Any]) -> [String: Any] {
        entry.merging(["id": id, "at": at]) { _, new in new }
    }

    static func golden() throws -> (entries: [[String: Any]], ledger: [String: Any], rows: [[String: String]]) {
        let data = try Data(contentsOf: RulesGoldenTests.root.appending(path: "shared/fixtures/recent-log.json"))
        let o = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return (try XCTUnwrap(o["entries"] as? [[String: Any]]), try XCTUnwrap(o["ledger"] as? [String: Any]),
                try XCTUnwrap(o["rows"] as? [[String: String]]))
    }

    static func shim(_ overrides: String) throws -> URL {
        let real = try String(contentsOf: RulesGoldenTests.bundleURL, encoding: .utf8)
        let url = try PhotoTestKit.tempDir("recent-shim").appending(path: "rules.js")
        try (real + "\n;var Rules = Object.assign({}, Rules, {\(overrides)});\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

extension OrphanedSandbox {
    func log() throws -> [[String: Any]] { try saved()["recent"] as? [[String: Any]] ?? [] }

    func store(versions: VersionStore? = nil) throws -> LedgerStore {
        let store = LedgerStore(fileURL: fileURL, now: { [clock] in clock.t }, versions: versions)
        try store.load()
        return store
    }

    @MainActor
    func packages(_ store: LedgerStore) async throws -> PackagesModel {
        let m = PackagesModel(engine: try RulesEngine(bundleURL: RulesGoldenTests.bundleURL), store: store)
        try await m.load()
        return m
    }

    @MainActor
    func tally(_ store: LedgerStore) async throws -> TallyModel {
        let m = TallyModel(engine: try RulesEngine(bundleURL: RulesGoldenTests.bundleURL), store: store)
        try await m.load()
        return m
    }
}

/// The saved log equals `expected`, entry for entry, apart from `id` and `at`. Every id is a new non-empty string.
/// `byKey` sorts by key first, for entries one act wrote at one time.
func assertLog(_ box: OrphanedSandbox, _ expected: [[String: Any]], _ why: String = "", byKey: Bool = false,
               file: StaticString = #filePath, line: UInt = #line) throws {
    var actual = try box.log()
    if byKey { actual.sort { ($0["key"] as? String ?? "") < ($1["key"] as? String ?? "") } }
    let ids = actual.compactMap { $0["id"] as? String }.filter { !$0.isEmpty }
    XCTAssertEqual(Set(ids).count, actual.count, "every entry has its own id", file: file, line: line)
    XCTAssertTrue(actual.allSatisfy { $0["at"] is NSNumber }, "every entry has a time", file: file, line: line)
    let bare = { (list: [[String: Any]]) in jsonText(list.map { e in e.filter { $0.key != "id" && $0.key != "at" } }) }
    XCTAssertEqual(bare(actual), bare(expected), why, file: file, line: line)
}
