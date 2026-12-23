import Foundation
import Observation

/// One row, as the bundle's rowLabel, rowView and rowState give it. `state` is "live", "undone", "changed" or "nothing".
public struct RecentRow: Equatable, Sendable {
    public let id, label, subject, figure, seller: String
    public let at: Double
    public let state: String
    /// The time of the undo entry that names this row, nil when none does.
    public let undoneAt: Double?
    /// The undo entry that names this row carries photoLost.
    public let photoLost: Bool
    /// The spoken name of the row's Undo, the bundle's undoName.
    public let undoName: String
}

/// One group of the bundle's groupByDay: "TODAY", "YESTERDAY" or "MON OCT 5".
public struct RecentDay: Equatable, Sendable {
    public let label: String
    public let rows: [RecentRow]
}

/// The Recent cell and panel on the Ledger tab (recent-checks-can-be-undone; src/app.jsx `toggleRecent`, `RecentPanel`).
/// The rows freeze at open (no-layout-shift-under-pointer): an action made meanwhile shows on the next open, and an undo
/// changes only its own row.
@MainActor @Observable
public final class RecentModel {
    @ObservationIgnored private let engine: RulesEngine
    @ObservationIgnored private let store: LedgerStore
    /// The ids the open panel lists; nil while closed.
    @ObservationIgnored private var frozen: [String]?
    /// Bumped by each build, so a build that a newer one overtook drops its result.
    @ObservationIgnored private var epoch = 0
    /// Bumped by each close and tab entry, so an open() still in flight does not open the panel after it.
    @ObservationIgnored private var closes = 0
    /// Set when an Undo was saved but the rows could not be read again.
    public private(set) var refreshError: String?
    /// Whether the panel is open. It can be open with no rows.
    public private(set) var isOpen = false
    /// The open panel's rows, newest first. Empty while closed.
    public private(set) var days: [RecentDay] = []
    /// Whether the Recent cell shows. Read only by enterTab().
    public private(set) var cellShown = false
    /// Whether the cell reads as holding something to undo (false reads "Nothing to undo"). While open it keeps its
    /// value at open; close() re-reads it.
    public private(set) var cellLive = false

    public init(engine: RulesEngine, store: LedgerStore) {
        self.engine = engine
        self.store = store
    }

    /// The Ledger tab is entered: reads cellShown and cellLive, and closes the panel. Synchronous, so the row is in or
    /// out before the tab draws and nothing moves after (the web's useLayoutEffect).
    public func enterTab() throws {
        drop()
        let live = try isLive()
        cellShown = live
        cellLive = live
    }

    /// A close or a tab entry while this runs wins: the panel stays closed. A failure leaves it closed and is thrown.
    public func open() async throws {
        let asked = closes
        do {
            let log = store.recentLog().filter { $0["kind"] as? String != "undo" }
            let listed = try await map("rowListed", log, [try ledger()], as: [Bool].self)
            guard asked == closes else { return }
            cellLive = try isLive()
            frozen = zip(log, listed).compactMap { $1 ? $0["id"] as? String : nil }
            try await build()
            isOpen = frozen != nil
        } catch {
            guard asked == closes else { return }
            drop()
            throw error
        }
    }

    public func close() async throws {
        drop()
        cellLive = try isLive()
    }

    /// The ledger moved under the tab (a reply, a restore): the open rows read their states again, or the closed cell
    /// its value. No row is added, and the cell neither shows nor hides.
    public func refresh() async throws {
        if frozen == nil { cellLive = try isLive() } else { try await build() }
    }

    /// Undoes the row with the bundle's undoEntry, saves, and appends its undo entry. False when nothing ran.
    @discardableResult
    public func undo(_ id: String) async throws -> Bool {
        let ran = try await RecentUndo.run(id, store: store, engine: engine)
        // The write has landed, so a failed read is not a failed Undo and is not thrown.
        do {
            try await refresh()
            refreshError = nil
        } catch {
            refreshError = "Saved, but the list could not refresh. \(error.localizedDescription)"
        }
        return ran
    }

    private func drop() {
        epoch += 1
        closes += 1
        refreshError = nil
        frozen = nil
        isOpen = false
        days = []
    }

    private func ledger() throws -> [String: Any] {
        var out: [String: Any] = ["items": store.items()]
        for key in ["received", "receivedAt", "checkedInAt", "stamps", "envelopes"] { out[key] = store.snapshot()[key] }
        return out
    }

    /// On the store's synchronous rules, for enterTab().
    private func isLive() throws -> Bool {
        try store.rules().call("isLive", "[\(try LiveItems.json(store.recentLog())),\(try LiveItems.json(try ledger()))]") == "true"
    }

    /// `Rules[rule](entry, ...rest)` for each of `list`, one engine hop.
    private func map<T: Decodable>(_ rule: String, _ list: [[String: Any]], _ rest: [Any], as type: T.Type) async throws -> T {
        let out = try await engine.map(rule, try LiveItems.json(list), try LiveItems.json(rest))
        return try JSONDecoder().decode(T.self, from: Data(out.utf8))
    }

    private struct View: Decodable { let subject, figure, seller: String }
    private struct Group: Decodable {
        struct Row: Decodable { let id: String }
        let label: String
        let rows: [Row]
    }

    private func build() async throws {
        guard let ids = frozen else { return }
        epoch += 1
        let mine = epoch
        let log = store.recentLog()
        let ledger = try ledger()
        let byId = Dictionary(log.compactMap { e in (e["id"] as? String).map { ($0, e) } }, uniquingKeysWith: { a, _ in a })
        let undone = Dictionary(log.filter { $0["kind"] as? String == "undo" }.compactMap { e in (e["of"] as? String).map { ($0, e) } },
                                uniquingKeysWith: { a, _ in a })
        // A row the log has since dropped (the cap) leaves the list.
        let entries = ids.compactMap { byId[$0] }
        let labels = try await map("rowLabel", entries, [], as: [String].self)
        let views = try await map("rowView", entries, [ledger], as: [View].self)
        let states = try await map("rowState", entries, [log, ledger], as: [String].self)
        var rows: [String: RecentRow] = [:]
        for (i, entry) in entries.enumerated() {
            guard let id = entry["id"] as? String else { continue }
            let v = views[i]
            let name = try await engine.call("undoName", "[\(try LiveItems.json(entry)),\(try LiveItems.json(["subject": v.subject, "seller": v.seller]))]")
            let u = undone[id]
            rows[id] = RecentRow(
                id: id, label: labels[i], subject: v.subject, figure: v.figure, seller: v.seller,
                at: (entry["at"] as? NSNumber)?.doubleValue ?? 0, state: states[i],
                undoneAt: (u?["at"] as? NSNumber)?.doubleValue, photoLost: ((u?["photoLost"] as? NSNumber)?.intValue ?? 0) > 0,
                undoName: try JSONDecoder().decode(String.self, from: Data(name.utf8)))
        }
        let timed = entries.map { ["id": $0["id"] ?? "", "at": $0["at"] ?? 0] as [String: Any] }
        let out = try await engine.call("groupByDay", "[\(try LiveItems.json(timed)),\(store.clock())]")
        let groups = try JSONDecoder().decode([Group].self, from: Data(out.utf8))
        guard mine == epoch else { return }
        days = groups.map { g in RecentDay(label: g.label, rows: g.rows.compactMap { rows[$0.id] }) }
    }
}
