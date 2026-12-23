import Foundation

/// Keeps ledger.json as raw JSON. An edit touches only `received`, `receivedAt`,
/// `checkedInAt`, `stamps`, `envelopes` and the Recent log `recent`; every other field passes through (native-ledger-is-raw-json).
public final class LedgerStore {
    let fileURL: URL  // internal, for Backup.swift
    let now: () -> Double
    let rulesURL: URL?  // internal, for RecentLog.swift
    var core: RulesCore?
    /// The log entry this session wrote last, which lets a count merge into it (the web's lastEntryId).
    var lastEntryId: String?
    let versions: VersionStore?
    var doc: [String: Any] = [:]
    var loaded = false
    public internal(set) var generation = 0
    /// How many times reset() or restore() replaced the ledger. A load, an adopted reply or an edit does not move it, so
    /// an Undo held from before one of the two reads that it is stale.
    public internal(set) var replacements = 0
    /// How many Posts on Card in Hand saved. A model with a failed-write line reads it to learn that a write has landed
    /// since: a load, a sync or a reply does not move it.
    public internal(set) var postsSaved = 0
    /// Entries the last load dropped from a damaged field; 0 when nothing was damaged.
    public private(set) var droppedCount = 0
    /// Runs after a write the person made was saved: commitReceived, commit(_:) and commitPhoto.
    /// A load and an adopted reply do not run it; a restore and a reset do. A sync client arms its POST timer here.
    var onLocalSave: (() -> Void)?

    /// The app passes the rules.js it ships. Without one, the package resource is used
    /// (tests); Bundle.module traps if that resource is missing.
    public init(fileURL: URL, now: @escaping () -> Double, rulesURL: URL? = nil, versions: VersionStore? = nil) {
        self.fileURL = fileURL
        self.versions = versions
        self.rulesURL = rulesURL
        self.now = now
    }

    public func load() throws {
        loaded = false
        droppedCount = 0
        lastEntryId = nil
        try ingest(Data(contentsOf: fileURL))
        if let log = doc["recent"] {
            do { try putRecent(rules().call("capLog", "[\(try LiveItems.json(log)),\(now())]")) } catch { loaded = false; throw error }
        }
        // Save the mend now, so a relaunch reads it and makes no second copy.
        if droppedCount > 0 { do { try save() } catch { loaded = false; throw error } }
    }

    /// Takes a server ledger the way a load takes the file: the mend, the kept copy, then a
    /// save. If any step fails, the store goes back to what it was (native-ledger-is-raw-json). The view preferences stay
    /// this device's own, as the web's merge keeps them (src/merge-rules.mjs mergeLedger).
    public func adopt(_ ledger: Data) throws {
        if let v = versions, loaded {
            guard let obj = try JSONSerialization.jsonObject(with: ledger) as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
            if let m = obj["mailday"], (m as? Int) != 1 { throw CocoaError(.fileReadCorruptFile) }
            if removes(obj) {
                let (bytes, lines, checked) = try heldBytes()
                try v.put(bytes, label: "before sync", kind: "milestone", lines: lines, checked: checked)
            }
        }
        let own = Self.preferenceKeys.map { ($0, doc[$0]) }
        try adoptRaw(ledger) { mended in
            var next = mended
            for (key, value) in own { next[key] = value }
            return next
        }
    }

    /// `transform` runs on the mended ledger, after ingest and before the save, inside the rollback.
    /// A restore uses it to restamp the mended ledger, so a kept copy holds the bytes given to ingest,
    /// not restamped ones.
    func adoptRaw(_ ledger: Data, transform: (([String: Any]) throws -> [String: Any])? = nil) throws {
        let (oldDoc, oldGen, oldDropped, oldLoaded, oldLast) = (doc, generation, droppedCount, loaded, lastEntryId)
        do {
            try ingest(ledger)
            if let transform { doc = try transform(doc) }
            // The logs of both ledgers, one union and one cap (the web's applyBackup). The next count starts a row.
            try mergeLog(oldDoc["recent"])
            lastEntryId = nil
            try save()
            generation += 1
        } catch {
            (doc, generation, droppedCount, loaded, lastEntryId) = (oldDoc, oldGen, oldDropped, oldLoaded, oldLast)
            throw error
        }
    }

    /// The whole ledger, unknown fields included.
    public func snapshot() -> [String: Any] { doc }

    /// The five fields an edit touches. A sync client compares this with what a reply carried.
    public func userData() -> [String: Any] {
        doc.filter { ["received", "receivedAt", "checkedInAt", "stamps", "envelopes"].contains($0.key) }
    }

