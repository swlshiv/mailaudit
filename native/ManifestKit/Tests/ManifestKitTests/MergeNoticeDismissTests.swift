// Dismissing the merge notice on the Kit side (docs/design/native-merge-notice-notes.md item 4; decision
// `native-reply-waits-generation`).
//
// The web's Dismiss sets importMsg to "" (src/app.jsx, the Notice's onDismiss). The next server apply writes
// its own sentence and keeps none of the dismissed one: `serverNotice` remembers only the last apply's
// sentence, so a cut-off finds nothing to keep (src/app.jsx, the server apply's `kept` and `merge` lines).
//
// The client's side is SyncClient.dismissMergeNotice(): it clears mergeNotice, and stats, rev and the ledger
// stay. The next adopted reply sets the notice again.
//
// Fake fixtures only. No Keychain item is read.

import Foundation
import XCTest
@testable import ManifestKit

final class MergeNoticeDismissTests: SyncTestCase {
    // Dismiss clears the sentence and changes nothing else. The web's Dismiss sets only importMsg.
    func testDismissClearsTheNotice() async throws {
        try writeLedger(received: [Self.keyA: 1])
        let store = try makeStore()
        let client = try makeClient(store)
        net.enqueue(okStats(try ledger(received: [Self.keyC: 1]), rev: 8, stats: MergeNoticeKitTests.replyStats))

        let pushed = await client.push()
        XCTAssertEqual(pushed, .applied, "anchor: the reply with stats was adopted")
        XCTAssertNotNil(client.mergeNotice, "anchor: the adopted reply has a notice before Dismiss")

        client.dismissMergeNotice()
        XCTAssertNil(client.mergeNotice, "Dismiss clears the notice")
        XCTAssertEqual(client.stats, MergeNoticeKitTests.replyStats, "Dismiss leaves the stats of the reply alone")
    }

    // A reply adopted after Dismiss sets the notice again, to its own sentence alone: the dismissed sentence is
    // not kept in front of it (the web's `kept` is "" after a Dismiss, so the apply writes only its own merge).
    func testALaterAdoptedReplySetsTheNoticeAgainAfterADismiss() async throws {
        try writeLedger(received: [Self.keyA: 1])
        let store = try makeStore()
        let client = try makeClient(store)
        let stamp: [String: Any] = ["kind": "claim", "at": "2026-08-01", "note": "", "updatedAt": Self.t0]
        net.enqueue(
            okStats(try ledger(received: [Self.keyC: 1]), rev: 8, stats: MergeNoticeKitTests.replyStats),
            okStats(try ledger(received: [Self.keyC: 1], extra: ["stamps": ["A1::Alpha Cards": stamp]]),
                    rev: 9, stats: MergeNoticeKitTests.stampStats))

        let first = await client.push()
        XCTAssertEqual(first, .applied, "anchor: the first reply with stats was adopted")
        client.dismissMergeNotice()
        XCTAssertNil(client.mergeNotice, "anchor: the notice is gone before the later reply")

        let second = await client.push()
        XCTAssertEqual(second, .applied, "anchor: the later reply with stats was adopted")
        XCTAssertEqual(client.stats, MergeNoticeKitTests.stampStats, "anchor: the stats of the later reply are kept")
        XCTAssertEqual(client.mergeNotice,
                       "Merged \u{2014} 1 stamp from the other device. Nothing of yours was lost.",
                       "a reply adopted after a Dismiss sets the notice to its own sentence")
    }
}
