// Adopting a sync reply keeps this device's view preferences: Sorted by (sortBy) and Orders from (dateFilter). The web's
// merge keeps them the same way (src/merge-rules.mjs mergeLedger). The reply's check-in still arrives.
//
// Fake fixtures only. The seed is the shared ledger fixture (writeSeed), and the clock is LedgerStoreTests.t0.
import Foundation
import XCTest
@testable import ManifestKit

extension LedgerStoreTests {
    /// This device set Sorted by seller and Orders from 30 days. The reply, from the other device, set Sorted by value and
    /// Orders from All time, and carries one check-in. The check-in arrives. This device's two choices stay, in memory and in
    /// the saved file.
    func testAReplyKeepsThisDevicesSortAndDateFilter() throws {
        try writeSeed(extra: [
            "sortBy": "seller",
            "dateFilter": ["preset": 30, "from": "", "to": ""],
        ])
        let store = makeStore()
        try store.load()
        XCTAssertEqual(store.snapshot()["sortBy"] as? String, "seller", "scope: this device's Sorted by did not load")

        var reply = store.snapshot()
        reply["sortBy"] = "value"
        reply["dateFilter"] = ["preset": "all", "from": "", "to": ""]
        reply["received"] = [LedgerStoreTests.itemKey: 1]
        let data = try JSONSerialization.data(withJSONObject: reply)

        try store.adopt(data)

        XCTAssertEqual(store.received()[LedgerStoreTests.itemKey], 1, "control: the reply's check-in did not arrive")
        XCTAssertEqual(store.snapshot()["sortBy"] as? String, "seller", "the reply's Sorted by replaced this device's")
        assertSameJSON(store.snapshot()["dateFilter"], ["preset": 30, "from": "", "to": ""],
                       "the reply's Orders from replaced this device's")

        let saved = try readSaved()
        XCTAssertEqual(saved["sortBy"] as? String, "seller", "the saved file does not hold this device's Sorted by")
        assertSameJSON(saved["dateFilter"], ["preset": 30, "from": "", "to": ""],
                       "the saved file does not hold this device's Orders from")
    }
}
