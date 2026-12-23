// Sync line tests (ruled-head-one-advisory-entrance, native-parity-table, native-advisory-lines-short).
//
// The working screens show one advisory line. The copy is the web's (`syncSays` in src/app.jsx) whole.
// Contract the builder implements (ManifestKit):
//   SyncLine.code(advisory: String?, photosUnreadable: Bool, hasKey: Bool?, panelOpen: Bool,
//                 lastSyncAt: Double?, now: Double, staleMs: Double) -> String?
//       // First match wins: advisory ("unknown", "no-access", "too-big", "bad-shape"); "photos-unreadable";
//       // hasKey nil -> nil (not looked yet); hasKey false -> panelOpen ? nil : "sync-key";
//       // lastSyncAt != nil and now - lastSyncAt > staleMs -> "stale"; else nil.
//   SyncLine.text(for code: String?, lastSyncAt: Double?) -> String?
//       // "sync-key" drops the web's tail, "bad-shape" has none, "stale" names the UTC ISO day.
//   SyncPanel.row(_:open:lastSyncAt:code: String? = nil)   // see SyncPanelTests
//   SYNC_STALE_MS (24 h) is exported from src/sync-rules.mjs, so it is in the rules bundle.
// The web guard (`NO_GITHUB_WORDS66`) fails on GitHub, push, pull, pulling, pulled, repo, private repo and your key.
// The screen is pinned in SyncAdvisoryUITests.

import XCTest
@testable import ManifestKit

final class SyncLineTests: XCTestCase {
    /// 2026-08-13 00:00:00.000 UTC.
    static let midnight = 1_786_579_200_000.0
    static let day: Double = 86_400_000

    func testEachCodeSaysTheWebsLineAndNoFailureHasNone() {
        let lines: [(String, String)] = [
            ("unknown", "The sync server could not be reached \u{2014} tap to fix"),
            ("no-access", "This device\u{2019}s sync key was refused \u{2014} tap to fix"),
            ("too-big", "The ledger is too big for the sync server \u{2014} tap to fix"),
            ("bad-shape", "The sync server refused this ledger\u{2019}s shape, so it is not backed up."),
            ("photos-unreadable", "This device\u{2019}s photos could not be read, so no new photos were backed up \u{2014} tap to fix"),
            ("sync-key", "This device has no sync key"),
            ("stale", "Not backed up since 2026-08-13 \u{2014} tap to fix"),
        ]
        XCTAssertNil(SyncLine.text(for: nil, lastSyncAt: Self.midnight), "no failure, no line")
        for (code, line) in lines {
            XCTAssertEqual(SyncLine.text(for: code, lastSyncAt: Self.midnight), line, code)
        }
    }

    /// The web names the day with toISOString, the UTC day, in any time zone.
    func testTheStaleLineNamesTheUTCDay() throws {
        let saved = NSTimeZone.default
        defer { NSTimeZone.default = saved }
        for zone in ["America/Chicago", "Pacific/Auckland"] {
            NSTimeZone.default = try XCTUnwrap(TimeZone(identifier: zone))
            for (at, day) in [(Self.midnight - 1, "2026-08-12"), (Self.midnight, "2026-08-13")] {
                XCTAssertEqual(SyncLine.text(for: "stale", lastSyncAt: at), "Not backed up since \(day) \u{2014} tap to fix", "\(zone) at \(at)")
            }
        }
    }

    func testTheLinesNameNoGitHubWord() throws {
        let banned = ["github", "push", "pull", "repo", "your key"]
        for code in ["unknown", "no-access", "too-big", "bad-shape", "photos-unreadable", "sync-key", "stale"] {
            let line = try XCTUnwrap(SyncLine.text(for: code, lastSyncAt: Self.midnight), "\(code) has a line").lowercased()
            for word in banned {
                XCTAssertFalse(line.contains(word), "the \(code) line must not say \"\(word)\": \(line)")
            }
        }
    }

    /// The web's syncBroken ladder. `age` is now minus lastSyncAt; nil is a device that never agreed.
    func testTheCodeFollowsTheWebsPriorityOrder() {
        struct Case { let advisory: String?; let photos: Bool; let key: Bool?; let open: Bool; let age: Double?; let code: String? }
        let old = 2 * Self.day
        var cases: [Case] = [
            .init(advisory: nil, photos: true, key: true, open: false, age: old, code: "photos-unreadable"),
            .init(advisory: nil, photos: true, key: false, open: false, age: nil, code: "photos-unreadable"),
            .init(advisory: nil, photos: true, key: nil, open: true, age: nil, code: "photos-unreadable"),
            .init(advisory: nil, photos: false, key: nil, open: false, age: old, code: nil),
            .init(advisory: nil, photos: false, key: false, open: false, age: old, code: "sync-key"),
            .init(advisory: nil, photos: false, key: false, open: false, age: nil, code: "sync-key"),
            .init(advisory: nil, photos: false, key: false, open: true, age: old, code: nil),
            .init(advisory: nil, photos: false, key: true, open: false, age: old, code: "stale"),
            .init(advisory: nil, photos: false, key: true, open: true, age: old, code: "stale"),
            .init(advisory: nil, photos: false, key: true, open: false, age: Self.day + 1, code: "stale"),
            .init(advisory: nil, photos: false, key: true, open: false, age: Self.day, code: nil),
            .init(advisory: nil, photos: false, key: true, open: false, age: nil, code: nil),
        ]
        for advisory in ["unknown", "no-access", "too-big", "bad-shape"] {
            cases.append(Case(advisory: advisory, photos: true, key: false, open: false, age: old, code: advisory))
            cases.append(Case(advisory: advisory, photos: false, key: nil, open: true, age: nil, code: advisory))
        }
        let now = Self.midnight
        for c in cases {
            let code = SyncLine.code(
                advisory: c.advisory, photosUnreadable: c.photos, hasKey: c.key, panelOpen: c.open,
                lastSyncAt: c.age.map { now - $0 }, now: now, staleMs: Self.day)
            XCTAssertEqual(code, c.code, "advisory=\(c.advisory ?? "nil") photos=\(c.photos) key=\(String(describing: c.key)) open=\(c.open) age=\(String(describing: c.age))")
        }
    }

    /// The limit has one home, src/sync-rules.mjs, and reaches Swift through the rules bundle.
    func testTheStaleLimitIsInTheRulesBundle() async throws {
        let engine = try RulesEngine(bundleURL: RulesGoldenTests.bundleURL)
        let said = try? await engine.constant("SYNC_STALE_MS")
        XCTAssertEqual(said, "86400000", "SYNC_STALE_MS is not in the rules bundle")
    }
}
