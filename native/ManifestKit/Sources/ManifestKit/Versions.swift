import Foundation
import Observation

public struct VersionRecord: Equatable, Sendable {
    public let id: String
    public let at: Double
    public let label: String
    public let kind: String
    public let lines: Int
    public let checked: Int
    public init(id: String, at: Double, label: String, kind: String, lines: Int, checked: Int) {
        self.id = id; self.at = at; self.label = label; self.kind = kind; self.lines = lines; self.checked = checked
    }
}

public enum VersionError: Error, Equatable, Sendable {
    case unreadable(String)
    case corrupt(String)
}

/// Saved versions of the ledger, one folder: <id>.bin holds the bytes as given, <id>.json the
/// record. Retention is the bundle's prunePlan; Swift holds no copy of it
/// (retention-tiers-are-unioned, milestones-taken-before-risk).
public final class VersionStore {
    let directory: URL
    let now: () -> Double
    let rulesURL: URL?

    /// The `versions` folder beside ledger.json (native-files-are-frozen). The one home of the name.
    public static func folder(besideLedger fileURL: URL) -> URL {
        fileURL.deletingLastPathComponent().appending(path: "versions", directoryHint: .isDirectory)
    }

    public init(directory: URL, now: @escaping () -> Double, rulesURL: URL? = nil) {
        self.directory = directory; self.now = now; self.rulesURL = rulesURL
    }

    @discardableResult
    public func put(_ data: Data, label: String, kind: String = "milestone", lines: Int = 0, checked: Int = 0) throws -> VersionRecord {
        let at = now()
        let id = "v\(Int(at))-\(UUID().uuidString.prefix(8).lowercased())"
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: directory.appending(path: id + ".bin"), options: .atomic)
        let meta: [String: Any] = ["id": id, "at": at, "label": label, "kind": kind, "lines": lines, "checked": checked]
        try JSONSerialization.data(withJSONObject: meta).write(to: directory.appending(path: id + ".json"), options: .atomic)
        do { try prune() } catch {}
        return VersionRecord(id: id, at: at, label: label, kind: kind, lines: lines, checked: checked)
    }

    public func list() throws -> [VersionRecord] {
        guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        var out: [VersionRecord] = []
        for n in names where n.hasSuffix(".json") {
            guard let o = try JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: n))) as? [String: Any],
                  let id = o["id"] as? String, let at = (o["at"] as? NSNumber)?.doubleValue else { continue }
            out.append(VersionRecord(id: id, at: at, label: o["label"] as? String ?? "", kind: o["kind"] as? String ?? "",
                                     lines: (o["lines"] as? NSNumber)?.intValue ?? 0, checked: (o["checked"] as? NSNumber)?.intValue ?? 0))
        }
        return out.sorted { ($0.at, $0.id) > ($1.at, $1.id) }
    }

    public func data(for id: String) throws -> Data {
        guard let d = try? Data(contentsOf: directory.appending(path: id + ".bin")) else { throw VersionError.unreadable(id) }
        return d
    }

    public func remove(_ id: String) throws {
        // The record goes first: a half-removed version must not list with no bytes behind it.
        for ext in ["json", "bin"] {
            do { try FileManager.default.removeItem(at: directory.appending(path: "\(id).\(ext)")) }
            catch let e as CocoaError where e.code == .fileNoSuchFile {}
        }
    }

    func prune() throws {
        guard let bundle = rulesURL ?? Bundle.module.url(forResource: "rules", withExtension: "js") else { throw CocoaError(.fileNoSuchFile) }
        let recs = try list().map { ["id": $0.id, "at": $0.at, "kind": $0.kind] as [String: Any] }
        let args = try JSONSerialization.data(withJSONObject: [recs, now()] as [Any])
        let out = try RulesCore(bundleURL: bundle).call("prunePlan", String(decoding: args, as: UTF8.self))
        for id in (try JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String]) ?? [] { try remove(id) }
    }
}

extension LedgerStore {
    func heldBytes() throws -> (Data, Int, Int) {
        guard loaded else { return (try Data(contentsOf: fileURL), 0, 0) }
        let checked = received().values.reduce(0, +)
        return (try snapshotData(), items().count, checked)
    }

    /// True when the incoming ledger takes away something this one holds. The rule is
    /// removesSomething in rules.js, the one home of it (rules-run-in-javascriptcore). When the
    /// bundle cannot be read or run the answer is true: a reply that removes nothing gets a spare
    /// milestone, and one that removes something is never left without its milestone.
    func removes(_ incoming: [String: Any]) -> Bool {
        guard let bundle = versions?.rulesURL ?? Bundle.module.url(forResource: "rules", withExtension: "js") else { return true }
        let held: [String: Any] = ["received": doc["received"] ?? [String: Any](),
                                   "envelopes": doc["envelopes"] ?? [Any](),
                                   "stamps": doc["stamps"] ?? [String: Any]()]
        let theirs: [String: Any] = ["received": incoming["received"] ?? [String: Any](),
                                     "envelopes": incoming["envelopes"] ?? [Any](),
                                     "stamps": incoming["stamps"] ?? [String: Any]()]
        guard let args = try? JSONSerialization.data(withJSONObject: [held, theirs] as [Any]),
              let out = try? RulesCore(bundleURL: bundle).call("removesSomething", String(decoding: args, as: UTF8.self))
        else { return true }
        return out != "false"
    }

