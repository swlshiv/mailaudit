// Wrong-valued stub of the native Recent list (recent-checks-can-be-undone), so the Recent tests compile and fail on
// assertions. The builder moves these declarations to native/ManifestKit/Sources/ManifestKit/, fills the bodies and
// DELETES this file (a type here shadows the library's).

import Observation
@testable import ManifestKit

/// One row, as the bundle's rowLabel, rowView and rowState give it. `state` is "live", "undone", "changed" or "nothing".
public struct RecentRow: Equatable, Sendable {
    public let id, label, subject, figure, seller: String
    public let at: Double
    public let state: String
    /// The time of the undo entry that names this row, nil when none does.
    public let undoneAt: Double?
    /// The undo entry that names this row carries photoLost.
    public let photoLost: Bool
}

/// One group of the bundle's groupByDay: "TODAY", "YESTERDAY" or "MON OCT 5".
public struct RecentDay: Equatable, Sendable {
    public let label: String
    public let rows: [RecentRow]
}

@MainActor @Observable
public final class RecentModel {
    /// The open panel's rows, newest first, frozen when it opened. Empty while closed.
    public private(set) var days: [RecentDay] = []
    /// Whether the Recent cell shows. Read only by enterTab().
    public private(set) var cellShown = false
    /// Whether the cell reads as holding something to undo (false reads "Nothing to undo"). While open it keeps its
    /// value at open; close() re-reads it.
    public private(set) var cellLive = false

    public init(engine: RulesEngine, store: LedgerStore) {}

    /// The Ledger tab is entered: reads cellShown and cellLive, and closes the panel.
    public func enterTab() async throws {}
    public func open() async throws {}
    public func close() async throws {}
    /// Undoes the row with the bundle's undoEntry, saves, and appends its undo entry. False when nothing ran.
    @discardableResult
    public func undo(_ id: String) async throws -> Bool { false }
}
