import Foundation

/// The one Undo, for a Recent row and for each Undo notice (the web's undoRecent): the bundle's undoEntry says what the
/// ledger becomes, and it is saved with the undo's own log entry. It writes a new, later change; no snapshot.
@MainActor
enum RecentUndo {
    private struct Plan {
        let entry: [String: Any]
        let ledger: [String: Any]
        let undo: [String: Any]
    }

    /// The undo of the entry `id` over the store as it is, nil when the row is not live or not in the log.
    private static func plan(_ id: String, store: LedgerStore, engine: RulesEngine) async throws -> Plan? {
        while true {
            guard let entry = store.recentLog().first(where: { $0["id"] as? String == id }) else { return nil }
            let generation = store.generation
            var ledger: [String: Any] = ["items": store.items(), "received": store.received()]
            for key in ["receivedAt", "checkedInAt", "stamps", "envelopes"] { ledger[key] = store.snapshot()[key] }
            var opts: [String: Any] = ["log": store.recentLog()]
            // A restored envelope keeps a photo id only while this device holds the blob
            // (photo-ids-restore-keep-if-known). A folder that cannot be read keeps every id.
            if ["assign", "envelope"].contains(entry["kind"] as? String), entry["op"] as? String != "record",
               ((entry["before"] as? [String: Any])?["photos"] as? [Any])?.isEmpty == false,
               let held = PhotoStore.heldIds(in: PhotoStore.folder(besideLedger: store.fileURL), core: try store.rules()) {
                opts["hasPhoto"] = ["$has": Array(held)]
            }
            let args = "[\(try LiveItems.json(entry)),\(try LiveItems.json(ledger)),\(store.clock()),\(try LiveItems.json(opts))]"
            let out = try await engine.call("undoEntry", args)
            // A write landed during the call: read again.
            guard store.generation == generation else { continue }
            guard let res = try JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any],
                  let next = res["ledger"] as? [String: Any], let undo = res["undo"] as? [String: Any] else { return nil }
            return Plan(entry: entry, ledger: next, undo: undo)
        }
    }

    /// The copies the undo would take back now, 0 when it would not run.
    static func takenBack(_ id: String, store: LedgerStore, engine: RulesEngine) async throws -> Int {
        guard let plan = try await plan(id, store: store, engine: engine) else { return 0 }
        let next = plan.ledger["received"] as? [String: Any] ?? [:]
        return store.received().reduce(0) { $0 + max($1.value - (next[$1.key] as? Int ?? 0), 0) }
    }

    /// Runs the undo. False when the row is not live: nothing is written.
    static func run(_ id: String, store: LedgerStore, engine: RulesEngine) async throws -> Bool {
        guard let plan = try await plan(id, store: store, engine: engine) else { return false }
        let fields: [String]
        switch plan.entry["kind"] as? String {
        case "stamp": fields = ["stamps"]
        case "envelope": fields = ["envelopes"]
        case "assign": fields = ["received", "receivedAt", "checkedInAt", "envelopes"]
        default: fields = ["received", "receivedAt", "checkedInAt"]
        }
        try store.commit {
            store.replace(fields, from: plan.ledger)
            try store.logAction(plan.undo, at: store.clock())
        }
        return true
    }
}