    /// The milestone comes first: if it cannot be saved, nothing is cleared.
    public func reset() throws {
        let (bytes, lines, checked) = try heldBytes()
        if let v = versions { try v.put(bytes, label: "before reset", kind: "milestone", lines: lines, checked: checked) }
        let (oldDoc, oldGen, oldLoaded, oldLast) = (doc, generation, loaded, lastEntryId)
        doc = ["mailday": 1, "items": [Any](), "received": [String: Any](), "receivedAt": [String: Any](), "checkedInAt": [String: Any](), "stamps": [String: Any](), "envelopes": [Any]()]
        // The log stays: a synced log could not clear, and each row guards itself (recent-checks-can-be-undone).
        doc["recent"] = oldDoc["recent"]
        lastEntryId = nil
        loaded = true
        generation += 1
        do { try save() } catch { (doc, generation, loaded, lastEntryId) = (oldDoc, oldGen, oldLoaded, oldLast); throw error }
        replacements += 1
        onLocalSave?()
    }

    /// Refuses a version that is not a ledger before it spends a milestone slot, then applies it
    /// through adoptRaw, the path a server reply takes (every-restore-passes-applybackup).
    public func restore(_ id: String) throws {
        guard let v = versions else { throw VersionError.unreadable(id) }
        let bytes: Data
        do { bytes = try v.data(for: id) } catch { throw VersionError.unreadable(id) }
        guard let o = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any],
              o["mailday"] == nil || (o["mailday"] as? Int) == 1 else { throw VersionError.corrupt(id) }
        let kept = keepingHeldPhotos(bytes, from: o, rules: v.rulesURL)
        // The bundle must run before the milestone is spent: a probe call refuses the restore with
        // nothing spent and nothing changed. The restamp itself runs on the mended ledger, inside adoptRaw.
        let cur = doc.filter { ["received", "receivedAt", "checkedInAt", "stamps", "envelopes"].contains($0.key) }
        let core = try restampCore(rules: v.rulesURL)
        _ = try core.call("restampRestore", String(decoding: JSONSerialization.data(withJSONObject: [cur, [String: Any](), now()] as [Any]), as: UTF8.self))
        let (held, lines, checked) = try heldBytes()
        try v.put(held, label: "before restore", kind: "milestone", lines: lines, checked: checked)
        try adoptRaw(kept) { try self.restamped($0, cur: cur, core: core) }
        replacements += 1
        onLocalSave?()
    }

    private func restampCore(rules: URL?) throws -> RulesCore {
        guard let bundle = rules ?? Bundle.module.url(forResource: "rules", withExtension: "js") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try RulesCore(bundleURL: bundle)
    }

    /// A restore is a change made now: restampRestore in rules.js gives the store's clock to every
    /// check-in key, stamp and envelope of either ledger (decision a-restore-is-not-local, the one
    /// home of the rule). `data` is the mended version and `cur` the ledger it replaces.
    private func restamped(_ mended: [String: Any], cur: [String: Any], core: RulesCore) throws -> [String: Any] {
        var data = mended
        let args = try JSONSerialization.data(withJSONObject: [cur, data, now()] as [Any])
        let out = try core.call("restampRestore", String(decoding: args, as: UTF8.self))
        guard let stamped = try JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        for field in ["receivedAt", "checkedInAt", "stamps", "envelopes"] { data[field] = stamped[field] }
        return data
    }

    /// A restore drops each photo id this device does not hold (photo-ids-restore-keep-if-known). Held is
    /// nil when the photo folder or the rules cannot be read, and nil keeps every id (photo-ids-unreadable-local).
    private func keepingHeldPhotos(_ bytes: Data, from parsed: [String: Any], rules: URL?) -> Data {
        guard var envelopes = parsed["envelopes"] as? [[String: Any]] else { return bytes }
        let core = (rules ?? Bundle.module.url(forResource: "rules", withExtension: "js")).flatMap { try? RulesCore(bundleURL: $0) }
        let held = core.flatMap { PhotoStore.heldIds(in: PhotoStore.folder(besideLedger: fileURL), core: $0) }
        var changed = false
        for i in envelopes.indices {
            guard let ids = envelopes[i]["photos"] as? [String] else { continue }
            let kept = PhotoIds.kept(ids, held: held, on: .restore)
            if kept != ids { envelopes[i]["photos"] = kept; changed = true }
        }
        guard changed else { return bytes }  // no id dropped: the original bytes go through untouched
        var out = parsed
        out["envelopes"] = envelopes
        // Same options as the ledger save (snapshotData). If this fails, keep every id (fail-keep).
        return (try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys])) ?? bytes
    }
}

