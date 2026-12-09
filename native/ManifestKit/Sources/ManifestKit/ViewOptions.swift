import Foundation
import Observation

/// The two list tabs that have the Filters popover.
public enum ListTab: Sendable { case packages, tally }

/// The Packages sort keys. The raw value is the key sortPackages takes.
public enum PackageSort: String, CaseIterable, Sendable {
    case newest, oldest, value, rate, seller
}

/// The Orders from presets (src/app.jsx `dateFilter.preset`).
public enum RangePreset: CaseIterable, Sendable {
    case all, d30, d45, d60, d90, days, custom
}

/// Orders from, the filter the bundle's dateRange reads: `from` and `to` are ISO days, `days` the text of the Last field.
public struct DateFilter: Equatable, Sendable {
    public var preset = RangePreset.all
    public var from = ""
    public var to = ""
    public var days: String?

    public init() {}
}

/// A canceled order, as the bundle's canceledPackagesOf returns it (canceled-orders-leave-the-list).
public struct CanceledPackage: Decodable, Equatable, Sendable {
    public let gk, orderId, seller, date: String
    public let items: [LedgerItem]
}

/// The view choices the app keeps outside the ledger. Showing is one choice for Packages, Tally and the Ledger tab's View
/// group (src/app.jsx `hideDone`), and is never saved (saved-state-shape, ruled-head-showing-unreceived). "Keep typing" is a
/// setting of this device, in UserDefaults and never in ledger.json (find-refocus-after-check-in).
@MainActor @Observable
public final class ViewOptions {
    /// The UserDefaults key of "Keep typing". The name is frozen (native-files-are-frozen).
    public static let refocusKey = "dev.shivinate.manifest.refocusAfterCheckIn"

    /// Showing: true is Unreceived. Every launch starts there.
    public var hideDone = true
    /// Orders from, one choice for Packages and Tally. Not built yet.
    public internal(set) var dateFilter = DateFilter()
    /// The canceled lines the ledger holds, and their orders, newest first. Not built yet.
    public internal(set) var canceledCount = 0
    public internal(set) var canceled: [CanceledPackage] = []
    /// "Keep typing": after a check-in under a Find query, the Find pill takes focus again. On when no value is saved.
    public var refocusAfterCheckIn: Bool {
        didSet { defaults.set(refocusAfterCheckIn, forKey: Self.refocusKey) }
    }
    @ObservationIgnored private let defaults: UserDefaults
    /// The store's clock when the app last left the foreground. nil while it is in front.
    @ObservationIgnored private var leftAt: Double?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        refocusAfterCheckIn = defaults.object(forKey: Self.refocusKey) as? Bool ?? true
    }

    /// How many filters are off their load default on `tab`: Orders from other than All time, and on Packages the Stamped
    /// filter. Showing and the sorts never count (src/app.jsx `filtersOn`). Not built yet.
    public func activeFilterCount(on tab: ListTab, stampedOn: Bool) -> Int { 0 }

    /// The app went to the background (src/app.jsx, the visibilitychange effect: hiddenAt).
    public func leftForeground(in store: LedgerStore) { leftAt = store.clock() }

    /// The app came back. After RESUME_RESET_MS away, read from the bundle against the store's clock, Showing starts over on
    /// Unreceived (ruled-head-resume-is-reopening). Returns whether Showing changed, so the caller reads the lists again: on
    /// the web a return that finds Showing already on Unreceived changes nothing, and its sticky rows stay. A return with no
    /// earlier leave does nothing.
    public func returnedToForeground(in store: LedgerStore, engine: RulesEngine) async throws -> Bool {
        guard let left = leftAt else { return false }
        leftAt = nil
        guard let ms = Double(try await engine.constant("RESUME_RESET_MS")), store.clock() - left >= ms, !hideDone else { return false }
        hideDone = true
        return true
    }
}