    private func ingest(_ data: Data) throws {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if let m = obj["mailday"], (m as? Int) != 1 { throw CocoaError(.fileReadCorruptFile) }
        // The mend is salvageLedger in rules.js, the one home of the rule. The original
        // text goes in as the argument, so no number is re-formatted on the way.
        guard let bundle = rulesURL ?? Bundle.module.url(forResource: "rules", withExtension: "js"),
              let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        let out = try RulesCore(bundleURL: bundle).call("salvageLedger", "[" + text + "]")
        guard let res = try JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any],
              let mended = res["data"] as? [String: Any], let dropped = res["dropped"] as? Int else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if dropped > 0 {
            // Copy first. If the copy fails, load throws and nothing is mended.
            let f = ISO8601DateFormatter()
            f.formatOptions.insert(.withFractionalSeconds)
            let stamp = f.string(from: Date(timeIntervalSince1970: now() / 1000))
                .replacingOccurrences(of: ":", with: "")
            let dir = fileURL.deletingLastPathComponent()
            var n = 1
            while true {
                let name = "ledger.kept-\(stamp)" + (n == 1 ? "" : "-\(n)") + ".json"
                do { try data.write(to: dir.appending(path: name), options: .withoutOverwriting); break }
                catch let e as CocoaError where e.code == .fileWriteFileExists { n += 1 }
            }
        }
        doc = mended
        droppedCount = dropped
        doc["mailday"] = 1
        for k in ["received", "receivedAt", "stamps"] where doc[k] == nil { doc[k] = [String: Any]() }
        if doc["envelopes"] as? [[String: Any]] == nil { doc["envelopes"] = [[String: Any]]() }
        loaded = true
    }

    public func save() throws {
        guard loaded else { throw CocoaError(.fileReadCorruptFile) }
        try snapshotData().write(to: fileURL, options: .atomic)
    }

    /// The raw `items` array, as the rules take it.
    public func items() -> [[String: Any]] { doc["items"] as? [[String: Any]] ?? [] }

    /// The `received` map, key to count.
    public func received() -> [String: Int] { (doc["received"] as? [String: Any] ?? [:]).compactMapValues { $0 as? Int } }

    /// The `receivedAt` map, key to the time of its last check-in or un-check, in milliseconds.
    public func receivedAt() -> [String: Double] { (doc["receivedAt"] as? [String: Any] ?? [:]).compactMapValues { ($0 as? NSNumber)?.doubleValue } }

    /// The `checkedInAt` map, key to the time of its last real check-in, in milliseconds. A restore, an un-check and a
    /// "One fewer" never write it, so a line with no value reads as no check-in (plan check-in-time-field).
    public func checkedInAt() -> [String: Double] { (doc["checkedInAt"] as? [String: Any] ?? [:]).compactMapValues { ($0 as? NSNumber)?.doubleValue } }

    /// The raw `stamps` map, group key to stamp.
    public func stamps() -> [String: [String: Any]] { (doc["stamps"] as? [String: Any] ?? [:]).compactMapValues { $0 as? [String: Any] } }

    /// count 0 is an un-check: drop `received`, stamp `receivedAt`. `time` is the time to stamp; the store's clock when nil.
    /// A count that rises is a check-in and also stamps `checkedInAt`, as the web's isCheckIn rule says; a count that
    /// falls does not. `checkIn: false` is an Undo, which puts a count back and is no check-in.
    public func setReceived(_ key: String, count: Int, at time: Double? = nil, checkIn: Bool = true) {
        var r = doc["received"] as? [String: Any] ?? [:]
        var at = doc["receivedAt"] as? [String: Any] ?? [:]
        let before = (r[key] as? Int) ?? 0
        let stamp = time ?? now()
        if count > 0 { r[key] = count } else { r.removeValue(forKey: key) }
        at[key] = stamp
        if checkIn && count > before {
            var ci = doc["checkedInAt"] as? [String: Any] ?? [:]
            ci[key] = stamp
            doc["checkedInAt"] = ci
        }
        doc["received"] = r
        doc["receivedAt"] = at
        generation += 1
    }

    /// One line to `count`, then save, as the web's setCount: a count that moved logs one entry. If the save fails, the
    /// store goes back to what it was.
    public func commitReceived(_ key: String, count: Int) throws {
        let time = now()
        try commit { try writeCount(key, count: count, at: time) }
    }

    /// The take-back of a Mark all (native-bulk-check-in): every key goes to its count in one save at one clock reading.
    /// `checkedInBack` gives a key whose count it lowers its time from before the Mark all, unless a later check-in has
    /// moved it (see `CheckedInHeld`). `undoing` is the Mark all's log entry, which then reads UNDONE.
    public func commitReceived(_ counts: [String: Int], checkIn: Bool = true, checkedInBack: CheckedInHeld? = nil,
                               undoing: String? = nil) throws {
        guard !counts.isEmpty else { return }
        let time = now()
        try commit {
            for (key, count) in counts {
                let before = (doc["received"] as? [String: Any])?[key] as? Int ?? 0
                setReceived(key, count: count, at: time, checkIn: checkIn)
                if let back = checkedInBack, count < before { giveBackCheckedIn(key, back) }
            }
            if let undoing { try logUndo(of: undoing, at: time) }
        }
    }

    /// The Undo of a check-in puts the line's time back to what it was before the act, but only while the time is still the
    /// one the act left. A later rise, a stepper or a Worker apply, has moved it, and that real check-in stays.
    func giveBackCheckedIn(_ key: String, _ held: CheckedInHeld) {
        if checkedInAt()[key] == held.stamped[key] { setCheckedIn(key, to: held.before[key]) }
    }

    /// Puts one line's check-in time to `time`, or removes it when `time` is nil. With setReceived, the only writer of
    /// `checkedInAt` outside an Undo that replaces the whole field.
    func setCheckedIn(_ key: String, to time: Double?) {
        var ci = doc["checkedInAt"] as? [String: Any] ?? [:]
        if let time { ci[key] = time } else { ci.removeValue(forKey: key) }
        doc["checkedInAt"] = ci
    }

    /// setReceived and its log entry, for a save that holds more than one (Card in Hand).
    func writeCount(_ key: String, count: Int, at time: Double) throws {
        let line = countChange(key, count)
        setReceived(key, count: count, at: time)
        guard line.before != line.after else { return }
        var entry = line.entry
        entry["kind"] = "count"
        try logAction(entry, at: time)
    }

    /// Mark all and Clear, as the web's bulkSet: every line goes to its count (0 un-checks it) in one save at one clock
    /// reading, and the lines that moved are one bulk entry, in the order given. Returns that entry's id, nil when no
    /// line moved.
    @discardableResult
    func commitBulk(_ counts: [(key: String, count: Int)], gk: String) throws -> String? {
        guard !counts.isEmpty else { return nil }
        let time = now()
        var id: String?
        try commit {
            let moved = counts.map { countChange($0.key, $0.count) }.filter { $0.before != $0.after }
            for (key, count) in counts { setReceived(key, count: count, at: time) }
            if !moved.isEmpty { id = try logAction(["kind": "bulk", "gk": gk, "counts": moved.map(\.entry)], at: time) }
        }
        return id
    }

    /// What an entry holds for one line, read before the write.
    private func countChange(_ key: String, _ count: Int) -> (before: Int, after: Int, entry: [String: Any]) {
        let before = received()[key] ?? 0
        let after = max(count, 0)
        return (before, after, ["key": key, "before": before, "after": after, "checkedBefore": checkedInAt()[key] ?? NSNull()])
    }

    public func setStamp(_ key: String, kind: String, note: String, at: String) {
        putStamp(key, ["kind": kind, "note": note, "at": at, "updatedAt": now()])
    }

    /// Stores a stamp record as the bundle's nextStamp made it (StampWriter), so the record is built in one place.
    func putStamp(_ key: String, _ record: [String: Any]) {
        var s = doc["stamps"] as? [String: Any] ?? [:]
        s[key] = record
        doc["stamps"] = s
        generation += 1
    }

    /// A removal keeps the key as a tombstone with kind, note and date cleared, so it wins a merge and a restore or
    /// a backup cannot bring the old note back (stamp-removal-writes-a-tombstone). The web writes the same record.
    public func removeStamp(_ key: String) { removeStamp(key, at: now()) }

    func removeStamp(_ key: String, at time: Double) {
        putStamp(key, ["kind": "", "note": "", "at": "", "updatedAt": time])
    }

    /// A discard leaves a tombstone: deletedAt set, entries and photos emptied.
    public func discardEnvelope(_ id: String) { discardEnvelope(id, at: now()) }

    func discardEnvelope(_ id: String, at t: Double) {
        var list = doc["envelopes"] as? [[String: Any]] ?? []
        if let i = list.firstIndex(where: { ($0["id"] as? String) == id }) {
            list[i]["deletedAt"] = t
            list[i]["updatedAt"] = t
            list[i]["entries"] = [Any]()
            list[i]["photos"] = [Any]()
        }
        doc["envelopes"] = list
        generation += 1
    }

    /// The fields an Undo writes, whole, as the bundle gave them.
    func replace(_ fields: [String], from next: [String: Any]) {
        for field in fields {
            if field == "envelopes" {
                doc[field] = (next[field] as? [[String: Any]] ?? []).map { e in
                    var e = e
                    if e["photos"] == nil { e["photos"] = [Any]() }
                    return e
                }
            } else {
                doc[field] = next[field]
            }
        }
        generation += 1
    }

    /// The store's clock, so a record written beside a check-in carries the same time.
    func clock() -> Double { now() }

    /// The raw `envelopes`, tombstones included, in file order.
    func envelopeRecords() -> [[String: Any]] { doc["envelopes"] as? [[String: Any]] ?? [] }

    /// Puts a new envelope record at the top of the pile.
    func addEnvelope(_ record: [String: Any]) {
        doc["envelopes"] = [record] + envelopeRecords()
        generation += 1
    }

    /// Replaces the record with the same id where it stands, or puts it at the top.
    func replaceEnvelope(_ record: [String: Any]) {
        var list = envelopeRecords()
        if let i = list.firstIndex(where: { ($0["id"] as? String) == (record["id"] as? String) }) { list[i] = record } else { list.insert(record, at: 0) }
        doc["envelopes"] = list
        generation += 1
    }

    /// Runs the edits, then saves once. If an edit or the save fails, every edit is undone,
    /// the generation too. One assign touches three fields and may not land in part.
    func commit(_ edits: () throws -> Void) throws {
        let (oldDoc, oldGen, oldLast) = (doc, generation, lastEntryId)
        do { try edits(); try save() } catch { (doc, generation, lastEntryId) = (oldDoc, oldGen, oldLast); throw error }
        onLocalSave?()
    }

    /// The save path of a model that shows its failure (OrphanedModel, HandModel): one home for the "Could not save." line.
    /// A good save clears `failure`; a bad one sets it and rethrows.
    func commit(noting failure: inout String?, _ edits: () throws -> Void) throws {
        do { try commit(edits); failure = nil } catch {
            failure = "Could not save. \(error.localizedDescription)"
            throw error
        }
    }
}

