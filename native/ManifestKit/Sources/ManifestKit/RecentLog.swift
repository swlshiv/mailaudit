import Foundation

/// The Recent log in the ledger, the field `recent` (recent-checks-can-be-undone). Every rule, the merge and the cap
/// included, is in the bundle (rules-run-in-javascriptcore); the store holds the list and the writers call logAction
/// inside their own save.
extension LedgerStore {
    /// The store's own synchronous rules, loaded once.
    func rules() throws -> RulesCore {
        if let core { return core }
        guard let bundle = rulesURL ?? Bundle.module.url(forResource: "rules", withExtension: "js") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let made = try RulesCore(bundleURL: bundle)
        core = made
        return made
    }

    func recentLog() -> [[String: Any]] { doc["recent"] as? [[String: Any]] ?? [] }

    private func value(_ json: String) throws -> Any {
        try JSONSerialization.jsonObject(with: Data(json.utf8), options: .fragmentsAllowed)
    }

    /// An empty log is not written, as on the web.
    func putRecent(_ json: String) throws {
        let list = try value(json) as? [[String: Any]] ?? []
        if list.isEmpty { doc.removeValue(forKey: "recent") } else { doc["recent"] = list }
    }

    func mergeLog(_ other: Any?) throws {
        guard other != nil || doc["recent"] != nil else { return }
        let args = "[\(try LiveItems.json(other ?? [Any]())),\(try LiveItems.json(recentLog())),\(now())]"
        try putRecent(rules().call("mergeRecent", args))
    }

    /// The web's logAction: a missing id is made here, a count may merge into the last entry, then the cap. Returns the
    /// id of the entry that holds the action.
    @discardableResult
    func logAction(_ entry: [String: Any], at time: Double) throws -> String {
        var e = entry
        e["at"] = e["at"] ?? time
        if e["id"] == nil { e["id"] = try value(rules().call("newEntryId", "[]")) }
        let last: Any = lastEntryId ?? NSNull()
        let added = try rules().call("addEntry", "[\(try LiveItems.json(recentLog())),\(try LiveItems.json(e)),\(try LiveItems.json(last))]")
        guard let out = try value(added) as? [String: Any], let log = out["log"], let id = out["lastId"] as? String else {
            throw RulesFailure.threw("addEntry gave \(added)")
        }
        try putRecent(rules().call("capLog", "[\(try LiveItems.json(log)),\(time)]"))
        lastEntryId = id
        return id
    }

    /// The `undo` entry for a take-back the bundle's undoEntry did not run, in the shape that one gives:
    /// {id, at, kind, of}.
    func logUndo(of id: String, at time: Double) throws {
        try logAction(["kind": "undo", "of": id], at: time)
    }

    /// A stamp write, after it: `before` is the record it replaced. A record with no kind logs as none.
    func logStamp(_ gk: String, before: [String: Any]?, at time: Double) throws {
        func live(_ record: [String: Any]?) throws -> Any {
            guard let record, try rules().call("hasStamp", "[\(try LiveItems.json(record))]") == "true" else { return NSNull() }
            return record
        }
        try logAction(["kind": "stamp", "gk": gk, "before": try live(before), "after": try live(stamps()[gk]), "updatedAt": time], at: time)
    }

    /// An envelope recorded, edited or discarded. `after` of a discard is the web's tombstone, whatever the store keeps.
    func logEnvelope(_ op: String, before: [String: Any]?, after: [String: Any], at time: Double) throws {
        try logAction(["kind": "envelope", "op": op, "before": before ?? NSNull(), "after": after, "updatedAt": time], at: time)
    }

    func tombstone(_ record: [String: Any], at time: Double) throws -> [String: Any] {
        let out = try rules().call("tombstoneOf", "[\(try LiveItems.json(record)),\(time)]")
        guard let made = try value(out) as? [String: Any] else { throw RulesFailure.threw("tombstoneOf gave \(out)") }
        return made
    }
}