public enum VersionNotice {
    static func cards(_ n: Int) -> String { "\(n) Card\(n == 1 ? "" : "s")" }
    public static func resetAsk(cards n: Int) -> String { "Tap Again to Clear \(cards(n))" }
    public static func restoreAsk(cards n: Int) -> String { "Tap Again to Replace \(cards(n))" }
    public static let unreadable = "That version could not be read from this device."
    public static let corrupt = "That version could not be restored \u{2014} it looks corrupt."
}

public struct VersionRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let label: String
    public let at: Double
    public let isMilestone: Bool
    public let counts: String
}
public enum VersionSite: Hashable, Sendable { case reset; case version(String) }
public struct RowError: Equatable, Sendable {
    public let site: VersionSite
    public let message: String
    public init(site: VersionSite, message: String) { self.site = site; self.message = message }
}
public enum VersionAsk: Equatable, Sendable {
    case reset(cards: Int)
    case restore(id: String, cards: Int)
}

@MainActor @Observable
public final class VersionsModel {
    private let store: LedgerStore
    private let versions: VersionStore
    public private(set) var rows: [VersionRow] = []
    public private(set) var listError: String?
    public private(set) var ask: VersionAsk?
    public private(set) var error: RowError?
    /// How long an armed ask waits before it lapses: the web's 4000 ms. The UI tests launch the app with
    /// `-ManifestUITestAskLapseMs` for a longer one, so a slow runner's reads do not outlast it; the lapse tests keep 4000.
    nonisolated public static let defaultLapseMs = 4000
    private let lapseMs: Int
    private let sleep: @Sendable (Int) async -> Void
    @ObservationIgnored private var lapse: Task<Void, Never>?

    /// The real timer, on a dispatch timer and not `Task.sleep`: a lapse task that called `Task.sleep` aborted the CI test
    /// process (Xcode 26.6, signal 6) in a later test of PhotoIdsRestoreTests, and the cause is not found (a bandaid, debt `native-task-sleep-abort-ci`).
    public nonisolated static func realSleep(_ ms: Int) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(ms)) { done.resume() }
        }
    }

    public init(
        store: LedgerStore, versions: VersionStore, lapseMs: Int = VersionsModel.defaultLapseMs,
        sleep: @escaping @Sendable (Int) async -> Void = VersionsModel.realSleep
    ) { self.store = store; self.versions = versions; self.lapseMs = lapseMs; self.sleep = sleep }

    public func refresh() {
        do {
            rows = try versions.list().map {
                VersionRow(id: $0.id, label: $0.label, at: $0.at, isMilestone: $0.kind == "milestone", counts: "\($0.lines)/\($0.checked)")
            }
            listError = nil
        } catch { listError = "The versions on this device could not be read." }
    }

    private func ledgerCards() -> Int { store.items().reduce(0) { $0 + (($1["qty"] as? NSNumber)?.intValue ?? 0) } }
    private func envelopeCards() -> Int {
        store.envelopeRecords().filter { $0["deletedAt"] == nil }
            .flatMap { $0["entries"] as? [[String: Any]] ?? [] }.reduce(0) { $0 + (($1["qty"] as? NSNumber)?.intValue ?? 0) }
    }

    public func pressReset() {
        guard case .reset = ask else { arm(.reset(cards: ledgerCards() + envelopeCards())); return }
        disarm(); error = nil
        do { try store.reset() } catch { self.error = RowError(site: .reset, message: "The ledger could not be reset.") }
        refresh()
    }

    public func pressRestore(_ id: String) {
        guard case .restore(let armed, _) = ask, armed == id else { arm(.restore(id: id, cards: ledgerCards())); return }
        disarm(); error = nil
        do { try store.restore(id) }
        catch VersionError.unreadable { error = RowError(site: .version(id), message: VersionNotice.unreadable) }
        catch VersionError.corrupt { error = RowError(site: .version(id), message: VersionNotice.corrupt) }
        catch { self.error = RowError(site: .version(id), message: "That version could not be restored.") }
        refresh()
    }

    public func cancelAsk() { disarm() }

    /// The web's shared `arm` (src/app.jsx): one ask and one timer, and a lapse only disarms.
    private func arm(_ next: VersionAsk) {
        disarm()
        ask = next
        lapse = Task { [weak self, sleep = self.sleep, lapseMs = self.lapseMs] in
            await sleep(lapseMs)
            // A cancelled timer's sleep still returns here, and must not clear a newer ask.
            if !Task.isCancelled { self?.ask = nil }
        }
    }

    private func disarm() { lapse?.cancel(); ask = nil }
}