/// The check-in times around a Mark all, which its Undo may reverse: each line's time `before` the act, and the time the
/// act left (`stamped`). A line absent from a map has no time.
public struct CheckedInHeld: Equatable, Sendable {
    let before: [String: Double]
    let stamped: [String: Double]
    static let none = CheckedInHeld(before: [:], stamped: [:])
}

public enum LedgerEditError: Error, Equatable { case noLiveEnvelope(String) }

/// Photo ids in the ledger. The blob never enters it (photos-stay-out-of-the-ledger).
public extension LedgerStore {
    /// Ids of live envelopes, each once, in envelope order. This is `referenced` for the photo plan.
    func photoIDs() -> [String] {
        var seen = Set<String>()
        return liveEnvelopes().flatMap { PhotoIds.strings($0["photos"]) }.filter { seen.insert($0).inserted }
    }

    func hasLiveEnvelope(_ id: String) -> Bool { liveIndex(id) != nil }

    /// Appends `id` to the live envelope's `photos` and sets its `updatedAt`, so a merge sees an edit.
    /// If the save fails, the store goes back to what it was.
    func commitPhoto(_ id: String, toEnvelope envelopeID: String) throws {
        guard let i = liveIndex(envelopeID) else { throw LedgerEditError.noLiveEnvelope(envelopeID) }
        var list = doc["envelopes"] as? [[String: Any]] ?? []
        let before = list[i]
        let time = now()
        list[i]["photos"] = (list[i]["photos"] as? [Any] ?? []) + [id]  // every entry stays, whatever its type
        list[i]["updatedAt"] = time
        try commit {
            doc["envelopes"] = list
            generation += 1
            try logEnvelope("edit", before: before, after: list[i], at: time)
        }
    }

    private func liveEnvelopes() -> [[String: Any]] {
        (doc["envelopes"] as? [[String: Any]] ?? []).filter { $0["deletedAt"] == nil }
    }

    private func liveIndex(_ id: String) -> Int? {
        (doc["envelopes"] as? [[String: Any]] ?? []).firstIndex { ($0["id"] as? String) == id && $0["deletedAt"] == nil }
    }
}
